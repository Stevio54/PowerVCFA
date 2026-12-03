# ------------------------------------------------------------------------------------------------
# Deployments, their resources, and day-2 actions (deployment API, /deployment/api)
#
# Day-2 actions differ per deployment and resource type and include custom and ABX actions, so
# they are discovered from the server (GetActions) rather than built in. Requests made through
# InvokeAction go through Service Broker, so day-2 policies and approvals apply.
# ------------------------------------------------------------------------------------------------

class VCFADeployment : VCFAObject {

    [string]$Description
    [string]$Status
    [string]$ProjectId
    [string]$ProjectName
    [string]$OwnedBy
    [string]$CreatedBy
    [Nullable[datetime]]$CreatedAt
    [Nullable[datetime]]$LastUpdatedAt
    [Nullable[datetime]]$LeaseExpireAt
    [string]$BlueprintId
    [string]$BlueprintVersion
    [string]$CatalogItemId
    [string]$CatalogItemVersion
    [hashtable]$Inputs
    [string]$LastRequestStatus

    VCFADeployment([psobject]$Data, [VCFAConnection]$Connection) : base($Data, $Connection) { }

    hidden [string] SelfPath() { return "/deployment/api/deployments/$($this.Id)?expandProject=true&expandLastRequest=true" }

    hidden [void] Populate([psobject]$Data) {
        $this.Description = $Data.description
        $this.Status = $Data.status
        $this.ProjectId = $Data.projectId
        $this.ProjectName = $Data.project.name
        $this.OwnedBy = $Data.ownedBy
        $this.CreatedBy = $Data.createdBy
        $this.CreatedAt = [VCFAObject]::ToDate($Data.createdAt)
        $this.LastUpdatedAt = [VCFAObject]::ToDate($Data.lastUpdatedAt)
        $this.LeaseExpireAt = [VCFAObject]::ToDate($Data.leaseExpireAt)
        $this.BlueprintId = $Data.blueprintId
        $this.BlueprintVersion = $Data.blueprintVersion
        $this.CatalogItemId = $Data.catalogItemId
        $this.CatalogItemVersion = $Data.catalogItemVersion
        $this.Inputs = [VCFAObject]::ToHashtable($Data.inputs)
        $this.LastRequestStatus = $Data.lastRequest.status
    }

    # ============================================================================ navigation

    [VCFADeploymentResource[]] GetResources() { return $this.GetResources([string[]]@()) }

    [VCFADeploymentResource[]] GetResources([string[]]$ResourceTypes) {
        $Query = @{}
        if ($ResourceTypes) { $Query.resourceTypes = $ResourceTypes }
        $Connection = $this.Connection
        $DeploymentId = $this.Id
        return @($Connection.GetItems("/deployment/api/deployments/$DeploymentId/resources", $Query) | ForEach-Object {
            [VCFADeploymentResource]::new($_, $Connection, $DeploymentId)
        })
    }

    [VCFAMachine[]] GetMachines() {
        return [VCFAMachine]::Query($this.Connection, "deploymentId eq '$($this.Id)'")
    }

    [VCFAProject] GetProject() {
        if (-not $this.ProjectId) { return $null }
        return [VCFAProject]::Get($this.Connection, $this.ProjectId)
    }

    [VCFADeploymentResource] GetResource([string]$ResourceId) {
        return [VCFADeploymentResource]::new($this.Connection.Get("/deployment/api/deployments/$($this.Id)/resources/$ResourceId"), $this.Connection, $this.Id)
    }

    [VCFADeploymentRequest[]] GetRequests() { return $this.GetRequests($false) }

    # --- $InProgressOnly: only requests that have not finished
    [VCFADeploymentRequest[]] GetRequests([bool]$InProgressOnly) {
        $Connection = $this.Connection
        $Query = @{}
        if ($InProgressOnly) { $Query.inprogressRequests = $true }
        return @($Connection.GetItems("/deployment/api/deployments/$($this.Id)/requests", $Query) | ForEach-Object { [VCFADeploymentRequest]::new($_, $Connection) })
    }

    # --- The deployment's history: one entry per request, with its inputs, outputs and status
    [VCFADeploymentUserEvent[]] GetUserEvents() {
        $Connection = $this.Connection
        $DeploymentId = $this.Id
        return @($Connection.GetItems("/deployment/api/deployments/$DeploymentId/userEvents", $null) | ForEach-Object { [VCFADeploymentUserEvent]::new($_, $Connection, $DeploymentId) })
    }

