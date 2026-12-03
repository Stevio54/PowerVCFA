# VCFA-API: GET /iaas/api/projects/{id}/zones
function Get-VCFAProjectZoneAssignment {
<#
    .SYNOPSIS
    Get the cloud zones assigned to projects, with their limits and current use

    .DESCRIPTION
    Returns VCFAProjectZoneAssignment objects. Limits of 0 mean no limit.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAProjectZoneAssignment

    .EXAMPLE
    Get-VCFAProject -Name 'Engineering' | Get-VCFAProjectZoneAssignment

    .EXAMPLE
    # Zones close to their instance limit
    Get-VCFAProject | Get-VCFAProjectZoneAssignment | Where-Object { $_.MaxNumberInstances -and $_.AllocatedInstancesCount -ge 0.9 * $_.MaxNumberInstances }
#>
[CmdletBinding(DefaultParameterSetName="ByProject")][OutputType([VCFAProjectZoneAssignment])]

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
            try { $Target.GetZoneAssignments() }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
