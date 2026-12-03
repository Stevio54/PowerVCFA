# VCFA-API: POST /deployment/api/requests/{requestId}
function Hide-VCFADeploymentRequest {
<#
    .SYNOPSIS
    Dismiss failed deployment requests

    .DESCRIPTION
    Dismisses requests, as the Dismiss button in the UI does: a failed request no longer marks its
    deployment as failed. The request and its history are kept.

    .PARAMETER Request
    Requests from Get-VCFADeploymentRequest. Accepts pipeline input.

    .PARAMETER Id
    The Id of the request

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id. Defaults to the default connection.

    .OUTPUTS
    VCFADeploymentRequest

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFADeploymentRequest | Where-Object State -eq Failed | Hide-VCFADeploymentRequest

    .EXAMPLE
    $Request.Dismiss()
#>
[CmdletBinding(DefaultParameterSetName="ByRequest", SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFADeploymentRequest])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByRequest", Position=0)]
        [VCFADeploymentRequest[]]$Request,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Object]$Server
    )

    Process {
        $Targets = if ($PSCmdlet.ParameterSetName -eq 'ById') {
            $Connection = Resolve-VCFAConnection -Server $Server
            foreach ($Item in $Id) {
                try { [VCFADeploymentRequest]::Get($Connection, $Item) }
                catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
            }
        }
        else { $Request }

        foreach ($Target in $Targets) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess("$Target ($($Target.Id))", 'Dismiss request'))) { continue }
            try { $Target.Dismiss() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
