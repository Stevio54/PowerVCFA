# ------------------------------------------------------------------------------------------------
# VCFAProject (iaas /iaas/api/projects)
# ------------------------------------------------------------------------------------------------

class VCFAProject : VCFAObject {

    [string]$Description
    [string]$OrgId
    [string[]]$Administrators
    [string[]]$Members
    [string[]]$Viewers
    [string[]]$Supervisors
    [string[]]$ZoneIds
    [string]$MachineNamingTemplate
    [int]$OperationTimeout
    [bool]$SharedResources
    [string]$PlacementPolicy
    [hashtable]$CustomProperties
    [Nullable[datetime]]$CreatedAt
    [Nullable[datetime]]$UpdatedAt

    VCFAProject([psobject]$Data, [VCFAConnection]$Connection) : base($Data, $Connection) { }

    hidden [string] SelfPath() { return "/iaas/api/projects/$($this.Id)" }

    hidden [void] Populate([psobject]$Data) {
        $this.Description = $Data.description
        $this.OrgId = $Data.orgId
        $this.Administrators = @($Data.administrators | ForEach-Object { $_.email })
        $this.Members = @($Data.members | ForEach-Object { $_.email })
        $this.Viewers = @($Data.viewers | ForEach-Object { $_.email })
        $this.Supervisors = @($Data.supervisors | ForEach-Object { $_.email })
        $this.ZoneIds = @($Data.zones | ForEach-Object { $_.zoneId })
        $this.MachineNamingTemplate = $Data.machineNamingTemplate
        $this.OperationTimeout = [int]$Data.operationTimeout
        $this.SharedResources = [bool]$Data.sharedResources
        $this.PlacementPolicy = $Data.placementPolicy
        $this.CustomProperties = [VCFAObject]::ToHashtable($Data.customProperties)
        $this.CreatedAt = [VCFAObject]::ToDate($Data.createdAt)
        $this.UpdatedAt = [VCFAObject]::ToDate($Data.updatedAt)
    }

    [VCFADeployment[]] GetDeployments() {
        return [VCFADeployment]::Query($this.Connection, @{ projects = $this.Id })
    }

    [VCFAMachine[]] GetMachines() {
        return [VCFAMachine]::Query($this.Connection, "projectId eq '$($this.Id)'")
    }

    # --- How many deployments use the project (a project with deployments cannot be deleted)
    [int] GetDeploymentCount() {
        return [int]$this.Connection.Get("/deployment/api/projects/$($this.Id)/deployment-count").totalElements
    }

    # ============================================================================ changes

    # --- $Changes: iaas ProjectSpecification fields to change, e.g. @{ description = 'x'; operationTimeout = 3600 }.
    # --- Lists such as members replace the current list. The server requires the name, so the current
    # --- name is sent unless $Changes renames the project.
    [VCFAProject] Update([hashtable]$Changes) {
        $Body = @{}
        foreach ($Key in $Changes.Keys) { $Body[$Key] = $Changes[$Key] }
        if (-not $Body.ContainsKey('name')) { $Body.name = $this.Name }
        $this.Load($this.Connection.Request('PATCH', "/iaas/api/projects/$($this.Id)", $null, $Body))
        return $this
    }

    # --- Fails (409) while deployments still use the project
    [void] Delete() {
        $this.Connection.Request('DELETE', "/iaas/api/projects/$($this.Id)", $null, $null) | Out-Null
    }

    # ============================================================================ cloud zones

    [VCFAProjectZoneAssignment[]] GetZoneAssignments() {
        $Connection = $this.Connection
        $ProjectId = $this.Id
        return @($Connection.GetItems("/iaas/api/projects/$ProjectId/zones", $null) | ForEach-Object { [VCFAProjectZoneAssignment]::new($_, $Connection, $ProjectId) })
    }

    # --- Replace all zone assignments. Each entry: @{ zoneId = '<id>'; priority = 1; maxNumberInstances = 0;
    # --- cpuLimit = 0; memoryLimitMB = 0; storageLimitGB = 0 } (0 = no limit), or a VCFAProjectZoneAssignment.
    [VCFAIaasRequest] SetZoneAssignments([object[]]$Assignments) {
        $Specifications = @($Assignments | Where-Object { $null -ne $_ } | ForEach-Object {
            if ($_ -is [VCFAProjectZoneAssignment]) { $_.ToSpecification() } else { $_ }
        })
        $Body = @{ zoneAssignmentSpecifications = $Specifications }
        return [VCFAIaasRequest]::new($this.Connection.Request('PUT', "/iaas/api/projects/$($this.Id)/zones", $null, $Body), $this.Connection)
    }

    # --- Add or replace one zone's assignment and keep the others
    [VCFAIaasRequest] AddZoneAssignment([hashtable]$Assignment) {
        if (-not $Assignment.zoneId) { throw 'The assignment needs a zoneId' }
        $ZoneId = $Assignment.zoneId
        $Keep = @($this.GetZoneAssignments() | Where-Object { $_.ZoneId -ne $ZoneId } | ForEach-Object { $_.ToSpecification() })
        return $this.SetZoneAssignments(@($Keep) + @($Assignment))
    }

    [VCFAIaasRequest] RemoveZoneAssignment([string]$ZoneId) {
        $Current = $this.GetZoneAssignments()
        if (-not ($Current | Where-Object { $_.ZoneId -eq $ZoneId })) { throw "Zone $ZoneId is not assigned to project $this" }
        return $this.SetZoneAssignments(@($Current | Where-Object { $_.ZoneId -ne $ZoneId } | ForEach-Object { $_.ToSpecification() }))
    }

