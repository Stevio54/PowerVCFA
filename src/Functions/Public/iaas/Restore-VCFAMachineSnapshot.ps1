# VCFA-API: POST /iaas/api/machines/{id}/operations/revert/{snapshotId}
# VCFA-API: GET /deployment/api/deployments/{deploymentId}/resources/{resourceId}/actions
# VCFA-API: POST /deployment/api/deployments/{deploymentId}/resources/{resourceId}/requests
function Restore-VCFAMachineSnapshot {
<#
    .SYNOPSIS
    Revert machines to a snapshot

    .DESCRIPTION
    A machine that belongs to a deployment is reverted through its day-2 snapshot revert action, so
    day-2 policies and approvals apply and a VCFADeploymentRequest is returned. A machine outside a
    deployment uses the iaas API and returns a VCFAIaasRequest. See -Route.

    .PARAMETER Snapshot
    Snapshots from Get-VCFAMachineSnapshot. Accepts pipeline input.

    .PARAMETER Route
    Auto (default): day-2 action when the machine belongs to a deployment, otherwise the iaas API.
    DeploymentAction: always a day-2 action. IaasApi: always the iaas API, which bypasses day-2
    policies and approvals. Auto never falls back to the iaas API for a deployed machine.

    .PARAMETER WaitForCompletion
    Wait for the request to finish and return the refreshed machine instead of the request

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 600.

    .PARAMETER Force
    Do not ask for confirmation

    .OUTPUTS
    VCFADeploymentRequest or VCFAIaasRequest, or VCFAMachine with -WaitForCompletion

    .EXAMPLE
    Get-VCFAMachine -Name 'web01' | Get-VCFAMachineSnapshot -SnapshotName 'before-patching' | Restore-VCFAMachineSnapshot

    .EXAMPLE
    $Snapshot.Revert().Wait()
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='High')][OutputType([VCFADeploymentRequest], [VCFAIaasRequest], [VCFAMachine])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, Position=0)]
        [VCFAMachineSnapshot[]]$Snapshot,

        [Parameter()]
        [VCFAMachineOperationRoute]$Route = 'Auto',

        [Parameter()]
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 600,

        [Parameter()]
        [Switch]$Force
    )

    Process {
        foreach ($Item in $Snapshot) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Item.MachineName, "Revert to snapshot '$Item'"))) { continue }
            try {
                $Request = $Item.Revert($Route)
                Complete-VCFARequest -Request $Request -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout -Target $Item.GetMachine()
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item))
            }
        }
    }
}
