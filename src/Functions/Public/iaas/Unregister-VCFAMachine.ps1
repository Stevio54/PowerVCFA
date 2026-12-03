# VCFA-API: POST /iaas/api/machines/{id}/operations/unregister
function Unregister-VCFAMachine {
<#
    .SYNOPSIS
    Stop managing vSphere machines in VCF Automation

    .DESCRIPTION
    Removes vSphere machines from VCF Automation management through the iaas API. The VMs are not
    deleted in vCenter. Day-2 policies do not govern this call.

    .PARAMETER Machine
    Machines from Get-VCFAMachine. Accepts pipeline input.

    .PARAMETER Id
    The Id of the machine

    .PARAMETER Name
    The name of the machine

    .PARAMETER WaitForCompletion
    Wait for the request to finish and return the final request

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 600.

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAIaasRequest

    .EXAMPLE
    Get-VCFAMachine -Name 'legacy01' | Unregister-VCFAMachine
#>
[CmdletBinding(DefaultParameterSetName="ByMachine", SupportsShouldProcess, ConfirmImpact='High')][OutputType([VCFAIaasRequest])]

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
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 600,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAMachine -Machine $Machine -Id $Id -Name $Name -Server $Server)) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Unregister machine'))) { continue }
            try {
                Complete-VCFARequest -Request $Target.Unregister() -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
