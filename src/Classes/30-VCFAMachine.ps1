# ------------------------------------------------------------------------------------------------
# VCFAMachine (iaas /iaas/api/machines)
#
# Operations (power, resize, snapshot) follow a VCFAMachineOperationRoute; the default is Auto:
#
#   Machine belongs to a deployment  ->  the matching day-2 action on its deployment resource
#                                        (Service Broker: day-2 policies and approvals apply)
#                                        returns VCFADeploymentRequest
#   Machine has no deployment        ->  the iaas API, /iaas/api/machines/{id}/operations/*
#                                        returns VCFAIaasRequest
#
# Auto never falls back to the iaas API for a machine that belongs to a deployment. If its
# deployment resource or the action cannot be found (for example, policy does not entitle the user
# to it), the operation fails. Bypassing policies needs an explicit IaasApi route.
# ------------------------------------------------------------------------------------------------

class VCFAMachine : VCFAObject {

    [VCFAPowerState]$PowerState
    [string]$Address
    [string]$Hostname
    [string]$ProjectId
    [string]$DeploymentId
    [string]$ProvisioningStatus
    [string]$ExternalId
    [string]$ExternalRegionId
    [string]$ExternalZoneId
    [string[]]$CloudAccountIds
    [string]$Description
    [hashtable]$Tags
    [hashtable]$CustomProperties
    [Nullable[datetime]]$CreatedAt
    [Nullable[datetime]]$UpdatedAt

    # --- OwnedBy, OwnerType, Origin, OsType and OperatingSystem are script properties, added in
    # --- PowerVCFA.psm1. They are lazy: reading one calls GetLazyValue(), which loads the machine's
    # --- deployment and deployment resource the first time it needs them (see LoadDeploymentDetails).
    # ---   OwnedBy/OwnerType  the deployment's owner; the iaas owner for a machine without a deployment
    # ---   Origin             DEPLOYED, ONBOARDED, MIGRATED or DISCOVERED; $null without a deployment
    # ---   OsType, OperatingSystem  the machine's custom properties osType and softwareName, else the
    # ---                      same fields of its deployment resource. Not in the OpenAPI documents:
    # ---                      vSphere machines carry them; other clouds may not.
    static [string[]]$LazyProperties = @('OwnedBy', 'OwnerType', 'Origin', 'OsType', 'OperatingSystem')

    hidden [string]$IaasOwner
    hidden [string]$IaasOwnerType
    hidden [string]$MachineOsType
    hidden [string]$MachineOperatingSystem
    hidden [string]$DeploymentOwner
    hidden [string]$DeploymentOwnerType
    hidden [string]$ResourceOrigin
    hidden [string]$ResourceOsType
    hidden [string]$ResourceOperatingSystem

    hidden [VCFADeploymentResource]$DeploymentResourceCache
    hidden [bool]$DeploymentDetailsLoaded
    hidden [string]$DeploymentDetailsError

    # --- Deployments read for machines, shared by machines in the same deployment for a short time
    # --- so that a list of machines does not read the same deployment again for each one
    static [hashtable]$DeploymentCache = @{}
    static [int]$DeploymentCacheSeconds = 60

    VCFAMachine([psobject]$Data, [VCFAConnection]$Connection) : base($Data, $Connection) { }

    hidden [string] SelfPath() { return "/iaas/api/machines/$($this.Id)" }

    hidden [void] Populate([psobject]$Data) {
        $this.PowerState = [VCFAMachine]::ParsePowerState($Data.powerState)
        $this.Address = $Data.address
        $this.Hostname = $Data.hostname
        $this.ProjectId = $Data.projectId
        $this.DeploymentId = $Data.deploymentId
        $this.ProvisioningStatus = $Data.provisioningStatus
        $this.ExternalId = $Data.externalId
        $this.ExternalRegionId = $Data.externalRegionId
        $this.ExternalZoneId = $Data.externalZoneId
        $this.CloudAccountIds = @($Data.cloudAccountIds)
        $this.Description = $Data.description
        $this.Tags = [VCFAObject]::TagsToHashtable($Data.tags)
        $this.CustomProperties = [VCFAObject]::ToHashtable($Data.customProperties)
        $this.CreatedAt = [VCFAObject]::ToDate($Data.createdAt)
        $this.UpdatedAt = [VCFAObject]::ToDate($Data.updatedAt)
        $this.IaasOwner = $Data.owner
        $this.IaasOwnerType = $Data.ownerType
        $this.MachineOsType = [VCFAMachine]::FirstValue($this.CustomProperties, @('osType', 'os.type', 'guestOsFamily'))
        $this.MachineOperatingSystem = [VCFAMachine]::FirstValue($this.CustomProperties, @('softwareName', 'guestOS', 'guestOsName', 'osName'))
        $this.DeploymentOwner = $null
        $this.DeploymentOwnerType = $null
        $this.ResourceOrigin = $null
        $this.ResourceOsType = $null
        $this.ResourceOperatingSystem = $null
        $this.DeploymentResourceCache = $null
        $this.DeploymentDetailsLoaded = $false
        $this.DeploymentDetailsError = $null
    }

