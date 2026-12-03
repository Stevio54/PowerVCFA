# VCFA-API: PATCH /iaas/api/machines/{id}
function Set-VCFAMachine {
<#
    .SYNOPSIS
    Change the description, tags or custom properties of machines

    .DESCRIPTION
    Uses the iaas API. Day-2 policies do not govern this call.

    .PARAMETER Machine
    Machines from Get-VCFAMachine. Accepts pipeline input.

    .PARAMETER Id
    The Id of the machine

    .PARAMETER Name
    The name of the machine

    .PARAMETER Description
    The new description

    .PARAMETER Tag
    The machine's tags, as @{ key = 'value' }. Replaces all current tags.

    .PARAMETER AddTag
    Tags to add to (or change on) the machine's current tags

    .PARAMETER RemoveTag
    Keys of tags to remove from the machine's current tags

    .PARAMETER CustomProperties
    Custom properties to set

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAMachine

    .EXAMPLE
    Get-VCFAMachine -Name 'web01' | Set-VCFAMachine -Description 'Front end, team A'

    .EXAMPLE
    Get-VCFAMachine -Name 'web*' | Set-VCFAMachine -AddTag @{ owner = 'team-a' } -RemoveTag 'temp'

    .EXAMPLE
    $Machine.Update('Front end', @{ env = 'prod' }, $null)
#>
[CmdletBinding(DefaultParameterSetName="ByMachine", SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFAMachine])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByMachine")]
        [VCFAMachine[]]$Machine,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [Alias('MachineId')]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(Mandatory=$true, ParameterSetName="ByName")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter()]
        [AllowEmptyString()]
        [String]$Description,

        [Parameter()]
        [Hashtable]$Tag,

        [Parameter()]
        [Hashtable]$AddTag,

        [Parameter()]
        [String[]]$RemoveTag,

        [Parameter()]
        [Hashtable]$CustomProperties,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Begin {
        if ($Tag -and ($AddTag -or $RemoveTag)) {
            throw 'Use -Tag to replace all tags, or -AddTag / -RemoveTag to change some of them, not both'
        }
    }

    Process {
        $DescriptionValue = if ($PSBoundParameters.ContainsKey('Description')) { $Description } else { $null }

        foreach ($Target in (Resolve-VCFAMachine -Machine $Machine -Id $Id -Name $Name -Server $Server)) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Update machine'))) { continue }
            try {
                $Tags = $Tag
                if ($AddTag -or $RemoveTag) {
                    $Tags = @{}
                    foreach ($Key in $Target.Tags.Keys) { $Tags[$Key] = $Target.Tags[$Key] }
                    if ($AddTag) { foreach ($Key in $AddTag.Keys) { $Tags[$Key] = $AddTag[$Key] } }
                    foreach ($Key in $RemoveTag) { $Tags.Remove($Key) }
                }
                $Target.Update($DescriptionValue, $Tags, $CustomProperties)
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
