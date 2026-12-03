# VCFA-API: GET /iaas/api/projects/{id}/zones
# VCFA-API: PUT /iaas/api/projects/{id}/zones
function Add-VCFAProjectZoneAssignment {
<#
    .SYNOPSIS
    Assign a cloud zone to projects, or change its limits

    .DESCRIPTION
    Other zone assignments are kept. If the zone is already assigned, its priority and limits are
    replaced with the values given.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER ZoneId
    The Id of the cloud zone (see Get-VCFACloudZone)

    .PARAMETER Priority
    Placement priority; 0 is the highest

    .PARAMETER MaxNumberInstances
    The most machines the project may run in the zone (0 = no limit)

    .PARAMETER CpuLimit
    The most vCPUs (0 = no limit)

    .PARAMETER MemoryLimitMB
    The most memory in MB (0 = no limit)

    .PARAMETER StorageLimitGB
    The most storage in GB (0 = no limit)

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
    Get-VCFAProject -Name 'Engineering' | Add-VCFAProjectZoneAssignment -ZoneId $Zone.Id -MaxNumberInstances 50

    .EXAMPLE
    $Project.AddZoneAssignment(@{ zoneId = $Zone.Id; priority = 1 })
#>
[CmdletBinding(DefaultParameterSetName="ByProject", SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFAIaasRequest], [VCFAProject])]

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
        [String]$ZoneId,

        [Parameter()]
        [ValidateRange(0, [Int]::MaxValue)]
        [Int]$Priority = 0,

        [Parameter()]
        [ValidateRange(0, [Int]::MaxValue)]
        [Int]$MaxNumberInstances = 0,

        [Parameter()]
        [ValidateRange(0, [Int]::MaxValue)]
        [Int]$CpuLimit = 0,

        [Parameter()]
        [ValidateRange(0, [Long]::MaxValue)]
        [Long]$MemoryLimitMB = 0,

        [Parameter()]
        [ValidateRange(0, [Long]::MaxValue)]
        [Long]$StorageLimitGB = 0,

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
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), "Assign cloud zone $ZoneId"))) { continue }
            try {
                $Specification = @{
                    zoneId = $ZoneId; priority = $Priority; maxNumberInstances = $MaxNumberInstances
                    cpuLimit = $CpuLimit; memoryLimitMB = $MemoryLimitMB; storageLimitGB = $StorageLimitGB
                }
                Complete-VCFARequest -Request $Target.AddZoneAssignment($Specification) -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout -Target $Target
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