    # --- Re-read the machine. Its deployment details are read again the next time they are needed,
    # --- bypassing the shared cache, so a change of owner shows.
    [VCFAObject] Refresh() {
        if ($this.DeploymentId) { [VCFAMachine]::DeploymentCache.Remove([VCFAMachine]::CacheKey($this.Connection, $this.DeploymentId)) }
        $this.Load($this.Connection.Get($this.SelfPath()))
        return $this
    }

    static [VCFAPowerState] ParsePowerState([string]$Value) {
        switch ($Value) {
            'ON'        { return [VCFAPowerState]::On }
            'OFF'       { return [VCFAPowerState]::Off }
            'GUEST_OFF' { return [VCFAPowerState]::GuestOff }
            'SUSPEND'   { return [VCFAPowerState]::Suspended }
        }
        return [VCFAPowerState]::Unknown
    }

    # ============================================================================ power

    [VCFARequest] PowerOn()  { return $this.PowerOn([VCFAMachineOperationRoute]::Auto) }
    [VCFARequest] PowerOn([VCFAMachineOperationRoute]$Route)  { return $this.SimpleOperation('power-on', @('PowerOn'), $Route) }

    # --- Hard power off. Shutdown() asks the guest OS instead.
    [VCFARequest] PowerOff() { return $this.PowerOff([VCFAMachineOperationRoute]::Auto) }
    [VCFARequest] PowerOff([VCFAMachineOperationRoute]$Route) { return $this.SimpleOperation('power-off', @('PowerOff'), $Route) }

    [VCFARequest] Shutdown() { return $this.Shutdown([VCFAMachineOperationRoute]::Auto) }
    [VCFARequest] Shutdown([VCFAMachineOperationRoute]$Route) { return $this.SimpleOperation('shutdown', @('Shutdown'), $Route) }

    [VCFARequest] Reboot()   { return $this.Reboot([VCFAMachineOperationRoute]::Auto) }
    [VCFARequest] Reboot([VCFAMachineOperationRoute]$Route)   { return $this.SimpleOperation('reboot', @('Reboot'), $Route) }

    # --- Hard reset. Reboot() asks the guest OS instead.
    [VCFARequest] Reset()    { return $this.Reset([VCFAMachineOperationRoute]::Auto) }
    [VCFARequest] Reset([VCFAMachineOperationRoute]$Route)    { return $this.SimpleOperation('reset', @('Reset'), $Route) }

    [VCFARequest] Suspend()  { return $this.Suspend([VCFAMachineOperationRoute]::Auto) }
    [VCFARequest] Suspend([VCFAMachineOperationRoute]$Route)  { return $this.SimpleOperation('suspend', @('Suspend'), $Route) }

    # ============================================================================ resize

    [VCFARequest] Resize([int]$CpuCount, [int]$MemoryMB) { return $this.Resize($CpuCount, $MemoryMB, [VCFAMachineOperationRoute]::Auto) }

    [VCFARequest] Resize([int]$CpuCount, [int]$MemoryMB, [VCFAMachineOperationRoute]$Route) {
        if ($this.UseDeploymentAction($Route)) {
            $Action = [VCFAMachine]::WithSchema($this.FindAction(@('Resize')))
            $Inputs = @{}
            $Inputs[[VCFAMachine]::InputName($Action, @('cpuCount', 'cpu', 'numCpus'), 'the CPU count')] = $CpuCount
            $Inputs[[VCFAMachine]::InputName($Action, @('totalMemoryMB', 'memoryInMB', 'memoryMB', 'memory'), 'the memory size')] = $MemoryMB
            return $Action.Invoke($Inputs, $null)
        }
        return $this.Operation('resize', @{ cpuCount = $CpuCount; memoryInMB = $MemoryMB }, $null)
    }

