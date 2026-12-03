# VCFA-API: GET /deployment/api/deployments/{deploymentId}/userEvents
function Get-VCFADeploymentHistory {
<#
    .SYNOPSIS
    Get the history of deployments: every request made on them and its outcome

    .DESCRIPTION
    Returns the deployment's user events (the History tab) as VCFADeploymentUserEvent objects, with
    the request's inputs, outputs and status.
    Methods: GetRequest()

    .PARAMETER Deployment
    Deployments from Get-VCFADeployment. Accepts pipeline input.

    .OUTPUTS
    VCFADeploymentUserEvent

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFADeploymentHistory

    .EXAMPLE
    $Deployment.GetUserEvents() | Where-Object Status -eq 'FAILED'
#>
[CmdletBinding()][OutputType([VCFADeploymentUserEvent])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, Position=0)]
        [VCFADeployment[]]$Deployment
    )

    Process {
        foreach ($Item in $Deployment) {
            try { $Item.GetUserEvents() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
        }
    }
}
