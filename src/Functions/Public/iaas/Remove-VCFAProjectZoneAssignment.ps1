# VCFA-API: GET /iaas/api/projects/{id}/zones
# VCFA-API: PUT /iaas/api/projects/{id}/zones
function Remove-VCFAProjectZoneAssignment {
<#
    .SYNOPSIS
    Remove a cloud zone from projects

    .DESCRIPTION
    Other zone assignments are kept. Existing machines in the zone are not affected.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER ZoneId
    The Ids of the cloud zones to remove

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
    Get-VCFAProject -Name 'Engineering' | Remove-VCFAProjectZoneAssignment -ZoneId $Zone.Id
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
        [ValidateNotNullOrEmpty()]
        [String[]]$ZoneId,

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
            foreach ($Item in $ZoneId) {
                if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), "Remove cloud zone $Item"))) { continue }
                try {
                    Complete-VCFARequest -Request $Target.RemoveZoneAssignment($Item) -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout -Target $Target
                }
                catch {
                    $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
                }
            }
        }
    }
}
