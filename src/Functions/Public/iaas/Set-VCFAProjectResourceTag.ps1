# VCFA-API: GET /iaas/api/projects/{id}/resource-metadata
# VCFA-API: PATCH /iaas/api/projects/{id}/resource-metadata
function Set-VCFAProjectResourceTag {
<#
    .SYNOPSIS
    Set the tags projects add to every resource provisioned in them

    .DESCRIPTION
    Applies to resources provisioned after the change.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER Tag
    The tags, as @{ key = 'value' }. Replaces all of the project's resource tags.

    .PARAMETER AddTag
    Tags to add to (or change on) the current resource tags

    .PARAMETER RemoveTag
    Keys of tags to remove from the current resource tags

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAProject

    .EXAMPLE
    Get-VCFAProject -Name 'Engineering' | Set-VCFAProjectResourceTag -AddTag @{ costcenter = '1234' }

    .EXAMPLE
    Set-VCFAProjectResourceTag -Name 'Engineering' -Tag @{ team = 'eng'; costcenter = '1234' }
#>
[CmdletBinding(DefaultParameterSetName="ByProject", SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFAProject])]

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

        [Parameter()]
        [Hashtable]$Tag,

        [Parameter()]
        [Hashtable]$AddTag,

        [Parameter()]
        [String[]]$RemoveTag,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAProject -Project $Project -Id $Id -Name $Name -Server $Server)) {
            if (-not ($Tag -or $AddTag -or $RemoveTag) -and -not $PSBoundParameters.ContainsKey('Tag')) { throw 'Give -Tag, -AddTag or -RemoveTag' }
            if ($PSBoundParameters.ContainsKey('Tag') -and ($AddTag -or $RemoveTag)) { throw 'Use -Tag to replace all tags, or -AddTag / -RemoveTag, not both' }
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Update resource tags'))) { continue }
            try {
                $Tags = $Tag
                if (-not $PSBoundParameters.ContainsKey('Tag')) {
                    $Tags = $Target.GetResourceTags()
                    if ($AddTag) { foreach ($Key in $AddTag.Keys) { $Tags[$Key] = $AddTag[$Key] } }
                    foreach ($Key in $RemoveTag) { $Tags.Remove($Key) }
                }
                $Target.SetResourceTags($Tags)
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
