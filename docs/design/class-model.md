# PowerVCFA design: the class model

Audience: PowerVCFA contributors

## Decisions

- **PowerShell 7.4+ only.** This allows PowerShell classes and PowerShell 7 web cmdlet features such as `-SkipCertificateCheck` and `-SslProtocol`. It also removes the Windows PowerShell `ServicePointManager` and certificate-policy workarounds PowervRA carried.
- **Objects are PowerShell classes.** Typed properties, method overloads that show in IntelliSense, enums, and parameters that bind by class type.
- **Behaviour lives in class methods; cmdlets are thin.** A cmdlet resolves its input, asks for confirmation, calls methods and writes errors. So `$vm.PowerOff()` and `Stop-VCFAMachine` always do the same thing.
- **Commands are named `<Verb>-VCFA<Noun>`.** Every command inherited from PowervRA was renamed from `*-vRA*`.
- **Machine operations use day-2 actions when the machine belongs to a deployment**, so policies and approvals apply. See [Machine operations](#machine-operations).

## Layout

```
src/
  PowerVCFA.psd1          manifest (PowerShellVersion 7.4, Core)
  PowerVCFA.psm1          loader (the same file in development and in release)
  Classes/                NN-Name.ps1, loaded as ONE script in file-name order
    00-Enums.ps1            VCFAPowerState, VCFARequestState, VCFAMachineOperationRoute, VCFAApiException
    01-VCFAConnection.ps1   session + the only HTTP code
    02-VCFAObject.ps1       base class, VCFARequest, VCFAIaasRequest, VCFADeploymentRequest
    10-VCFAProject.ps1      VCFAProject, VCFAProjectZoneAssignment
    20-VCFADeployment.ps1   VCFADeployment, VCFADeploymentResource, VCFADeploymentAction
    25-VCFARequestEvent.ps1 VCFARequestEvent, VCFARequestLogEntry, VCFADeploymentUserEvent
    30-VCFAMachine.ps1
    31-VCFAMachineParts.ps1 VCFAMachineSnapshot, VCFAMachineDisk, VCFAMachineNetworkInterface
    50-Generated-<area>.ps1 generated classes, one file per area (iaas, catalog, blueprint, ...)
  Functions/Private/      connection registry, error conversion, resolvers, argument completers,
                          ConvertTo-VCFAParameterHashtable (bodies and queries for generated commands)
  Functions/Public/<service>/   hand-written, generated and inherited commands side by side
  Formats/                PowerVCFA.Format.ps1xml (hand-written), PowerVCFA.Generated.Format.ps1xml
tests/Unit/               Pester 5, offline (Invoke-RestMethod is mocked)
                          PowerVCFA.Tests.ps1 (hand-written), Generated.Tests.ps1 (one test per generated method and command)
tools/                    build, Get-VCFAApiCoverage.ps1
tools/codegen/            generate.py, objects.py (the object table)
docs/generated-objects.md generated reference: every generated class, method and command
```

### Hand-written and generated code

The objects people use most (connections, requests, projects, deployments, machines and their parts) are written by hand: they route machine operations through day-2 actions, resolve names, and have hand-tuned commands. Every other object comes from `tools/codegen/generate.py`:

- **The object table** (`objects.py`) names each object (its collection path, class name, command noun) and holds the overrides the OpenAPI documents cannot express: method and command names, query values that become method arguments, operations to skip, extra PowerShell members (such as `VCFAApproval.Approve()`), and commands not to generate.
- **Classes.** Typed properties come from the schema of the item GET response. Methods: static `Get`, `Query` and `Create`; `Update(changes)`; `Delete()`; and one method per other operation. An object under another one (block-device snapshots, blueprint versions) has a `<Parent>Id` property and a `Get<Parent>()` method, and the parent has `Get<Children>()` and `New<Child>()`. Operations that return a request tracker return `VCFAIaasRequest`.
- **Update semantics.** For a PATCH the changes are sent, plus required fields copied from `ExtensionData`. For a PUT, which replaces the whole object, the current object is sent with the changes applied.
- **Commands.** `Get-` (by name with wildcards, by `-Id`, with the API's list filters), `New-` (parameters from the create body, or `-Specification`), `Set-` (`-Changes` or typed parameters), `Remove-`, and one command per other operation. All take the objects from the pipeline, support `-WhatIf`/`-Confirm` when they change something, and `-WaitForCompletion` when the API returns a request.
- **Collisions.** A hand-written command (one with a `# VCFA-API:` annotation) is never overwritten. An inherited PowervRA `Get-` or `Remove-` command is replaced by the generated one, which takes the same `-Id` and `-Name`. Inherited `New-`, `Update-` and `Resize-` commands are kept: the table's `nocmd` stops the generator writing a duplicate.
- **Coverage.** The generator reports every operation in the documents that no class or command covers. `objects.py` lists the operations left out on purpose and why (sign-in, the UI's form renderer, service health); they appear in `docs/generated-objects.md`.

### Why the loader reads the class files as one script

PowerShell parses each `.ps1` file separately. A class that refers to a class in another file, such as `[VCFADeployment] GetDeployment()` on `VCFAMachine`, would fail to parse. The loader joins `Classes/*.ps1` and runs the result as one script block, so circular references (Machine ↔ Deployment ↔ Project) work.

Types defined this way are not exported by `using module`. The loader registers every class and enum as a **type accelerator**, so `[VCFAMachine]` works after a plain `Import-Module`. This is the approach `about_Classes` documents, and `OnRemove` removes the accelerators again.

The function files are joined and run as one script block too: dot-sourcing nearly 500 files one at a time took about 8 seconds on Windows PowerShell 5.1, against under 2 seconds joined. Set `$env:POWERVCFA_DEBUG_LOAD = 1` before importing to dot-source them one by one, so errors and breakpoints point at the right file.

Both script blocks get a unique last line on every import. PowerShell caches the classes compiled from a script block by its text, and cached classes stay bound to the module instance that first loaded them. Without the line, `Import-Module -Force` would reuse classes whose methods still call the old instance's commands.

The release build copies the same files. There is no concatenation step, so development and release load the module the same way.

## Classes

```
VCFAConnection                        Server, User, ApiVersion, TokenExpiresAt, IsConnected
                                      Request / Get / GetPages / GetItems / BuildUri / RefreshAccessToken
VCFAObject                            Id, Name, Server, ExtensionData, (hidden) Connection; Refresh()
 ├─ VCFAProject
 ├─ VCFAProjectZoneAssignment         a cloud zone's limits and use in one project
 ├─ VCFADeployment
 ├─ VCFADeploymentResource
 ├─ VCFADeploymentAction
 ├─ VCFADeploymentUserEvent           one entry of a deployment's history
 ├─ VCFAMachine
 ├─ VCFAMachineSnapshot               ┐
 ├─ VCFAMachineDisk                   ├ hold a hidden reference to their VCFAMachine
 ├─ VCFAMachineNetworkInterface       ┘
 ├─ VCFARequestEvent                  GetLogs() -> VCFARequestLogEntry (a plain class)
 └─ VCFARequest                       State (VCFARequestState), Status (raw), Message; Wait(), IsComplete(), IsSuccessful()
     ├─ VCFAIaasRequest               /iaas/api/request-tracker; GetMachines(), Remove()
     └─ VCFADeploymentRequest         /deployment/api/requests; Cancel(), Dismiss(), GetEvents(), GetLogs()
```

Objects that only exist under a machine (snapshots, disks, network interfaces) keep a hidden
reference to the machine they were read from. Their methods call the machine's methods, so
`$Snapshot.Remove()` follows the same route as `$Machine.RemoveSnapshot($Id)`.

### Rules for a new class

1. Derive from `VCFAObject` and take exactly `(psobject data, VCFAConnection connection)` in the constructor, plus any extra arguments you need. **Never add a 0- or 1-argument public constructor.** PowerShell would then convert unrelated objects, such as a hashtable or a deployment, into your type during parameter binding.
2. Override `SelfPath()` (the GET path for the object) and `Populate($Data)` (API fields to typed properties). `Refresh()` then works without more code.
3. Do not give properties default values. The base constructor calls `Populate()` first, and a default could overwrite what it set.
4. Name properties in PascalCase. Use `[Nullable[datetime]]` for dates (via `[VCFAObject]::ToDate`), enums for closed sets (with an `Unknown` fallback so a new server value cannot break object creation), and `[hashtable]` for key/value data. Leave everything else in `ExtensionData`.
5. Add static `Get($Connection, $Id)` and `Query($Connection, ...)` lookups. Other classes and cmdlets use these, never raw paths.
6. Methods that start long-running work return a `VCFARequest` subclass and do not wait. Callers chain `.Wait()`.
7. Number the file so base classes load first, and add a table view to `Formats/PowerVCFA.Format.ps1xml`.

Note: `[Nullable[datetime]]` properties come back unwrapped. Use `$x.CreatedAt.ToLocalTime()`, not `$x.CreatedAt.Value...`.

Note: PowerShell turns `$null` into `""` when it passes it to a `[string]` method parameter. A method that treats `$null` as "leave unchanged", such as `Update($NewName, $Description)`, must type that parameter `[object]`. Otherwise every call would clear the field.

Note: do not name variables or parameters after automatic variables (`$Event`, `$Matches`, `$Input`, `$Args`). Inside class methods, also do not assign to a local variable that has the same name as a property; Windows PowerShell refuses to parse it.

## Cmdlets

A cmdlet calls class methods and adds the parts that belong to the command line: binding, confirmation, waiting, and error records.

### Binding rules (enforced by tests)

- **Objects bind by type**, for example `[VCFAMachine[]]$Machine` with `ValueFromPipeline`.
- **No `ValueFromPipelineByPropertyName` on `-Id`.** Every class has an `Id`, so a piped deployment would bind its own id as a machine id.
- **Commands that change state take `-Id` only as a named parameter, never from the pipeline.** Otherwise PowerShell's last-resort conversion turns any piped object into a string through `ToString()`, and the command acts on that string. Read-only `Get-` commands may accept ids from the pipeline.
- `-Server` takes a `VCFAConnection` or a name. Commands that take objects use the object's own connection.

### Other rules

- `SupportsShouldProcess`, with `ConfirmImpact='High'` for anything destructive or disruptive, plus `-Force`. Methods do not prompt.
- Wrap each item's work in `try { } catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord $_ -TargetObject $Item)) }`. This unwraps the `MethodInvocationException` PowerShell puts around exceptions from class methods, so users see the API message, an `ErrorId` like `VCFA.Api.404`, a matching category, and a `VCFAApiException` with `StatusCode`. It also lets one failure in a pipeline not stop the rest.
- For `-WaitForCompletion`, call `Complete-VCFARequest`. It returns the refreshed target on success, and writes an error and returns the request on failure.
- Put a `# VCFA-API: METHOD /path` line above the function for every operation it calls. `tools/Get-VCFAApiCoverage.ps1` reads these lines.

## Machine operations

`VCFAMachine` power, resize and snapshot methods return a `VCFARequest`. Their last, optional argument is a `VCFAMachineOperationRoute`, and the cmdlets expose it as `-Route`:

- `Auto` (default): a day-2 action if `DeploymentId` is set, otherwise the IaaS operation.
- `DeploymentAction`: always a day-2 action; throws if the machine is not in a deployment.
- `IaasApi`: always `POST /iaas/api/machines/{id}/operations/...`. This bypasses policies.

**No silent fallback.** With `Auto`, a deployed machine never falls back to the IaaS API: that would quietly bypass the policy an administrator set. If the resource or action is missing, the method throws and tells the user to choose `IaasApi` explicitly.

The day-2 route has three steps:

1. **Find the resource.** `GetDeploymentResource()` lists the deployment's resources and calls `FindResource`, which tries these signals in order:
   1. `properties.resourceId` equals the machine id.
   2. `properties.resourceLink` or `properties.id` ends in `/<machine id>`.
   3. A single machine-type resource whose `properties.resourceName` equals the machine name.
   4. The only machine-type resource in the deployment.

   It never guesses between several candidates. The result is cached on the object until `Refresh()`.
2. **Find the action.** The resource's actions are listed. The first match wins: the id `<resource type>.<suffix>` exactly, then any id ending in `.<suffix>`. The suffixes are `PowerOn`, `PowerOff`, `Shutdown`, `Reboot`, `Reset`, `Suspend`, `Resize`, and `Snapshot.Create` or `CreateSnapshot`. The server leaves out actions the user is not entitled to, so "not found" also covers "not allowed by policy".
3. **Map the inputs (resize and snapshot).** The action's `schema.properties` gives the input names. Each value maps to the first known candidate, for example CPU to `cpuCount`, `cpu` or `numCpus`, and memory to `totalMemoryMB`, `memoryInMB`, `memoryMB` or `memory`. If the list leaves out the schema, the action is fetched on its own. If no candidate matches, the error lists the action's inputs.

Cmdlets look up machines given by `-Id`, rather than building a stub object, because the route depends on `deploymentId`.

Snapshot revert and delete pass the snapshot to the action through the first input the schema names out of `snapshotId`, `snapshot`, `id`, `snapshotName` and `name`. For the last two the snapshot's name is sent rather than its id. Deleting a deployed machine deletes its deployment resource (`DELETE /deployment/api/deployments/{id}/resources/{rid}`), which the server runs as a Delete day-2 action.

**Operations that always use the IaaS API.** Disk attach and detach, network interface changes, `Update()` (description, tags, custom properties), `Unregister()` and `Create()` use the IaaS API on every route. Day-2 disk actions create new disks and take provider-specific inputs, and the other operations have no day-2 equivalent. The cmdlets' help says that policies do not govern them.

**To verify against a live server:** the resource properties used for matching, the action ids on each cloud type (vSphere, AWS, Azure, GCP), the resize and snapshot input names, and the `_links.'network-interfaces'` entry that `GetNetworkInterfaces()` reads (the API has no list endpoint for interfaces). They follow vRA 8.x. Adjust the candidates in `30-VCFAMachine.ps1` if VCF Automation 9 differs.

## Connection layer

- **Plain array responses**, such as action lists, are flattened by `GetItems`.
- **Paging.** `GetPages` follows both styles the API uses: Spring (`content` + `last`, then `page`/`size`) and OData (`content` + `totalElements`, then `$skip`/`$top`, used by `/iaas/api`). An explicit `page`, `$top` or `$skip` from the caller returns only that page. Results are collected in memory; a streaming variant can be added if very large lists need it.
- **apiVersion.** It is pinned per service in `[VCFAConnection]::ApiVersions`. `Invoke-VCFARestMethod` sends none unless asked, so inherited commands see the same responses as before.
- **Tokens.** The access token is renewed `RefreshMarginSeconds` before its JWT `exp`, and once more after a 401. The refresh token (or API token) is kept as a `SecureString`. The access token is a hidden property.
- **Connections.** They are tracked in module scope. The newest is the default unless `-NotDefault` is used, and they are mirrored to `$global:DefaultVCFAServer(s)` as PowerCLI does. `Disconnect-VCFAServer` marks a connection closed, so objects that still hold it fail clearly.

## Listing performance

- `VCFAConnection.GetPages` adds the connection's `PageSize` to the first request, with the parameter the service uses (`$top` for iaas, `size` for the Spring-paged services; see `PageSizeParameters`). A caller's own `page`, `$top`, `$skip` or `size` turns this off.
- When the first page gives the total (OData `totalElements`, Spring `totalPages`/`totalElements`), the other pages go to `SendMany`, which sends up to `MaxParallelRequests` GETs at once with `ForEach-Object -Parallel`. Class methods cannot run in other runspaces, so the parallel blocks get plain hashtables (URI, headers, TLS options) and call `Invoke-RestMethod` only. A request that fails there is sent again through `Send()`, which renews the token on a 401 and raises `VCFAApiException`. Responses keep request order.
- `ConvertTo-VCFANameFilter` turns `-Name` patterns into `$filter` clauses (`startswith`/`endswith`/`substringof` on `toupper(name)`). The iaas API documents only `eq`, `ne`, `and`, `or`, so callers catch a rejected filter (`Test-VCFAFilterRejected`), retry without it, and set the connection's `UseServerNameFilter` to `$false`. Names are always matched again on the client.
- `VCFAMachine`'s owner, origin and OS properties are lazy script properties (registered in `PowerVCFA.psm1`) backed by hidden fields; deployments read for them are cached per connection for 60 seconds.
- `VCFAMachineInventoryItem` (`Get-VCFAMachineInventory`) derives from `VCFADeploymentResource` and is built from one list of deployment resources with `expand=deployment`.

## Known quirks

- **Editor and PSScriptAnalyzer report "Unable to find type"** in class files, because each file is analysed on its own. `TypeNotFound` is excluded in `tools/PSScriptAnalyzerSettings.psd1`. The module itself loads correctly.
- **Reloading after changing a class.** `Import-Module -Force` defines new types. Objects created before the reload belong to the old types and will not bind to the new parameters, and type names your session already resolved keep pointing at the old types. Start a new session after changing classes. For the same reason, the test files import the module only if it is not loaded yet: Pester runs them all in one process.
- **`-ErrorVariable` also captures exceptions a cmdlet caught internally**, in addition to the record the cmdlet wrote. This is PowerShell behaviour. Tests read the last record.

## Porting an inherited PowervRA command

1. Add or extend the class: properties, `Populate`, `SelfPath`, lookups and methods.
2. Rewrite the cmdlet to resolve its input → call the method → write errors, following the binding rules above.
3. Add a format view, a `# VCFA-API:` annotation and unit tests: the URI and body sent, binding, `-WhatIf`, and the output type.
4. Inherited commands still use `ValueFromPipelineByPropertyName` on `-Id`. Until they are ported, piping class objects into them binds by `Id`, so be careful with the inherited `Remove-`/`Update-` commands.

## Roadmap

| Phase | Area | Classes |
|---|---|---|
| 1 ✅ | core, deployments, machines, projects, requests | see above, including snapshots, disks, network interfaces, zone assignments, principals, request events and logs |
| 2 ✅ (generated) | catalog, iaas infrastructure, templates and forms, extensibility and governance, Kubernetes, content, onboarding, pricing, identity | 108 classes; see docs/generated-objects.md |
| 3 | live testing | check the generated classes against a VCF Automation 9 server: response shapes, required update fields, which operations return requests |
| 4 | hand-tuning | promote the most-used generated objects to hand-written classes where they need more than the API gives (for example, block-device resize through a deployment day-2 action when the disk belongs to a deployment) |
| 5 | inherited commands | replace the 21 remaining PowervRA commands, or make them thin wrappers over the generated classes |

## Open questions

1. **VCF Automation 9 authentication and tenancy.** `Connect-VCFAServer` uses the 8.x login flow (`/csp/gateway/am/api/login`, then `/iaas/api/login`). Check this against a VCF Automation 9 tenant, and decide whether connections need an organization parameter.
2. **Code Stream (Pipelines) commands.** They are inherited, but no Pipelines OpenAPI document is in the spec set. Keep, test, or remove them.
3. **Publishing.** The PowerShell Gallery name, a repository URL to replace the `<owner>` placeholders, and CI updates (the workflow still uses older action versions inherited from PowervRA).
