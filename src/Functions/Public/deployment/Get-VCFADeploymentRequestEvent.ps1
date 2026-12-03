# VCFA-API: GET /deployment/api/requests/{requestId}/events
function Get-VCFADeploymentRequestEvent {
<#
    .SYNOPSIS
    Get the events (steps) of deployment requests

    .DESCRIPTION
    Returns the events of a request as VCFARequestEvent objects: what happened to each resource, and
    when. Events with HasLogs have log lines; see Get-VCFADeploymentRequestLog.
    Methods: GetLogs()

    .PARAMETER Request
    Requests from Get-VCFADeploymentRequest or a day-2 action. Accepts pipeline input.

    .OUTPUTS
    VCFARequestEvent

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFADeploymentRequest | Select-Object -First 1 | Get-VCFADeploymentRequestEvent
#>
[CmdletBinding()][OutputType([VCFARequestEvent])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, Position=0)]
        [VCFADeploymentRequest[]]$Request
    )

    Process {
        foreach ($Item in $Request) {
            try { $Item.GetEvents() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
        }
    }
}
