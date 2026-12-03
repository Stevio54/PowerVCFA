# VCFA-API: DELETE /iaas/api/machines/{id}
# VCFA-API: GET /deployment/api/deployments/{deploymentId}/resources
# VCFA-API: DELETE /deployment/api/deployments/{deploymentId}/resources/{resourceId}
function Remove-VCFAMachine {
<#
    .SYNOPSIS
    Delete machines

    .DESCRIPTION
    A machine that belongs to a deployment is deleted by deleting its deployment resource, which the
    server runs as a Delete day-2 action: day-2 policies and approvals apply and a
    VCFADeploymentRequest is returned. A machine outside a deployment is deleted through the iaas API
    and a VCFAIaasRequest is returned. See -Route.

    .PARAMETER Machine
    Machines from Get-VCFAMachine. Accepts pipeline input.

    .PARAMETER Id
    The Id of the machine

    .PARAMETER Name
    The name of the machine

    .PARAMETER ForceDelete
    iaas route only: remove the machine from VCF Automation even if deleting it on the endpoint
    fails. The VM may be left behind.

    .PARAMETER Route
    Auto (default): delete the deployment resource when the machine belongs to a deployment,
    otherwise the iaas API. DeploymentAction: always the deployment resource. IaasApi: always the
    iaas API, which bypasses day-2 policies and approvals.

    .PARAMETER WaitForCompletion
    Wait for the request to finish and return the final request

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 1800.

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFADeploymentRequest or VCFAIaasRequest

    .EXAMPLE
    Get-VCFAMachine -Name 'test01' | Remove-VCFAMachine

    .EXAMPLE
    Remove-VCFAMachine -Name 'orphan01' -Route IaasApi -ForceDelete -Force
#>
[CmdletBinding(DefaultParameterSetName="ByMachine", SupportsShouldProcess, ConfirmImpact='High')][OutputType([VCFADeploymentRequest], [VCFAIaasRequest])]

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
        [Switch]$ForceDelete,

        [Parameter()]
        [VCFAMachineOperationRoute]$Route = 'Auto',

        [Parameter()]
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 1800,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAMachine -Machine $Machine -Id $Id -Name $Name -Server $Server)) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Delete machine'))) { continue }
            try {
                $Request = $Target.Remove($ForceDelete.IsPresent, $Route)
                Complete-VCFARequest -Request $Request -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
