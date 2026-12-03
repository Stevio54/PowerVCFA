# VCFA-API: POST /iaas/api/machines/{id}/disks
function New-VCFAMachineAttachedDisk {
<#
    .SYNOPSIS
    Attach existing block devices (disks) to machines

    .DESCRIPTION
    Attaches block devices, for example from New-VCFAVirtualDisk, to machines through the iaas API.
    Day-2 policies do not govern this call. To add a disk through a deployment's day-2 action, use
    Invoke-VCFADeploymentAction on the machine's resource.

    .PARAMETER Machine
    Machines from Get-VCFAMachine. Accepts pipeline input.

    .PARAMETER Id
    The Id of the machine

    .PARAMETER Name
    The name of the machine

    .PARAMETER BlockDeviceId
    The ids of the block devices to attach

    .PARAMETER DeviceName
    Names for the attached disks, in the same order as -BlockDeviceId

    .PARAMETER DeviceDescription
    Descriptions for the attached disks, in the same order as -BlockDeviceId

    .PARAMETER WaitForCompletion
    Wait for each request to finish and return the refreshed machine instead of the request

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 120.

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAIaasRequest, or VCFAMachine with -WaitForCompletion

    .EXAMPLE
    New-VCFAMachineAttachedDisk -Id 'b1dd48e71d74267559bb930934470' -BlockDeviceId '123456'

    .EXAMPLE
    New-VCFAMachineAttachedDisk -Name 'iaas01' -BlockDeviceId '123456' -WaitForCompletion -CompletionTimeout 300

    .EXAMPLE
    New-VCFAMachineAttachedDisk -Name 'iaas01' -BlockDeviceId '123456' -DeviceName 'Disk 17' -DeviceDescription 'This is a disk attached from script'

    .EXAMPLE
    $Machine.AttachDisk('123456').Wait()
#>
[CmdletBinding(DefaultParameterSetName="ByMachine", SupportsShouldProcess, ConfirmImpact='High')][OutputType([VCFAIaasRequest], [VCFAMachine])]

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

        [Parameter(Mandatory=$true)]
        [ValidateNotNullOrEmpty()]
        [String[]]$BlockDeviceId,

        [Parameter()]
        [String[]]$DeviceName,

        [Parameter()]
        [String[]]$DeviceDescription,

        [Parameter()]
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 120,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAMachine -Machine $Machine -Id $Id -Name $Name -Server $Server)) {
            for ($Index = 0; $Index -lt $BlockDeviceId.Count; $Index++) {
                $Device = $BlockDeviceId[$Index]
                if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), "Attach block device $Device"))) { continue }
                try {
                    $DiskName = if ($Index -lt $DeviceName.Count) { $DeviceName[$Index] } else { $null }
                    $DiskDescription = if ($Index -lt $DeviceDescription.Count) { $DeviceDescription[$Index] } else { $null }
                    $Request = $Target.AttachDisk($Device, $DiskName, $DiskDescription)
                    Complete-VCFARequest -Request $Request -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout -Target $Target
                }
                catch {
                    $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
                }
            }
        }
    }
}
