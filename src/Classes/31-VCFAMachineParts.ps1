# ------------------------------------------------------------------------------------------------
# Objects that belong to a machine: snapshots, disks and network interfaces (iaas API)
#
# Each keeps a hidden reference to the machine it came from, so methods such as Revert() and
# Remove() follow the machine's VCFAMachineOperationRoute (day-2 action when it is deployed).
# ------------------------------------------------------------------------------------------------

class VCFAMachineSnapshot : VCFAObject {

    [string]$MachineId
    [string]$MachineName
    [string]$Description
    [bool]$IsCurrent
    [string]$Owner
    [Nullable[datetime]]$CreatedAt
    hidden [VCFAMachine]$Machine

    VCFAMachineSnapshot([psobject]$Data, [VCFAConnection]$Connection, [VCFAMachine]$Machine) : base($Data, $Connection) {
        $this.Machine = $Machine
        $this.MachineId = $Machine.Id
        $this.MachineName = $Machine.Name
    }

    hidden [string] SelfPath() { return "/iaas/api/machines/$($this.MachineId)/snapshots/$($this.Id)" }

    hidden [void] Populate([psobject]$Data) {
        $this.Description = $Data.description
        $this.IsCurrent = [bool]$Data.isCurrent
        $this.Owner = $Data.owner
        $this.CreatedAt = [VCFAObject]::ToDate($Data.createdAt)
    }

    [VCFAMachine] GetMachine() { return $this.Machine }

    [VCFARequest] Revert() { return $this.Machine.RevertToSnapshot($this.Id) }

    [VCFARequest] Revert([VCFAMachineOperationRoute]$Route) { return $this.Machine.RevertToSnapshot($this.Id, $Route) }

    [VCFARequest] Remove() { return $this.Machine.RemoveSnapshot($this.Id) }

    [VCFARequest] Remove([VCFAMachineOperationRoute]$Route) { return $this.Machine.RemoveSnapshot($this.Id, $Route) }

    # --- The list endpoint returns a plain array
    static [VCFAMachineSnapshot[]] List([VCFAMachine]$Machine) {
        $Connection = $Machine.Connection
        return @($Connection.GetItems("/iaas/api/machines/$($Machine.Id)/snapshots", $null) | ForEach-Object { [VCFAMachineSnapshot]::new($_, $Connection, $Machine) })
    }

    static [VCFAMachineSnapshot] Get([VCFAMachine]$Machine, [string]$SnapshotId) {
        return [VCFAMachineSnapshot]::new($Machine.Connection.Get("/iaas/api/machines/$($Machine.Id)/snapshots/$SnapshotId"), $Machine.Connection, $Machine)
    }
}

class VCFAMachineDisk : VCFAObject {

    [string]$MachineId
    [string]$MachineName
    [string]$Description
    [int]$CapacityGB
    [string]$Status
    [string]$Type
    [bool]$Persistent
    [string]$ExternalId
    [string]$ProjectId
    [string]$DeploymentId
    [hashtable]$Tags
    [hashtable]$CustomProperties
    [Nullable[datetime]]$CreatedAt
    hidden [VCFAMachine]$Machine

    VCFAMachineDisk([psobject]$Data, [VCFAConnection]$Connection, [VCFAMachine]$Machine) : base($Data, $Connection) {
        $this.Machine = $Machine
        $this.MachineId = $Machine.Id
        $this.MachineName = $Machine.Name
    }

    hidden [string] SelfPath() { return "/iaas/api/machines/$($this.MachineId)/disks/$($this.Id)" }

    hidden [void] Populate([psobject]$Data) {
        $this.Description = $Data.description
        $this.CapacityGB = [int]$Data.capacityInGB
        $this.Status = $Data.status
        $this.Type = $Data.type
        $this.Persistent = [bool]$Data.persistent
        $this.ExternalId = $Data.externalId
        $this.ProjectId = $Data.projectId
        $this.DeploymentId = $Data.deploymentId
        $this.Tags = [VCFAObject]::TagsToHashtable($Data.tags)
        $this.CustomProperties = [VCFAObject]::ToHashtable($Data.customProperties)
        $this.CreatedAt = [VCFAObject]::ToDate($Data.createdAt)
    }

