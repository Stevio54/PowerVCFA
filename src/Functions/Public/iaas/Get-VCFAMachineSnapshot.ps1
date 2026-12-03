# VCFA-API: GET /iaas/api/machines/{id}/snapshots
# VCFA-API: GET /iaas/api/machines/{id}/snapshots/{snapshotId}
function Get-VCFAMachineSnapshot {
<#
    .SYNOPSIS
    Get the snapshots of machines

    .DESCRIPTION
    Get machine snapshots as VCFAMachineSnapshot objects.
    Methods: Revert(), Remove(), GetMachine(), Refresh()

    .PARAMETER Machine
    Machines from Get-VCFAMachine. Accepts pipeline input.

    .PARAMETER Id
    The Id of the machine

    .PARAMETER Name
    The name of the machine

    .PARAMETER SnapshotName
    Only snapshots with these names. Wildcards (*, ?) are allowed.

    .PARAMETER SnapshotId
    Only the snapshots with these ids

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAMachineSnapshot

    .EXAMPLE
    Get-VCFAMachine -Name 'web01' | Get-VCFAMachineSnapshot

    .EXAMPLE
    Get-VCFAMachineSnapshot -Name 'web01' -SnapshotName 'before-*'

    .EXAMPLE
    $Machine.GetSnapshots()
#>
[CmdletBinding(DefaultParameterSetName="ByMachine")][OutputType([VCFAMachineSnapshot])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByMachine")]
        [VCFAMachine[]]$Machine,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [Alias('MachineId')]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(Mandatory=$true, ParameterSetName="ByName")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]]$SnapshotName,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]]$SnapshotId,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAMachine -Machine $Machine -Id $Id -Name $Name -Server $Server)) {
            try {
                $Snapshots = if ($SnapshotId) { foreach ($Item in $SnapshotId) { $Target.GetSnapshot($Item) } } else { $Target.GetSnapshots() }
                $Snapshots | Where-Object { Test-VCFANameMatch -Value $_.Name -Pattern $SnapshotName }
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