    [VCFARequest] Resize([string]$FlavorName) { return $this.Resize($FlavorName, [VCFAMachineOperationRoute]::Auto) }

    [VCFARequest] Resize([string]$FlavorName, [VCFAMachineOperationRoute]$Route) {
        if ($this.UseDeploymentAction($Route)) {
            $Action = [VCFAMachine]::WithSchema($this.FindAction(@('Resize')))
            $Inputs = @{}
            $Inputs[[VCFAMachine]::InputName($Action, @('flavor', 'flavorName', 'size'), 'the flavor')] = $FlavorName
            return $Action.Invoke($Inputs, $null)
        }
        return $this.Operation('resize', @{ flavorName = $FlavorName }, $null)
    }

    # ============================================================================ snapshots

    [VCFARequest] NewSnapshot([string]$SnapshotName) {
        return $this.NewSnapshot($SnapshotName, $null, $false, [VCFAMachineOperationRoute]::Auto)
    }

    [VCFARequest] NewSnapshot([string]$SnapshotName, [string]$Description, [bool]$IncludeMemory) {
        return $this.NewSnapshot($SnapshotName, $Description, $IncludeMemory, [VCFAMachineOperationRoute]::Auto)
    }

    [VCFARequest] NewSnapshot([string]$SnapshotName, [string]$Description, [bool]$IncludeMemory, [VCFAMachineOperationRoute]$Route) {
        if ($this.UseDeploymentAction($Route)) {
            $Action = [VCFAMachine]::WithSchema($this.FindAction(@('Snapshot.Create', 'CreateSnapshot')))
            $Inputs = @{}
            $Inputs[[VCFAMachine]::InputName($Action, @('name', 'snapshotName'), 'the snapshot name')] = $SnapshotName
            if ($Description) {
                $Inputs[[VCFAMachine]::InputName($Action, @('description', 'snapshotDescription'), 'the snapshot description')] = $Description
            }
            if ($IncludeMemory) {
                $Inputs[[VCFAMachine]::InputName($Action, @('includeMemory', 'snapshotMemory', 'saveMemory', 'memory'), 'including memory')] = $true
            }
            return $Action.Invoke($Inputs, $null)
        }
        $Body = @{ name = $SnapshotName; snapshotMemory = $IncludeMemory }
        if ($Description) { $Body.description = $Description }
        return $this.Operation('snapshots', $null, $Body)
    }

    # --- The machine's snapshots (iaas API)
    [VCFAMachineSnapshot[]] GetSnapshots() { return [VCFAMachineSnapshot]::List($this) }

    [VCFAMachineSnapshot] GetSnapshot([string]$SnapshotId) { return [VCFAMachineSnapshot]::Get($this, $SnapshotId) }

    [VCFARequest] RevertToSnapshot([string]$SnapshotId) { return $this.RevertToSnapshot($SnapshotId, [VCFAMachineOperationRoute]::Auto) }

    [VCFARequest] RevertToSnapshot([string]$SnapshotId, [VCFAMachineOperationRoute]$Route) {
        if ($this.UseDeploymentAction($Route)) {
            return $this.SnapshotAction(@('Snapshot.Revert', 'RevertSnapshot', 'Snapshot.RevertTo'), $SnapshotId)
        }
        return $this.Operation("revert/$SnapshotId", $null, $null)
    }

    [VCFARequest] RemoveSnapshot([string]$SnapshotId) { return $this.RemoveSnapshot($SnapshotId, [VCFAMachineOperationRoute]::Auto) }

    [VCFARequest] RemoveSnapshot([string]$SnapshotId, [VCFAMachineOperationRoute]$Route) {
        if ($this.UseDeploymentAction($Route)) {
            return $this.SnapshotAction(@('Snapshot.Delete', 'DeleteSnapshot', 'Snapshot.Remove'), $SnapshotId)
        }
        return $this.IaasRequest('DELETE', "/snapshots/$SnapshotId", $null, $null)
    }

