# VCFA-API: POST /approval/api/approvals/action
function Approve-VCFAApproval {
<#
    .SYNOPSIS
    Approve approval requests

    .DESCRIPTION
    Approves approval requests, as an approver. The same as the Approve() method of VCFAApproval.
    Deny-VCFAApproval rejects them.

    .PARAMETER Approval
    Approval requests, from Get-VCFAApproval. Accepts pipeline input.

    .PARAMETER Id
    The Id of the approval request

    .PARAMETER Comment
    A comment recorded with the decision

    .PARAMETER FullApproval
    As an approval administrator, approve every level of the request at once

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id. Defaults to the default connection.

    .OUTPUTS
    PSCustomObject

    .EXAMPLE
    Get-VCFAApproval | Where-Object Name -like 'web*' | Approve-VCFAApproval -Comment 'OK'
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
        [Switch]$FullApproval,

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
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Approve'))) { continue }
            try { $Target.Approve($Comment, $FullApproval.IsPresent) }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
