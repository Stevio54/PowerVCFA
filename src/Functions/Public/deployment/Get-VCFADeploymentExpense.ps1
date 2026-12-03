# VCFA-API: GET /deployment/api/deployments/{deploymentId}/expense-history
function Get-VCFADeploymentExpense {
<#
    .SYNOPSIS
    Get the expense history of deployments

    .DESCRIPTION
    Returns one row per interval: Deployment, Timestamp, Value, Currency, Interval. Needs pricing to
    be configured on the server.

    .PARAMETER Deployment
    Deployments from Get-VCFADeployment. Accepts pipeline input.

    .PARAMETER From
    Start of the period

    .PARAMETER To
    End of the period

    .PARAMETER Interval
    The size of each row's period, as the server names it, e.g. DAILY, WEEKLY or MONTHLY

    .OUTPUTS
    VCFADeploymentExpense

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFADeploymentExpense -From (Get-Date).AddMonths(-3) -Interval MONTHLY
#>
[CmdletBinding()][OutputType('VCFADeploymentExpense')]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, Position=0)]
        [VCFADeployment[]]$Deployment,

        [Parameter()]
        [DateTime]$From,

        [Parameter()]
        [DateTime]$To,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String]$Interval
    )

    Process {
        $FromValue = if ($PSBoundParameters.ContainsKey('From')) { [Nullable[datetime]]$From } else { $null }
        $ToValue = if ($PSBoundParameters.ContainsKey('To')) { [Nullable[datetime]]$To } else { $null }

        foreach ($Item in $Deployment) {
            try { $Item.GetExpenseHistory($FromValue, $ToValue, $Interval) }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
        }
    }
}