    # --- Day-2 snapshot actions take the snapshot as an input; some use its id, some its name
    hidden [VCFADeploymentRequest] SnapshotAction([string[]]$Suffixes, [string]$SnapshotId) {
        $Action = [VCFAMachine]::WithSchema($this.FindAction($Suffixes))
        $InputName = [VCFAMachine]::InputName($Action, @('snapshotId', 'snapshot', 'id', 'snapshotName', 'name'), 'the snapshot')
        $Value = $SnapshotId
        if ($InputName -in @('snapshotName', 'name')) { $Value = $this.GetSnapshot($SnapshotId).Name }
        return $Action.Invoke(@{ $InputName = $Value }, $null)
    }

    # ============================================================================ disks (iaas API)
    # Attach and detach use the iaas API on every route. Day-2 disk actions create new disks and take
    # provider-specific inputs; run those with GetDeploymentResource().InvokeAction(...).

    [VCFAMachineDisk[]] GetDisks() { return [VCFAMachineDisk]::List($this) }

    [VCFAMachineDisk] GetDisk([string]$DiskId) { return [VCFAMachineDisk]::Get($this, $DiskId) }

    [VCFAIaasRequest] AttachDisk([string]$BlockDeviceId) { return $this.AttachDisk($BlockDeviceId, $null, $null) }

    [VCFAIaasRequest] AttachDisk([string]$BlockDeviceId, [string]$Name, [string]$Description) {
        $Body = @{ blockDeviceId = $BlockDeviceId }
        if ($Name) { $Body.name = $Name }
        if ($Description) { $Body.description = $Description }
        return $this.IaasRequest('POST', '/disks', $null, $Body)
    }

    [VCFAIaasRequest] DetachDisk([string]$DiskId) {
        return $this.IaasRequest('DELETE', "/disks/$DiskId", $null, $null)
    }

    # ============================================================================ network interfaces (iaas API)

    # --- The API has no list endpoint; the machine's _links name its interfaces
    [VCFAMachineNetworkInterface[]] GetNetworkInterfaces() {
        $Links = $null
        if ($null -ne $this.ExtensionData -and $null -ne $this.ExtensionData._links) {
            $Entry = $this.ExtensionData._links.'network-interfaces'
            if ($null -ne $Entry) { $Links = @(@($Entry.hrefs) + @($Entry.href) | Where-Object { $_ } | Select-Object -Unique) }
        }
        $Interfaces = [System.Collections.Generic.List[VCFAMachineNetworkInterface]]::new()
        foreach ($Link in @($Links)) {
            if ($Link) { $Interfaces.Add($this.GetNetworkInterface([VCFAObject]::IdFromLink($Link))) }
        }
        return @($Interfaces | Sort-Object -Property DeviceIndex)
    }

    [VCFAMachineNetworkInterface] GetNetworkInterface([string]$NetworkInterfaceId) {
        return [VCFAMachineNetworkInterface]::Get($this, $NetworkInterfaceId)
    }

    # --- Replace the security groups of the interface at $DeviceIndex (vSphere machines)
    [VCFAIaasRequest] ChangeSecurityGroups([int]$DeviceIndex, [string[]]$SecurityGroupIds) {
        $Body = @{
            id = $this.Id
            networkInterfaceSpecifications = @(@{ deviceIndex = $DeviceIndex; securityGroupIds = @($SecurityGroupIds) })
        }
        return $this.Operation('change-security-groups', $null, $Body)
    }

    # ============================================================================ changes (iaas API)

    # --- Change the description, tags or custom properties. $null leaves a field unchanged.
    # --- $Tags replaces the machine's tags: include existing tags to keep them.
    [VCFAMachine] Update([object]$Description, [hashtable]$Tags, [hashtable]$CustomProperties) {
        $Body = @{}
        if ($null -ne $Description) { $Body.description = $Description }
        if ($null -ne $Tags) { $Body.tags = [VCFAObject]::HashtableToTags($Tags) }
        if ($null -ne $CustomProperties) { $Body.customProperties = $CustomProperties }
        if ($Body.Count -eq 0) { return $this }
        $this.Load($this.Connection.Request('PATCH', $this.SelfPath(), $null, $Body))
        return $this
    }

    # --- Remove a vSphere machine from VCF Automation management. The VM is not deleted.
    [VCFAIaasRequest] Unregister() {
        return $this.Operation('unregister', $null, $null)
    }

    [VCFARequest] Remove() { return $this.Remove($false, [VCFAMachineOperationRoute]::Auto) }

    [VCFARequest] Remove([bool]$ForceDelete) { return $this.Remove($ForceDelete, [VCFAMachineOperationRoute]::Auto) }

