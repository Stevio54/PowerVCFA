# VCFA-API: DELETE /iaas/api/projects/{id}
function Remove-VCFAProject {
<#
    .SYNOPSIS
    Delete VCF Automation projects

    .DESCRIPTION
    A project that still has deployments cannot be deleted (the server answers 409); see the
    project's GetDeploymentCount() method.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .EXAMPLE
    Remove-VCFAProject -Name Project1

    .EXAMPLE
    Remove-VCFAProject -Id '4b3bd194-9b5f-40fd-9ed0-58d997237999'

    .EXAMPLE
    Get-VCFAProject -Name Project1 | Remove-VCFAProject
#>
[CmdletBinding(DefaultParameterSetName="ByProject", SupportsShouldProcess, ConfirmImpact='High')]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByProject")]
        [VCFAProject[]]$Project,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(Mandatory=$true, ParameterSetName="ByName")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAProject -Project $Project -Id $Id -Name $Name -Server $Server)) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Delete project'))) { continue }
            try { $Target.Delete() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
