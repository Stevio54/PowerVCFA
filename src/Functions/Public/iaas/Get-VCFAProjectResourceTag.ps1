# VCFA-API: GET /iaas/api/projects/{id}/resource-metadata
function Get-VCFAProjectResourceTag {
<#
    .SYNOPSIS
    Get the tags projects add to every resource provisioned in them

    .DESCRIPTION
    Returns one row per tag: Project, Key, Value.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAProjectResourceTag

    .EXAMPLE
    Get-VCFAProject -Name 'Engineering' | Get-VCFAProjectResourceTag

    .EXAMPLE
    $Project.GetResourceTags()
#>
[CmdletBinding(DefaultParameterSetName="ByProject")][OutputType('VCFAProjectResourceTag')]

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
            try {
                $Tags = $Target.GetResourceTags()
                foreach ($Key in ($Tags.Keys | Sort-Object)) {
                    [pscustomobject]@{ PSTypeName = 'VCFAProjectResourceTag'; Project = $Target.Name; ProjectId = $Target.Id; Key = $Key; Value = $Tags[$Key] }
                }
            }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