    # --- Deployed machine: deletes its deployment resource (a Delete day-2 action, so policies apply).
    # --- Otherwise: DELETE /iaas/api/machines/{id}. $ForceDelete applies to the iaas API only.
    [VCFARequest] Remove([bool]$ForceDelete, [VCFAMachineOperationRoute]$Route) {
        if ($this.UseDeploymentAction($Route)) {
            if ($ForceDelete) { Write-Warning -Message "ForceDelete applies only to the IaasApi route; deleting $this through its deployment" }
            return $this.RequireDeploymentResource().Delete()
        }
        $Query = @{}
        if ($ForceDelete) { $Query.forceDelete = $true }
        return $this.IaasRequest('DELETE', '', $Query, $null)
    }

    # ============================================================================ routing

    hidden [bool] UseDeploymentAction([VCFAMachineOperationRoute]$Route) {
        switch ($Route) {
            'IaasApi' { return $false }
            'DeploymentAction' {
                if (-not $this.DeploymentId) {
                    throw "Machine $this does not belong to a deployment, so it has no day-2 actions. Use the IaasApi route"
                }
                return $true
            }
        }
        return [bool]$this.DeploymentId
    }

    hidden [VCFARequest] SimpleOperation([string]$Operation, [string[]]$ActionSuffixes, [VCFAMachineOperationRoute]$Route) {
        if ($this.UseDeploymentAction($Route)) {
            return $this.FindAction($ActionSuffixes).Invoke(@{}, $null)
        }
        return $this.Operation($Operation, $null, $null)
    }

    # --- iaas API: POST /iaas/api/machines/{id}/operations/{operation}. Bypasses day-2 policies.
    hidden [VCFAIaasRequest] Operation([string]$Operation, [hashtable]$Query, [object]$Body) {
        return $this.IaasRequest('POST', "/operations/$Operation", $Query, $Body)
    }

    # --- Any iaas call under /iaas/api/machines/{id} that returns a request tracker
    hidden [VCFAIaasRequest] IaasRequest([string]$Method, [string]$SubPath, [hashtable]$Query, [object]$Body) {
        $Response = $this.Connection.Request($Method, "/iaas/api/machines/$($this.Id)$SubPath", $Query, $Body)
        return [VCFAIaasRequest]::new($Response, $this.Connection)
    }

    # --- The machine's deployment resource, or an error that says how to proceed without it
    hidden [VCFADeploymentResource] RequireDeploymentResource() {
        $Resource = $this.GetDeploymentResource()
        if ($null -eq $Resource) {
            throw ("Could not find the resource for machine $this in deployment $($this.DeploymentId), so the day-2 action could not be run. " +
                   "Use the IaasApi route to call the iaas API directly; day-2 policies and approvals will not apply")
        }
        return $Resource
    }

    # --- The day-2 action on this machine's deployment resource whose id ends in one of $Suffixes,
    # --- e.g. Cloud.vSphere.Machine.PowerOff. An action the user may not run is not listed by the
    # --- server, so "not found" also covers "not entitled by policy".
    hidden [VCFADeploymentAction] FindAction([string[]]$Suffixes) {
        $Resource = $this.RequireDeploymentResource()
        $Actions = $Resource.GetActions()
        foreach ($Suffix in $Suffixes) {
            $Exact = @($Actions | Where-Object { $_.Id -eq "$($Resource.Type).$Suffix" })
            if ($Exact) { return $Exact[0] }
            $Like = @($Actions | Where-Object { $_.Id -like "*.$Suffix" })
            if ($Like) { return $Like[0] }
        }
        $Available = ($Actions | ForEach-Object { $_.Id }) -join ', '
        if (-not $Available) { $Available = 'none' }
        throw ("No '$($Suffixes[0])' day-2 action is available for machine $this ($($Resource.Type)). " +
               "Day-2 policies may not entitle you to it. Actions available: $Available. " +
               "Use the IaasApi route to call the iaas API directly; day-2 policies and approvals will not apply")
    }

    # --- Action lists may leave out the input schema; the single-action GET includes it
    static [VCFADeploymentAction] WithSchema([VCFADeploymentAction]$Action) {
        if ($null -ne $Action.InputSchema) { return $Action }
        return [VCFADeploymentAction]::Get($Action.Connection, $Action.TargetDeploymentId, $Action.TargetResourceId, $Action.Id)
    }

