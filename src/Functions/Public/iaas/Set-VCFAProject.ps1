# VCFA-API: PATCH /iaas/api/projects/{id}
function Set-VCFAProject {
<#
    .SYNOPSIS
    Change VCF Automation projects

    .DESCRIPTION
    Only the fields you give are changed. A list such as -Members replaces the current list; use
    Add-VCFAProjectPrincipal / Remove-VCFAProjectPrincipal to change single users or groups, and
    Add-VCFAProjectZoneAssignment / Remove-VCFAProjectZoneAssignment for single cloud zones.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER NewName
    The new name of the project

    .PARAMETER Description
    A description of the project

    .PARAMETER Zones
    Cloud zone assignments (replace the current ones): VCFAProjectZoneAssignment objects, or
    objects/hashtables with zoneId, priority, maxNumberInstances, cpuLimit, memoryLimitMB and storageLimitGB

    .PARAMETER Administrators
    Email addresses of the project administrators (replaces the list)

    .PARAMETER Members
    Email addresses of the project members (replaces the list)

    .PARAMETER Viewers
    Email addresses of the project viewers (replaces the list)

    .PARAMETER Supervisors
    Email addresses of the project supervisors (replaces the list)

    .PARAMETER OperationTimeout
    Operation timeout in seconds

    .PARAMETER SharedResources
    'true' to share deployments between all users of the project, 'false' not to

    .PARAMETER PlacementPolicy
    DEFAULT or SPREAD

    .PARAMETER MachineNamingTemplate
    The naming template for machines

    .PARAMETER CustomProperties
    Custom properties added to every request in the project. The API adds these to the existing
    custom properties; it does not remove any.

    .PARAMETER Constraints
    Placement constraints, as the API expects them

    .PARAMETER JSON
    A JSON project specification. With -Id, -Name or -Project it changes that project; otherwise
    the JSON must contain the project's id.

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id, -Name or -JSON. Defaults to the default connection.

    .OUTPUTS
    VCFAProject

    .EXAMPLE
    Get-VCFAProject -Name 'Engineering' | Set-VCFAProject -Description 'Platform engineering' -OperationTimeout 3600

    .EXAMPLE
    Set-VCFAProject -Name 'Engineering' -NewName 'Platform'

    .EXAMPLE
    $Project.Update(@{ description = 'Platform engineering' })
#>
[CmdletBinding(DefaultParameterSetName="ByProject", SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFAProject])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByProject")]
        [Parameter(ValueFromPipeline=$true, ParameterSetName="JSON")]
        [VCFAProject[]]$Project,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [Parameter(ParameterSetName="JSON")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(Mandatory=$true, ParameterSetName="ByName")]
        [Parameter(ParameterSetName="JSON")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [ValidateNotNullOrEmpty()]
        [String]$NewName,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [AllowEmptyString()]
        [String]$Description,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object[]]$Zones,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [String[]]$Administrators,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [String[]]$Members,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [String[]]$Viewers,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [String[]]$Supervisors,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Int]$OperationTimeout,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [ValidateSet("true", "false")]
        [String]$SharedResources,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [ValidateSet("DEFAULT", "SPREAD", IgnoreCase = $false)]
        [String]$PlacementPolicy,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [String]$MachineNamingTemplate,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Hashtable]$CustomProperties,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Hashtable]$Constraints,

        [Parameter(Mandatory=$true, ParameterSetName="JSON")]
        [ValidateNotNullOrEmpty()]
        [String]$JSON,

        [Parameter()]
        [Switch]$Force,

        [Parameter()]
        [Object]$Server
    )

    Process {
        if ($PSCmdlet.ParameterSetName -eq 'JSON') {
            $Changes = @{}
            $Data = $JSON | ConvertFrom-Json
            foreach ($Property in $Data.PSObject.Properties) { if ($Property.Name -ne 'id') { $Changes[$Property.Name] = $Property.Value } }
            $LookupId = if ($Id) { $Id } elseif (-not ($Project -or $Name)) { $Data.id } else { $null }
            if (-not ($Project -or $Name -or $LookupId)) { throw 'The JSON has no id: give -Id, -Name or -Project' }
            $Targets = Resolve-VCFAProject -Project $Project -Id $LookupId -Name $Name -Server $Server
        }
        else {
            $Changes = ConvertTo-VCFAProjectSpecification -BoundParameters $PSBoundParameters
            if ($NewName) { $Changes.name = $NewName }
            $Targets = Resolve-VCFAProject -Project $Project -Id $Id -Name $Name -Server $Server
        }

        foreach ($Target in $Targets) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Update project'))) { continue }
            try { $Target.Update($Changes) }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target)) }
        }
    }
}
