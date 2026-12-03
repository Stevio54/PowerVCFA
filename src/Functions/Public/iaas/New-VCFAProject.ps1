# VCFA-API: POST /iaas/api/projects
function New-VCFAProject {
<#
    .SYNOPSIS
    Create a VCF Automation project

    .PARAMETER Name
    The name of the project

    .PARAMETER Description
    A description of the project

    .PARAMETER Zones
    Cloud zone assignments: VCFAProjectZoneAssignment objects, or objects/hashtables with zoneId,
    priority, maxNumberInstances, cpuLimit, memoryLimitMB and storageLimitGB (0 = no limit)

    .PARAMETER Administrators
    Email addresses of the project administrators

    .PARAMETER Members
    Email addresses of the project members

    .PARAMETER Viewers
    Email addresses of the project viewers

    .PARAMETER Supervisors
    Email addresses of the project supervisors (approvers)

    .PARAMETER OperationTimeout
    Operation timeout in seconds

    .PARAMETER SharedResources
    Share deployments between all users of the project

    .PARAMETER PlacementPolicy
    DEFAULT or SPREAD

    .PARAMETER MachineNamingTemplate
    The naming template for machines, e.g. ${project.name}-${###}

    .PARAMETER CustomProperties
    Custom properties added to every request in the project

    .PARAMETER Constraints
    Placement constraints, as the API expects them, e.g. @{ network = @(@{ mandatory = $true; expression = 'env:dev' }) }

    .PARAMETER JSON
    The full project specification as JSON

    .PARAMETER Server
    The connection to use. Defaults to the default connection.

    .OUTPUTS
    VCFAProject

    .EXAMPLE
    New-VCFAProject -Name 'Engineering' -Administrators 'admin@corp.local' -Members 'dev1@corp.local' -Zones @{ zoneId = $Zone.Id; priority = 1 }

    .EXAMPLE
    Get-Content project.json -Raw | New-VCFAProject
#>
[CmdletBinding(DefaultParameterSetName="Standard", SupportsShouldProcess, ConfirmImpact='Low')][OutputType([VCFAProject])]

    Param (
        [Parameter(Mandatory=$true, ParameterSetName="Standard", Position=0)]
        [ValidateNotNullOrEmpty()]
        [String]$Name,

        [Parameter(ParameterSetName="Standard")]
        [String]$Description,

        [Parameter(ParameterSetName="Standard")]
        [Object[]]$Zones,

        [Parameter(ParameterSetName="Standard")]
        [String[]]$Administrators,

        [Parameter(ParameterSetName="Standard")]
        [String[]]$Members,

        [Parameter(ParameterSetName="Standard")]
        [String[]]$Viewers,

        [Parameter(ParameterSetName="Standard")]
        [String[]]$Supervisors,

        [Parameter(ParameterSetName="Standard")]
        [Int]$OperationTimeout,

        [Parameter(ParameterSetName="Standard")]
        [Switch]$SharedResources,

        [Parameter(ParameterSetName="Standard")]
        [ValidateSet("DEFAULT", "SPREAD", IgnoreCase = $false)]
        [String]$PlacementPolicy,

        [Parameter(ParameterSetName="Standard")]
        [String]$MachineNamingTemplate,

        [Parameter(ParameterSetName="Standard")]
        [Hashtable]$CustomProperties,

        [Parameter(ParameterSetName="Standard")]
        [Hashtable]$Constraints,

        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="JSON")]
        [ValidateNotNullOrEmpty()]
        [String]$JSON,

        [Parameter()]
        [Object]$Server
    )

    Begin {
        $Connection = Resolve-VCFAConnection -Server $Server
    }

    Process {
        if ($PSCmdlet.ParameterSetName -eq 'JSON') {
            $Spec = @{}
            foreach ($Property in ($JSON | ConvertFrom-Json).PSObject.Properties) { $Spec[$Property.Name] = $Property.Value }
        }
        else {
            $Spec = ConvertTo-VCFAProjectSpecification -BoundParameters $PSBoundParameters
            $Spec.name = $Name
        }

        if (-not $PSCmdlet.ShouldProcess($Connection.Server, "Create project '$($Spec.name)'")) { return }

        try { [VCFAProject]::Create($Connection, $Spec) }
        catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Spec.name)) }
    }
}