    # --- The input name an action uses for a value, read from its input schema
    static [string] InputName([VCFADeploymentAction]$Action, [string[]]$Candidates, [string]$Purpose) {
        $Names = @()
        if ($null -ne $Action.InputSchema -and $null -ne $Action.InputSchema.properties) {
            $Names = @($Action.InputSchema.properties.PSObject.Properties.Name)
        }
        # --- No schema returned: use the most common name
        if ($Names.Count -eq 0) { return $Candidates[0] }
        foreach ($Candidate in $Candidates) {
            foreach ($Name in $Names) { if ($Name -eq $Candidate) { return $Name } }
        }
        throw ("Action $($Action.Id) has no input for $Purpose. Its inputs are: $($Names -join ', '). " +
               "Run it with explicit inputs: `$Machine.GetDeploymentResource().InvokeAction('$($Action.Id)', @{ ... })")
    }

    # ============================================================================ navigation

    [VCFADeployment] GetDeployment() {
        if (-not $this.DeploymentId) { return $null }
        return [VCFADeployment]::Get($this.Connection, $this.DeploymentId)
    }

    [VCFAProject] GetProject() {
        if (-not $this.ProjectId) { return $null }
        return [VCFAProject]::Get($this.Connection, $this.ProjectId)
    }

    # --- Deployment requests (create, day-2 actions) that targeted this machine's resource
    [VCFADeploymentRequest[]] GetRequests() {
        $Resource = $this.GetDeploymentResource()
        if ($null -eq $Resource) { return @() }
        return $Resource.GetRequests()
    }

    # --- This machine's resource in its deployment ($null when not found or not in a deployment)
    [VCFADeploymentResource] GetResource() { return $this.GetDeploymentResource() }

    [VCFADeploymentResource] GetDeploymentResource() {
        if (-not $this.DeploymentId) { return $null }
        if ($null -eq $this.DeploymentResourceCache) {
            $Connection = $this.Connection
            $OwnerId = $this.DeploymentId
            $Resources = @($Connection.GetItems("/deployment/api/deployments/$OwnerId/resources", $null) |
                ForEach-Object { [VCFADeploymentResource]::new($_, $Connection, $OwnerId) })
            $this.DeploymentResourceCache = [VCFAMachine]::FindResource($Resources, $this)
            if ($null -ne $this.DeploymentResourceCache) { $this.UseResourceDetails($this.DeploymentResourceCache) }
        }
        return $this.DeploymentResourceCache
    }

    # ============================================================================ deployment details

    # --- The value of a lazy property (see the top of the class). Loads the deployment details only
    # --- when the answer depends on them.
    hidden [object] GetLazyValue([string]$Property) {
        switch ($Property) {
            'OsType' { if ($this.MachineOsType) { return $this.MachineOsType } }
            'OperatingSystem' { if ($this.MachineOperatingSystem) { return $this.MachineOperatingSystem } }
        }
        if ($this.DeploymentId) { $this.EnsureDeploymentDetails() }
        switch ($Property) {
            'OwnedBy' { if ($this.DeploymentOwner) { return $this.DeploymentOwner }; return $this.IaasOwner }
            'OwnerType' { if ($this.DeploymentOwner) { return $this.DeploymentOwnerType }; return $this.IaasOwnerType }
            'Origin' { return $this.ResourceOrigin }
            'OsType' { return $this.ResourceOsType }
            'OperatingSystem' { return $this.ResourceOperatingSystem }
        }
        return $null
    }

    # --- Load the deployment details once. A failure is reported as a warning (property getters cannot
    # --- report errors) and not retried for this object; LoadDeploymentDetails() throws instead.
    hidden [void] EnsureDeploymentDetails() {
        if ($this.DeploymentDetailsLoaded) { return }
        try { $this.LoadDeploymentDetails() }
        catch {
            $this.DeploymentDetailsLoaded = $true
            $this.DeploymentDetailsError = $_.Exception.Message
            Write-Warning -Message "Could not read the deployment of machine $($this.Name): $($this.DeploymentDetailsError)"
        }
    }

    # --- Load OwnedBy, OwnerType, Origin and the OS from the machine's deployment now
    [void] LoadDeploymentDetails() { [VCFAMachine]::LoadDeploymentDetails([VCFAMachine[]]@($this)) }