    [VCFAMachine] GetMachine() { return $this.Machine }

    # --- Detach from the machine (iaas API). A persistent disk is kept as a block device.
    [VCFAIaasRequest] Detach() { return $this.Machine.DetachDisk($this.Id) }

    # --- The disk as a block device, with its own operations (Resize, NewSnapshot, GetSnapshots, ...).
    # --- A machine's disks are block devices with the same id.
    [VCFABlockDevice] GetBlockDevice() { return [VCFABlockDevice]::Get($this.Connection, $this.Id) }

    static [VCFAMachineDisk[]] List([VCFAMachine]$Machine) {
        $Connection = $Machine.Connection
        return @($Connection.GetItems("/iaas/api/machines/$($Machine.Id)/disks", $null) | ForEach-Object { [VCFAMachineDisk]::new($_, $Connection, $Machine) })
    }

    static [VCFAMachineDisk] Get([VCFAMachine]$Machine, [string]$DiskId) {
        return [VCFAMachineDisk]::new($Machine.Connection.Get("/iaas/api/machines/$($Machine.Id)/disks/$DiskId"), $Machine.Connection, $Machine)
    }
}

class VCFAMachineNetworkInterface : VCFAObject {

    [string]$MachineId
    [string]$MachineName
    [string]$Description
    [int]$DeviceIndex
    [string[]]$Addresses
    [string[]]$SecurityGroupIds
    [string]$ExternalId
    [hashtable]$Tags
    [hashtable]$CustomProperties
    hidden [VCFAMachine]$Machine

    VCFAMachineNetworkInterface([psobject]$Data, [VCFAConnection]$Connection, [VCFAMachine]$Machine) : base($Data, $Connection) {
        $this.Machine = $Machine
        $this.MachineId = $Machine.Id
        $this.MachineName = $Machine.Name
    }

    hidden [string] SelfPath() { return "/iaas/api/machines/$($this.MachineId)/network-interfaces/$($this.Id)" }

    hidden [void] Populate([psobject]$Data) {
        $this.Description = $Data.description
        $this.DeviceIndex = [int]$Data.deviceIndex
        $this.Addresses = @($Data.addresses)
        $this.SecurityGroupIds = @($Data.securityGroupIds)
        $this.ExternalId = $Data.externalId
        $this.Tags = [VCFAObject]::TagsToHashtable($Data.tags)
        $this.CustomProperties = [VCFAObject]::ToHashtable($Data.customProperties)
    }

    [VCFAMachine] GetMachine() { return $this.Machine }

    # --- Change the name, description, address or custom properties. $null leaves a field unchanged.
    [VCFAMachineNetworkInterface] Update([string]$NewName, [object]$Description, [string]$Address, [hashtable]$CustomProperties) {
        $Body = @{}
        if ($NewName) { $Body.name = $NewName }
        if ($null -ne $Description) { $Body.description = $Description }
        if ($Address) { $Body.address = $Address }
        if ($null -ne $CustomProperties) { $Body.customProperties = $CustomProperties }
        if ($Body.Count -eq 0) { return $this }
        $this.Load($this.Connection.Request('PATCH', $this.SelfPath(), $null, $Body))
        return $this
    }

    # --- Replace this interface's security groups (vSphere machines)
    [VCFAIaasRequest] SetSecurityGroups([string[]]$SecurityGroupIds) {
        return $this.Machine.ChangeSecurityGroups($this.DeviceIndex, $SecurityGroupIds)
    }

    static [VCFAMachineNetworkInterface] Get([VCFAMachine]$Machine, [string]$NetworkInterfaceId) {
        return [VCFAMachineNetworkInterface]::new($Machine.Connection.Get("/iaas/api/machines/$($Machine.Id)/network-interfaces/$NetworkInterfaceId"), $Machine.Connection, $Machine)
    }
}
