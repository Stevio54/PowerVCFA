# VCFA-API: DELETE /iaas/api/machines/{id}/disks/{diskId}
function Remove-VCFAMachineAttachedDisk {
<#
    .SYNOPSIS
    Detach disks from machines

    .DESCRIPTION
    Detaches disks through the iaas API. A persistent disk is kept as a block device; a
    non-persistent disk is deleted. Day-2 policies do not govern this call. To remove a disk through
    a deployment's day-2 action, use Invoke-VCFADeploymentAction on the machine's resource.

    .PARAMETER Disk
    Disks from Get-VCFAMachineDisk. Accepts pipeline input.

    .PARAMETER Machine
    The machine the disks are attached to (with -DiskId)

    .PARAMETER DiskId
    The ids of the disks to detach from -Machine

    .PARAMETER WaitForCompletion
    Wait for each request to finish and return the refreshed machine instead of the request

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 300.

    .PARAMETER Force
    Do not ask for confirmation

    .OUTPUTS
    VCFAIaasRequest, or VCFAMachine with -WaitForCompletion

    .EXAMPLE
    Get-VCFAMachine -Name 'web01' | Get-VCFAMachineDisk -DiskName 'data*' | Remove-VCFAMachineAttachedDisk

    .EXAMPLE
    Remove-VCFAMachineAttachedDisk -Machine $Machine -DiskId 'b1dd48e71d74267559bb930919aa8' -Force

    .EXAMPLE
    $Disk.Detach()
#>
[CmdletBinding(DefaultParameterSetName="ByDisk", SupportsShouldProcess, ConfirmImpact='High')][OutputType([VCFAIaasRequest], [VCFAMachine])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByDisk", Position=0)]
        [VCFAMachineDisk[]]$Disk,

        [Parameter(Mandatory=$true, ParameterSetName="ByMachine")]
        [VCFAMachine]$Machine,

        [Parameter(Mandatory=$true, ParameterSetName="ByMachine")]
        [ValidateNotNullOrEmpty()]
        [String[]]$DiskId,

        [Parameter()]
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 300,

        [Parameter()]
        [Switch]$Force
    )

    Process {
        $Items = if ($PSCmdlet.ParameterSetName -eq 'ByMachine') {
            foreach ($Item in $DiskId) { [pscustomobject]@{ Machine = $Machine; DiskId = $Item; Label = $Item } }
        }
        else {
            foreach ($Item in $Disk) { [pscustomobject]@{ Machine = $Item.GetMachine(); DiskId = $Item.Id; Label = $Item.ToString() } }
        }

        foreach ($Item in $Items) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Item.Machine.ToString(), "Detach disk $($Item.Label)"))) { continue }
            try {
                $Request = $Item.Machine.DetachDisk($Item.DiskId)
                Complete-VCFARequest -Request $Request -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout -Target $Item.Machine
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item.DiskId))
            }
        }
    }
}