    # --- The same for many machines at once: one call per 25 deployments not in the cache
    # --- (deployments with their resources). Get-VCFAMachine -IncludeDeploymentDetails uses this.
    static [void] LoadDeploymentDetails([VCFAMachine[]]$Machines) {
        $Deployed = @($Machines | Where-Object { $null -ne $_ -and $_.DeploymentId })
        foreach ($Group in @($Deployed | Group-Object -Property Server)) {
            $Connection = $Group.Group[0].Connection
            $Found = @{}
            $Missing = [System.Collections.Generic.List[string]]::new()
            foreach ($GroupDeploymentId in @($Group.Group.DeploymentId | Sort-Object -Unique)) {
                $Cached = [VCFAMachine]::FromCache($Connection, $GroupDeploymentId)
                if ($null -ne $Cached) { $Found[$GroupDeploymentId] = $Cached } else { $Missing.Add($GroupDeploymentId) }
            }
            # --- One request per 25 deployments, sent together (see VCFAConnection.SendMany)
            $Queries = [System.Collections.Generic.List[hashtable]]::new()
            for ($Start = 0; $Start -lt $Missing.Count; $Start += 25) {
                $Batch = @($Missing.GetRange($Start, [Math]::Min(25, $Missing.Count - $Start)))
                $Queries.Add(@{ ids = ($Batch -join ','); expandResources = 'true'; size = 25 })
            }
            $Responses = $Connection.SendMany([string[]]@($Queries | ForEach-Object { $Connection.BuildUri('/deployment/api/deployments', $_) }))
            $DeploymentItems = [System.Collections.Generic.List[object]]::new()
            for ($Index = 0; $Index -lt $Queries.Count; $Index++) {
                $Response = $Responses[$Index]
                if ([VCFAConnection]::IsPage($Response) -and $Response.PSObject.Properties['last'] -and -not $Response.last) {
                    # --- More than one page after all: read this batch page by page
                    foreach ($Item in $Connection.GetItems('/deployment/api/deployments', $Queries[$Index])) { $DeploymentItems.Add($Item) }
                }
                elseif ([VCFAConnection]::IsPage($Response)) { foreach ($Item in @($Response.content)) { $DeploymentItems.Add($Item) } }
                elseif ($null -ne $Response) { foreach ($Item in @($Response)) { $DeploymentItems.Add($Item) } }
            }
            foreach ($DeploymentData in $DeploymentItems) {
                if ($null -eq $DeploymentData -or -not $DeploymentData.id) { continue }
                $BatchDeploymentId = "$($DeploymentData.id)"
                $ResourceData = @(@($DeploymentData.resources) | Where-Object { $null -ne $_ })
                if ($ResourceData.Count -eq 0) {
                    # --- A server that ignores expandResources: read this deployment's resources once
                    $ResourceData = @($Connection.GetItems("/deployment/api/deployments/$BatchDeploymentId/resources", $null))
                }
                $Entry = @{
                    At        = [datetime]::UtcNow
                    Data      = $DeploymentData
                    Resources = [VCFADeploymentResource[]]@($ResourceData | ForEach-Object { [VCFADeploymentResource]::new($_, $Connection, $BatchDeploymentId) })
                }
                [VCFAMachine]::DeploymentCache[[VCFAMachine]::CacheKey($Connection, $BatchDeploymentId)] = $Entry
                $Found[$BatchDeploymentId] = $Entry
            }
            foreach ($Machine in $Group.Group) {
                $Entry = $Found[$Machine.DeploymentId]
                if ($null -ne $Entry) { $Machine.ApplyDeploymentDetails($Entry.Data, $Entry.Resources) }
                else { $Machine.DeploymentDetailsLoaded = $true }   # --- deployment not found or not visible
            }
        }
    }

    static [string] CacheKey([VCFAConnection]$Connection, [string]$DeploymentId) { return "$($Connection.Server)|$DeploymentId" }

    static [hashtable] FromCache([VCFAConnection]$Connection, [string]$DeploymentId) {
        $Key = [VCFAMachine]::CacheKey($Connection, $DeploymentId)
        $Entry = [VCFAMachine]::DeploymentCache[$Key]
        if ($null -eq $Entry) { return $null }
        if (([datetime]::UtcNow - $Entry.At).TotalSeconds -gt [VCFAMachine]::DeploymentCacheSeconds) {
            [VCFAMachine]::DeploymentCache.Remove($Key)
            return $null
        }
        return $Entry
    }