    # ============================================================================ resource tags
    # Tags the project adds to every resource provisioned in it

    [hashtable] GetResourceTags() {
        return [VCFAObject]::TagsToHashtable($this.Connection.Get("/iaas/api/projects/$($this.Id)/resource-metadata").tags)
    }

    # --- Replaces the project's resource tags
    [VCFAProject] SetResourceTags([hashtable]$Tags) {
        $Body = @{ tags = [VCFAObject]::HashtableToTags($Tags) }
        $this.Load($this.Connection.Request('PATCH', "/iaas/api/projects/$($this.Id)/resource-metadata", $null, $Body))
        return $this
    }

    # ============================================================================ users and groups (project-service API)
    # $Role: administrator, member, viewer or supervisor. $Type: user or group.

    [VCFAProject] AddPrincipal([string]$Email, [string]$Role) { return $this.AddPrincipal($Email, $Role, 'user') }

    [VCFAProject] AddPrincipal([string]$Email, [string]$Role, [string]$Type) {
        return $this.ModifyPrincipals(@(@{ email = $Email; role = $Role.ToLowerInvariant(); type = $Type.ToLowerInvariant() }), @())
    }

    [VCFAProject] RemovePrincipal([string]$Email, [string]$Role) { return $this.RemovePrincipal($Email, $Role, 'user') }

    [VCFAProject] RemovePrincipal([string]$Email, [string]$Role, [string]$Type) {
        return $this.ModifyPrincipals(@(), @(@{ email = $Email; role = $Role.ToLowerInvariant(); type = $Type.ToLowerInvariant() }))
    }

    # --- $Modify / $Remove: @{ email; role; type } entries. Only the principals named change.
    [VCFAProject] ModifyPrincipals([hashtable[]]$Modify, [hashtable[]]$Remove) {
        $Body = @{ modify = @($Modify | Where-Object { $_ }); remove = @($Remove | Where-Object { $_ }) }
        $this.Connection.Request('PATCH', "/project-service/api/projects/$($this.Id)/principals", $null, $Body) | Out-Null
        $this.Refresh()
        return $this
    }

    # --- Ask the server to re-read group membership for the project's principals
    [void] SyncPrincipals() {
        $this.Connection.Request('POST', "/project-service/api/projects/$($this.Id)/sync-principals", $null, $null) | Out-Null
    }

    # ============================================================================ lookups

    static [VCFAProject] Get([VCFAConnection]$Connection, [string]$Id) {
        return [VCFAProject]::new($Connection.Get("/iaas/api/projects/$Id"), $Connection)
    }

    static [VCFAProject[]] Query([VCFAConnection]$Connection, [string]$Filter) {
        $Query = @{}
        if ($Filter) { $Query['$filter'] = $Filter }
        return @($Connection.GetItems('/iaas/api/projects', $Query) | ForEach-Object { [VCFAProject]::new($_, $Connection) })
    }

    # --- $Specification: the iaas ProjectSpecification, e.g. @{ name = 'Eng'; members = @(@{ email = 'a@corp' }) }
    static [VCFAProject] Create([VCFAConnection]$Connection, [hashtable]$Specification) {
        return [VCFAProject]::new($Connection.Request('POST', '/iaas/api/projects', $null, $Specification), $Connection)
    }

    # --- 'a@corp', 'b@corp' -> @(@{ email = 'a@corp' }, ...) as the iaas API expects
    static [hashtable[]] ToUsers([string[]]$Emails) {
        return @($Emails | Where-Object { $_ } | ForEach-Object { @{ email = $_ } })
    }
}

# --- A cloud zone assigned to a project, with its limits and current use (0 = no limit)
class VCFAProjectZoneAssignment : VCFAObject {

    [string]$ProjectId
    [string]$ZoneId
    [int]$Priority
    [int]$MaxNumberInstances
    [int]$AllocatedInstancesCount
    [int]$CpuLimit
    [int]$AllocatedCpu
    [long]$MemoryLimitMB
    [long]$AllocatedMemoryMB
    [long]$StorageLimitGB
    [double]$AllocatedStorageGB

    VCFAProjectZoneAssignment([psobject]$Data, [VCFAConnection]$Connection, [string]$ProjectId) : base($Data, $Connection) {
        $this.ProjectId = $ProjectId
    }

    hidden [void] Populate([psobject]$Data) {
        $this.ZoneId = $Data.zoneId
        $this.Priority = [int]$Data.priority
        $this.MaxNumberInstances = [int]$Data.maxNumberInstances
        $this.AllocatedInstancesCount = [int]$Data.allocatedInstancesCount
        $this.CpuLimit = [int]$Data.cpuLimit
        $this.AllocatedCpu = [int]$Data.allocatedCpu
        $this.MemoryLimitMB = [long]$Data.memoryLimitMB
        $this.AllocatedMemoryMB = [long]$Data.allocatedMemoryMB
        $this.StorageLimitGB = [long]$Data.storageLimitGB
        $this.AllocatedStorageGB = [double]$Data.allocatedStorageGB
    }

    # --- The assignment as the PUT /zones body expects it
    [hashtable] ToSpecification() {
        return @{
            zoneId = $this.ZoneId; priority = $this.Priority; maxNumberInstances = $this.MaxNumberInstances
            cpuLimit = $this.CpuLimit; memoryLimitMB = $this.MemoryLimitMB; storageLimitGB = $this.StorageLimitGB
        }
    }

    [string] ToString() { return $this.ZoneId }
}
