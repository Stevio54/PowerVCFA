# VCFA-API: POST /deployment/api/requests/{requestId}
function Stop-VCFADeploymentRequest {
<#
    .SYNOPSIS
    Cancel deployment requests that are still running

    .PARAMETER Request
    Requests from Get-VCFADeploymentRequest or a day-2 action. Accepts pipeline input.

    .PARAMETER Id
    The Id of the request

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id. Defaults to the default connection.

    .OUTPUTS
    VCFADeploymentRequest

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFADeploymentRequest -InProgress | Stop-VCFADeploymentRequest

    .EXAMPLE
    $Request.Cancel()
#>
[CmdletBinding(DefaultParameterSetName="ByRequest", SupportsShouldProcess, ConfirmImpact='High')][OutputType([VCFADeploymentRequest])]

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
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess("$Target ($($Target.Id))", 'Cancel request'))) { continue }
            try { $Target.Cancel() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