    static [void] ClearDeploymentCache() { [VCFAMachine]::DeploymentCache.Clear() }

    # --- Origin from the resource, and the OS from its properties
    hidden [void] UseResourceDetails([VCFADeploymentResource]$Resource) {
        $this.ResourceOrigin = $Resource.Origin
        $ResourceProperties = [VCFAObject]::ToHashtable($Resource.Properties)
        $this.ResourceOsType = [VCFAMachine]::FirstValue($ResourceProperties, @('osType', 'os.type', 'guestOsFamily'))
        $this.ResourceOperatingSystem = [VCFAMachine]::FirstValue($ResourceProperties, @('softwareName', 'guestOS', 'guestOsName', 'osName'))
    }

    static [string] FirstValue([hashtable]$Table, [string[]]$Keys) {
        if ($null -eq $Table) { return $null }
        foreach ($Key in $Keys) { if ($Table.ContainsKey($Key) -and "$($Table[$Key])") { return "$($Table[$Key])" } }
        return $null
    }

    hidden [void] ApplyDeploymentDetails([psobject]$DeploymentData, [VCFADeploymentResource[]]$Resources) {
        $this.DeploymentOwner = $DeploymentData.ownedBy
        $this.DeploymentOwnerType = $DeploymentData.ownerType
        $MatchedResource = if ($Resources.Count) { [VCFAMachine]::FindResource($Resources, $this) } else { $null }
        if ($null -ne $MatchedResource) {
            $this.DeploymentResourceCache = $MatchedResource
            $this.UseResourceDetails($MatchedResource)
        }
        $this.DeploymentDetailsLoaded = $true
    }

    # --- Match a machine to its deployment resource. The deployment API does not document a link
    # --- to the iaas machine id, so several signals are tried, most specific first:
    # ---   1. properties.resourceId equals the machine id
    # ---   2. properties.resourceLink or properties.id ends in /<machine id>  (/resources/compute/<id>)
    # ---   3. a machine-type resource whose properties.resourceName is the machine name
    # ---   4. the only machine-type resource in the deployment
    static [VCFADeploymentResource] FindResource([VCFADeploymentResource[]]$Resources, [VCFAMachine]$Machine) {
        foreach ($Resource in $Resources) {
            $Properties = $Resource.Properties
            if ($null -eq $Properties) { continue }
            if ($Properties.resourceId -and "$($Properties.resourceId)" -eq $Machine.Id) { return $Resource }
            foreach ($Link in @($Properties.resourceLink, $Properties.id)) {
                if ($Link -and "$Link".EndsWith("/$($Machine.Id)")) { return $Resource }
            }
        }
        $MachineResources = @($Resources | Where-Object { $_.Type -match 'Machine|Instance' })
        $ByName = @($MachineResources | Where-Object { $_.Properties.resourceName -and $_.Properties.resourceName -eq $Machine.Name })
        if ($ByName.Count -eq 1) { return $ByName[0] }
        if ($MachineResources.Count -eq 1) { return $MachineResources[0] }
        return $null
    }

    # ============================================================================ lookups

    static [VCFAMachine] Get([VCFAConnection]$Connection, [string]$Id) {
        return [VCFAMachine]::new($Connection.Get("/iaas/api/machines/$Id"), $Connection)
    }

    # --- $Filter: an OData $filter expression, e.g. "powerState eq 'ON'"; empty for all machines
    static [VCFAMachine[]] Query([VCFAConnection]$Connection, [string]$Filter) {
        $Query = @{}
        if ($Filter) { $Query['$filter'] = $Filter }
        return @($Connection.GetItems('/iaas/api/machines', $Query) | ForEach-Object { [VCFAMachine]::new($_, $Connection) })
    }

    # --- Provision a machine through the iaas API (no template, catalog or day-2 policies).
    # --- $Specification: the iaas MachineSpecification, e.g.
    # ---   @{ name = 'web01'; projectId = '<id>'; flavor = 'small'; image = 'ubuntu'; tags = @(@{ key = 'env'; value = 'dev' }) }
    # --- The request's GetMachines() returns the new machine once it has finished.
    static [VCFAIaasRequest] Create([VCFAConnection]$Connection, [hashtable]$Specification) {
        return [VCFAIaasRequest]::new($Connection.Request('POST', '/iaas/api/machines', $null, $Specification), $Connection)
    }
}
