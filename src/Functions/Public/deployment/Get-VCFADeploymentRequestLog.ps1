# VCFA-API: GET /deployment/api/requests/{requestId}/events
# VCFA-API: GET /deployment/api/requests/{requestId}/events/{eventId}/logs
function Get-VCFADeploymentRequestLog {
<#
    .SYNOPSIS
    Get the log lines of deployment requests

    .DESCRIPTION
    Returns the log lines (for example ABX and vRO output) of a request's events, oldest first, as
    VCFARequestLogEntry objects with Timestamp, Message, EventName and ResourceName.

    .PARAMETER Request
    Requests from Get-VCFADeploymentRequest. Accepts pipeline input. Returns the logs of every event.

    .PARAMETER RequestEvent
    Events from Get-VCFADeploymentRequestEvent. Accepts pipeline input.

    .OUTPUTS
    VCFARequestLogEntry

    .EXAMPLE
    # Why did the last request fail?
    (Get-VCFADeployment -Name 'my-app').GetRequests() | Where-Object State -eq Failed | Select-Object -First 1 | Get-VCFADeploymentRequestLog

    .EXAMPLE
    $Request.GetLogs() | Select-Object Timestamp, Message
#>
[CmdletBinding(DefaultParameterSetName="ByRequest")][OutputType([VCFARequestLogEntry])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByRequest", Position=0)]
        [VCFADeploymentRequest[]]$Request,

        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByEvent")]
        [Alias('Event')]
        [VCFARequestEvent[]]$RequestEvent
    )

    Process {
        $Items = if ($PSCmdlet.ParameterSetName -eq 'ByEvent') { $RequestEvent } else { $Request }
        foreach ($Item in $Items) {
            try { $Item.GetLogs() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
        }
    }
}
