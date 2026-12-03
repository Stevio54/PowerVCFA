# VCFA-API: PUT /iaas/api/projects/{id}/zones
function Set-VCFAProjectZoneAssignment {
<#
    .SYNOPSIS
    Replace all cloud zone assignments of projects

    .DESCRIPTION
    Zones not in -Assignment are removed from the project. To change one zone, use
    Add-VCFAProjectZoneAssignment or Remove-VCFAProjectZoneAssignment.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER Assignment
    The new assignments: VCFAProjectZoneAssignment objects, or hashtables with zoneId and optionally
    priority, maxNumberInstances, cpuLimit, memoryLimitMB and storageLimitGB (0 = no limit)

    .PARAMETER WaitForCompletion
    Wait for the request to finish and return the refreshed project instead of the request

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 300.

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAIaasRequest, or VCFAProject with -WaitForCompletion

    .EXAMPLE
    Set-VCFAProjectZoneAssignment -Name 'Engineering' -Assignment @{ zoneId = $ZoneA; priority = 0 }, @{ zoneId = $ZoneB; priority = 1; maxNumberInstances = 20 }

    .EXAMPLE
    # Copy the zones of one project to another
    Get-VCFAProject -Name 'Dev' | Set-VCFAProjectZoneAssignment -Assignment (Get-VCFAProject -Name 'Test' | Get-VCFAProjectZoneAssignment)
#>
[CmdletBinding(DefaultParameterSetName="ByProject", SupportsShouldProcess, ConfirmImpact='High')][OutputType([VCFAIaasRequest], [VCFAProject])]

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

        [Parameter(Mandatory=$true)]
        [AllowEmptyCollection()]
        [Object[]]$Assignment,

        [Parameter()]
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 300,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAProject -Project $Project -Id $Id -Name $Name -Server $Server)) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Replace cloud zone assignments'))) { continue }
            try {
                Complete-VCFARequest -Request $Target.SetZoneAssignments($Assignment) -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout -Target $Target
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
