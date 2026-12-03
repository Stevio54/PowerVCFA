# VCFA-API: POST /approval/api/approvals/action
function Deny-VCFAApproval {
<#
    .SYNOPSIS
    Reject approval requests

    .DESCRIPTION
    Rejects approval requests, as an approver. The same as the Reject() method of VCFAApproval.
    Approve-VCFAApproval approves them.

    .PARAMETER Approval
    Approval requests, from Get-VCFAApproval. Accepts pipeline input.

    .PARAMETER Id
    The Id of the approval request

    .PARAMETER Comment
    A comment recorded with the decision

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id. Defaults to the default connection.

    .OUTPUTS
    PSCustomObject

    .EXAMPLE
    Get-VCFAApproval | Where-Object Name -like 'web*' | Deny-VCFAApproval -Comment 'Not this quarter'
#>
[CmdletBinding(DefaultParameterSetName="ByObject", SupportsShouldProcess, ConfirmImpact='Medium')]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByObject", Position=0)]
        [VCFAApproval[]]$Approval,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter()]
        [String]$Comment,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Object]$Server
    )

    Process {
        $Targets = if ($PSCmdlet.ParameterSetName -eq 'ById') {
            $Connection = Resolve-VCFAConnection -Server $Server
            foreach ($Item in $Id) { [VCFAApproval]::new([pscustomobject]@{ id = $Item }, $Connection) }
        }
        else { $Approval }
        foreach ($Target in $Targets) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Reject'))) { continue }
            try { $Target.Reject($Comment) }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
