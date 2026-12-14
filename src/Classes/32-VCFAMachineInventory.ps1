# ------------------------------------------------------------------------------------------------
# VCFAMachineInventoryItem: a machine as the deployment API sees it, for reports.
#
# One paged list of deployment resources (GET /deployment/api/resources, machine resource types,
# expand=deployment) gives each machine's owner, origin, OS, power state and address, without
# reading the iaas machines or each deployment. It is a VCFADeploymentResource, so day-2 actions
# work on it directly; GetMachine() returns the full iaas VCFAMachine.
#
# Only machines in deployments are listed (machines the deployment API knows, including onboarded
# ones). Use Get-VCFAMachine for machines outside deployments.
# ------------------------------------------------------------------------------------------------

class VCFAMachineInventoryItem : VCFADeploymentResource {

    [string]$MachineId
    [VCFAPowerState]$PowerState
    [string]$Address
    [string]$OsType
    [string]$OperatingSystem
    [string]$OwnedBy
    [string]$OwnerType
    [string]$DeploymentName
    # --- The resource's name in its template (e.g. Cloud_vSphere_Machine_1). Name is the machine name.
    [string]$ComponentName

    # --- Resource types listed by default (Get-VCFAMachineInventory -ResourceType overrides them)
    static [string[]]$MachineResourceTypes = @(
        'Cloud.vSphere.Machine', 'Cloud.Machine', 'Cloud.AWS.EC2.Instance', 'Cloud.Azure.Machine', 'Cloud.GCP.Machine'
    )

    VCFAMachineInventoryItem([psobject]$Data, [VCFAConnection]$Connection) : base($Data, $Connection) { }

    hidden [void] Populate([psobject]$Data) {
        ([VCFADeploymentResource]$this).Populate($Data)
        $ResourceProperties = [VCFAObject]::ToHashtable($Data.properties)
        $this.ComponentName = $Data.name
        if ($ResourceProperties['resourceName']) { $this.Name = $ResourceProperties['resourceName'] }

        $this.MachineId = $ResourceProperties['resourceId']
        if (-not $this.MachineId -and "$($ResourceProperties['resourceLink'])" -like '*/machines/*') {
            $this.MachineId = [VCFAObject]::IdFromLink($ResourceProperties['resourceLink'])
        }
        $this.PowerState = [VCFAMachine]::ParsePowerState($ResourceProperties['powerState'])
        $this.Address = $ResourceProperties['address']
        $this.OsType = [VCFAMachine]::FirstValue($ResourceProperties, @('osType', 'os.type', 'guestOsFamily'))
        $this.OperatingSystem = [VCFAMachine]::FirstValue($ResourceProperties, @('softwareName', 'guestOS', 'guestOsName', 'osName'))

        $this.OwnedBy = $null
        $this.OwnerType = $null
        $this.DeploymentName = $null
        if ($null -ne $Data.deployment) {
            $this.OwnedBy = $Data.deployment.ownedBy
            $this.OwnerType = $Data.deployment.ownerType
            $this.DeploymentName = $Data.deployment.name
            if (-not $this.DeploymentId) { $this.DeploymentId = $Data.deployment.id }
        }
    }

    # --- Re-read with the deployment expanded, so OwnedBy stays filled
    hidden [string] SelfPath() { return "/deployment/api/resources/$($this.Id)?expand=deployment" }

    # --- The full iaas machine
    [VCFAMachine] GetMachine() {
        if ($this.MachineId) { return [VCFAMachine]::Get($this.Connection, $this.MachineId) }
        return ([VCFADeploymentResource]$this).GetMachine()
    }

    # --- $Query: deployment API parameters, e.g. @{ projects = '<id>'; origin = 'ONBOARDED'; search = 'web' }.
    # --- resourceTypes and expand are set unless $Query has them.
    static [VCFAMachineInventoryItem[]] Query([VCFAConnection]$Connection, [hashtable]$Query) {
        $Parameters = @{ resourceTypes = [VCFAMachineInventoryItem]::MachineResourceTypes; expand = 'deployment' }
        if ($Query) { foreach ($Key in $Query.Keys) { $Parameters[$Key] = $Query[$Key] } }
        return @($Connection.GetItems('/deployment/api/resources', $Parameters) | ForEach-Object { [VCFAMachineInventoryItem]::new($_, $Connection) })
    }
}
