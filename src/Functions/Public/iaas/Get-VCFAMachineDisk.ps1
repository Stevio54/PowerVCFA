# VCFA-API: GET /iaas/api/machines/{id}/disks
# VCFA-API: GET /iaas/api/machines/{id}/disks/{diskId}
function Get-VCFAMachineDisk {
<#
    .SYNOPSIS
    Get the disks attached to machines

    .DESCRIPTION
    Get machine disks as VCFAMachineDisk objects.
    Methods: Detach(), GetMachine(), Refresh()

    .PARAMETER Machine
    Machines from Get-VCFAMachine. Accepts pipeline input.

    .PARAMETER Id
    The Id of the machine

    .PARAMETER Name
    The name of the machine

    .PARAMETER DiskId
    Only the disks with these ids

    .PARAMETER DiskName
    Only disks with these names. Wildcards (*, ?) are allowed.

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAMachineDisk

    .EXAMPLE
    Get-VCFAMachineDisk -Id 'b1dd48e71d74267559bb930934470'

    .EXAMPLE
    Get-VCFAMachineDisk -Name 'iaas01'

    .EXAMPLE
    Get-VCFAMachineDisk -Name 'iaas01' -DiskId b1dd48e71d74267559bb930919aa8,b1dd48e71d74267559bb930915840

    .EXAMPLE
    Get-VCFAMachine -Name 'web*' | Get-VCFAMachineDisk | Where-Object CapacityGB -gt 100
#>
[CmdletBinding(DefaultParameterSetName="ByMachine")][OutputType([VCFAMachineDisk])]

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
        [String[]]$DiskId,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]]$DiskName,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAMachine -Machine $Machine -Id $Id -Name $Name -Server $Server)) {
            try {
                $Disks = if ($DiskId) { foreach ($Item in $DiskId) { $Target.GetDisk($Item) } } else { $Target.GetDisks() }
                $Disks | Where-Object { Test-VCFANameMatch -Value $_.Name -Pattern $DiskName }
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
