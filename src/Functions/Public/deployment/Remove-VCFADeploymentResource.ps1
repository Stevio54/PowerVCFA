# VCFA-API: DELETE /deployment/api/deployments/{deploymentId}/resources/{resourceId}
function Remove-VCFADeploymentResource {
<#
    .SYNOPSIS
    Delete resources from deployments

    .DESCRIPTION
    Deletes a resource (machine, disk, network, custom resource, ...) from its deployment. The server
    runs this as a Delete day-2 action, so day-2 policies and approvals apply.

    .PARAMETER Resource
    Resources from Get-VCFADeploymentResource. Accepts pipeline input.

    .PARAMETER WaitForCompletion
    Wait for the request to finish and return the final request

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 1800.

    .PARAMETER Force
    Do not ask for confirmation

    .OUTPUTS
    VCFADeploymentRequest

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFADeploymentResource -ResourceType Cloud.vSphere.Disk | Remove-VCFADeploymentResource
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='High')][OutputType([VCFADeploymentRequest])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, Position=0)]
        [VCFADeploymentResource[]]$Resource,

        [Parameter()]
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 1800,

        [Parameter()]
        [Switch]$Force
    )

    Process {
        foreach ($Item in $Resource) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess("$Item ($($Item.Type))", 'Delete deployment resource'))) { continue }
            try {
                Complete-VCFARequest -Request $Item.Delete() -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item))
            }
        }
    }
}
