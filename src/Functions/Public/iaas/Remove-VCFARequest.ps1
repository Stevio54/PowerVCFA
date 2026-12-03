# VCFA-API: DELETE /iaas/api/request-tracker/{id}
function Remove-VCFARequest {
<#
    .SYNOPSIS
    Delete iaas request tracker records

    .DESCRIPTION
    Deletes request tracker records from /iaas/api/request-tracker. This does not stop or undo the
    operation the request tracked. To cancel a deployment request, use Stop-VCFADeploymentRequest.

    .PARAMETER Request
    Requests from Get-VCFARequest or an iaas operation. Accepts pipeline input.

    .PARAMETER Id
    The Id of the request

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id. Defaults to the default connection.

    .EXAMPLE
    Get-VCFARequest | Where-Object State -eq Succeeded | Remove-VCFARequest -Force
#>
[CmdletBinding(DefaultParameterSetName="ByRequest", SupportsShouldProcess, ConfirmImpact='Medium')]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByRequest", Position=0)]
        [VCFAIaasRequest[]]$Request,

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
            foreach ($Item in $Id) { [VCFAIaasRequest]::new([pscustomobject]@{ id = $Item; name = $Item }, $Connection) }
        }
        else { $Request }

        foreach ($Target in $Targets) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.Id, 'Delete request tracker record'))) { continue }
            try { $Target.Remove() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
