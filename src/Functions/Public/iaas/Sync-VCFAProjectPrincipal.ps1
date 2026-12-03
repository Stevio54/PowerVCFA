# VCFA-API: POST /project-service/api/projects/{id}/sync-principals
function Sync-VCFAProjectPrincipal {
<#
    .SYNOPSIS
    Re-read group membership for projects' users and groups

    .DESCRIPTION
    Asks the server to sync the principals of the project with the identity provider, for example
    after group membership changed.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .EXAMPLE
    Get-VCFAProject -Name 'Engineering' | Sync-VCFAProjectPrincipal
#>
[CmdletBinding(DefaultParameterSetName="ByProject", SupportsShouldProcess, ConfirmImpact='Low')]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByProject")]
        [VCFAProject[]]$Project,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [Alias('ProjectId')]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(Mandatory=$true, ParameterSetName="ByName")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAProject -Project $Project -Id $Id -Name $Name -Server $Server)) {
            if (-not $PSCmdlet.ShouldProcess($Target.ToString(), 'Sync principals')) { continue }
            try { $Target.SyncPrincipals() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