    [psobject[]] GetExpenseHistory() { return $this.GetExpenseHistory($null, $null, $null) }

    # --- $From / $To: optional range. $Interval: the server's bucket size, e.g. DAILY, WEEKLY, MONTHLY.
    # --- Returns one row per bucket: Timestamp, Value, Currency, Interval
    [psobject[]] GetExpenseHistory([Nullable[datetime]]$From, [Nullable[datetime]]$To, [string]$Interval) {
        $Query = @{}
        if ($From) { $Query.from = $From.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
        if ($To) { $Query.to = $To.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ') }
        if ($Interval) { $Query.interval = $Interval }
        $History = $this.Connection.Request('GET', "/deployment/api/deployments/$($this.Id)/expense-history", $Query, $null)
        $DeploymentName = $this.Name
        return @($History.data | Where-Object { $null -ne $_ } | ForEach-Object {
            [pscustomobject]@{
                PSTypeName = 'VCFADeploymentExpense'
                Deployment = $DeploymentName
                Timestamp  = [VCFAObject]::ToDate($_.timestamp)
                Value      = $_.value
                Currency   = $History.currency
                Interval   = $History.interval
            }
        })
    }

    # ============================================================================ changes

    # --- Rename or re-describe the deployment. $null leaves a field unchanged.
    [VCFADeployment] Update([string]$NewName, [object]$Description) { return $this.Update($NewName, $Description, $null) }

    [VCFADeployment] Update([string]$NewName, [object]$Description, [string]$IconId) {
        $Body = @{}
        if ($NewName) { $Body.name = $NewName }
        if ($null -ne $Description) { $Body.description = $Description }
        if ($IconId) { $Body.iconId = $IconId }
        if ($Body.Count -eq 0) { return $this }
        $this.Connection.Request('PATCH', "/deployment/api/deployments/$($this.Id)", $null, $Body) | Out-Null
        $this.Refresh()
        return $this
    }

    # ============================================================================ day-2 actions

    [VCFADeploymentAction[]] GetActions() {
        return [VCFADeploymentAction]::List($this.Connection, $this.Id, $null)
    }

    [VCFADeploymentAction] GetAction([string]$ActionId) {
        return [VCFADeploymentAction]::Get($this.Connection, $this.Id, $null, $ActionId)
    }

    [VCFADeploymentRequest] InvokeAction([string]$ActionId) { return $this.InvokeAction($ActionId, @{}, $null) }

    [VCFADeploymentRequest] InvokeAction([string]$ActionId, [hashtable]$Inputs) { return $this.InvokeAction($ActionId, $Inputs, $null) }

    [VCFADeploymentRequest] InvokeAction([string]$ActionId, [hashtable]$Inputs, [string]$Reason) {
        return $this.GetAction($ActionId).Invoke($Inputs, $Reason)
    }

    [VCFADeploymentRequest] PowerOn() { return $this.InvokeAction('Deployment.PowerOn') }

    [VCFADeploymentRequest] PowerOff() { return $this.InvokeAction('Deployment.PowerOff') }

    [VCFADeploymentRequest] Delete() { return $this.Delete($false) }

    # --- $Force asks the server to remove the deployment even if deleting its resources fails
    [VCFADeploymentRequest] Delete([bool]$Force) {
        $Query = @{}
        if ($Force) { $Query.forceDelete = $true }
        $Response = $this.Connection.Request('DELETE', "/deployment/api/deployments/$($this.Id)", $Query, $null)
        return [VCFADeploymentRequest]::new($Response, $this.Connection)
    }

    # ============================================================================ lookups

    static [VCFADeployment] Get([VCFAConnection]$Connection, [string]$Id) {
        $Data = $Connection.Request('GET', "/deployment/api/deployments/$Id", @{ expandProject = $true; expandLastRequest = $true }, $null)
        return [VCFADeployment]::new($Data, $Connection)
    }

    # --- True when a deployment with this name exists (names are unique per organization)
    static [bool] NameExists([VCFAConnection]$Connection, [string]$Name) {
        try {
            $Connection.Get("/deployment/api/deployments/names/$([uri]::EscapeDataString($Name))") | Out-Null
            return $true
        }
        catch {
            if ([VCFAObject]::IsHttpStatus($_, 404)) { return $false }
            throw
        }
    }

    # --- $Query: deployment API list parameters, e.g. @{ projects = 'id'; status = 'CREATE_FAILED'; search = 'web' }
    static [VCFADeployment[]] Query([VCFAConnection]$Connection, [hashtable]$Query) {
        $Merged = @{ expandProject = $true; expandLastRequest = $true }
        if ($Query) { foreach ($Key in $Query.Keys) { $Merged[$Key] = $Query[$Key] } }
        return @($Connection.GetItems('/deployment/api/deployments', $Merged) | ForEach-Object { [VCFADeployment]::new($_, $Connection) })
    }
}

class VCFADeploymentResource : VCFAObject {

    [string]$Type
    [string]$DeploymentId
    [string]$ProjectId
    [string]$SyncStatus
    [string]$Origin
    [Nullable[datetime]]$CreatedAt
    [psobject]$Properties

    VCFADeploymentResource([psobject]$Data, [VCFAConnection]$Connection) : base($Data, $Connection) { }

    # --- Older servers leave deploymentId off resources listed under a deployment
    VCFADeploymentResource([psobject]$Data, [VCFAConnection]$Connection, [string]$DeploymentId) : base($Data, $Connection) {
        if (-not $this.DeploymentId) { $this.DeploymentId = $DeploymentId }
    }

    hidden [string] SelfPath() { return "/deployment/api/deployments/$($this.DeploymentId)/resources/$($this.Id)" }

    hidden [void] Populate([psobject]$Data) {
        $this.Type = $Data.type
        if ($Data.deploymentId) { $this.DeploymentId = $Data.deploymentId }
        $this.ProjectId = $Data.projectId
        $this.SyncStatus = $Data.syncStatus
        $this.Origin = $Data.origin
        $this.CreatedAt = [VCFAObject]::ToDate($Data.createdAt)
        $this.Properties = $Data.properties
    }

    [VCFADeployment] GetDeployment() { return [VCFADeployment]::Get($this.Connection, $this.DeploymentId) }

    # --- The iaas machine behind a machine resource ($null for other resource types)
    [VCFAMachine] GetMachine() {
        if ($this.Type -notmatch 'Machine|Instance') { return $null }
        $MachineId = $null
        if ($null -ne $this.Properties) {
            $MachineId = $this.Properties.resourceId
            if (-not $MachineId -and "$($this.Properties.resourceLink)" -like '*/machines/*') { $MachineId = [VCFAObject]::IdFromLink($this.Properties.resourceLink) }
        }
        if ($MachineId) { return [VCFAMachine]::Get($this.Connection, $MachineId) }
        $ResourceName = if ($null -ne $this.Properties) { $this.Properties.resourceName } else { $this.Name }
        $Candidates = @([VCFAMachine]::Query($this.Connection, "deploymentId eq '$($this.DeploymentId)'") | Where-Object { $_.Name -eq $ResourceName })
        if ($Candidates.Count -eq 1) { return $Candidates[0] }
        return $null
    }

    # --- Requests (create, day-2 actions) that targeted this resource
    [VCFADeploymentRequest[]] GetRequests() {
        $Connection = $this.Connection
        return @($Connection.GetItems("/deployment/api/resources/$($this.Id)/requests", $null) | ForEach-Object { [VCFADeploymentRequest]::new($_, $Connection) })
    }

    # --- Delete the resource. The server runs this as a Delete day-2 action, so policies apply.
    [VCFADeploymentRequest] Delete() {
        $Response = $this.Connection.Request('DELETE', "/deployment/api/deployments/$($this.DeploymentId)/resources/$($this.Id)", $null, $null)
        return [VCFADeploymentRequest]::new($Response, $this.Connection)
    }

    [VCFADeploymentAction[]] GetActions() {
        return [VCFADeploymentAction]::List($this.Connection, $this.DeploymentId, $this.Id)
    }

    [VCFADeploymentAction] GetAction([string]$ActionId) {
        return [VCFADeploymentAction]::Get($this.Connection, $this.DeploymentId, $this.Id, $ActionId)
    }

    [VCFADeploymentRequest] InvokeAction([string]$ActionId) { return $this.InvokeAction($ActionId, @{}, $null) }

    [VCFADeploymentRequest] InvokeAction([string]$ActionId, [hashtable]$Inputs) { return $this.InvokeAction($ActionId, $Inputs, $null) }

    [VCFADeploymentRequest] InvokeAction([string]$ActionId, [hashtable]$Inputs, [string]$Reason) {
        return $this.GetAction($ActionId).Invoke($Inputs, $Reason)
    }

    # ============================================================================ lookups

    static [VCFADeploymentResource] Get([VCFAConnection]$Connection, [string]$Id) {
        return [VCFADeploymentResource]::new($Connection.Get("/deployment/api/resources/$Id"), $Connection)
    }

    # --- Resources across all deployments. $Query: deployment API parameters, e.g.
    # --- @{ resourceTypes = 'Cloud.vSphere.Machine'; projects = '<id>'; search = 'web'; tags = 'env:prod' }
    static [VCFADeploymentResource[]] Query([VCFAConnection]$Connection, [hashtable]$Query) {
        return @($Connection.GetItems('/deployment/api/resources', $Query) | ForEach-Object { [VCFADeploymentResource]::new($_, $Connection) })
    }
}

class VCFADeploymentAction : VCFAObject {

    [string]$DisplayName
    [string]$Description
    [bool]$Valid
    [string]$ActionType
    [psobject]$InputSchema
    [string]$TargetDeploymentId
    [string]$TargetResourceId

    VCFADeploymentAction([psobject]$Data, [VCFAConnection]$Connection, [string]$DeploymentId, [string]$ResourceId) : base($Data, $Connection) {
        $this.TargetDeploymentId = $DeploymentId
        $this.TargetResourceId = $ResourceId
    }

    hidden [void] Populate([psobject]$Data) {
        $this.DisplayName = $Data.displayName
        $this.Description = $Data.description
        $this.Valid = $Data.valid -ne $false
        $this.ActionType = $Data.actionType
        $this.InputSchema = $Data.schema
    }

    hidden [string] BasePath() {
        if ($this.TargetResourceId) { return "/deployment/api/deployments/$($this.TargetDeploymentId)/resources/$($this.TargetResourceId)" }
        return "/deployment/api/deployments/$($this.TargetDeploymentId)"
    }

    hidden [string] SelfPath() { return "$($this.BasePath())/actions/$($this.Id)" }

    [VCFADeploymentRequest] Invoke() { return $this.Invoke(@{}, $null) }

    [VCFADeploymentRequest] Invoke([hashtable]$Inputs) { return $this.Invoke($Inputs, $null) }

    [VCFADeploymentRequest] Invoke([hashtable]$Inputs, [string]$Reason) {
        if (-not $this.Valid) {
            Write-Warning -Message "Action $($this.Id) is not currently valid for this target; the server may reject it"
        }
        $Body = @{ actionId = $this.Id; inputs = $(if ($Inputs) { $Inputs } else { @{} }) }
        if ($Reason) { $Body.reason = $Reason }
        $Response = $this.Connection.Request('POST', "$($this.BasePath())/requests", $null, $Body)
        return [VCFADeploymentRequest]::new($Response, $this.Connection)
    }

    [string] ToString() { return $this.Id }

    # --- $ResourceId empty = actions on the deployment itself
    static [VCFADeploymentAction[]] List([VCFAConnection]$Connection, [string]$DeploymentId, [string]$ResourceId) {
        $Path = "/deployment/api/deployments/$DeploymentId"
        if ($ResourceId) { $Path += "/resources/$ResourceId" }
        return @($Connection.GetItems("$Path/actions", $null) | ForEach-Object { [VCFADeploymentAction]::new($_, $Connection, $DeploymentId, $ResourceId) })
    }

    static [VCFADeploymentAction] Get([VCFAConnection]$Connection, [string]$DeploymentId, [string]$ResourceId, [string]$ActionId) {
        $Path = "/deployment/api/deployments/$DeploymentId"
        if ($ResourceId) { $Path += "/resources/$ResourceId" }
        return [VCFADeploymentAction]::new($Connection.Get("$Path/actions/$ActionId"), $Connection, $DeploymentId, $ResourceId)
    }
}
