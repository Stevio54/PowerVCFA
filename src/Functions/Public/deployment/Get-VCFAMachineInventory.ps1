# VCFA-API: GET /deployment/api/resources
function Get-VCFAMachineInventory {
<#
    .SYNOPSIS
    List machines with their owner, origin and operating system, quickly, for reports

    .DESCRIPTION
    Lists the machine resources of all deployments in one paged request, with each machine's
    deployment expanded. Each result has the machine's name, power state, address, OsType,
    OperatingSystem, OwnedBy, Origin (DEPLOYED, ONBOARDED, MIGRATED or DISCOVERED) and deployment,
    without reading the iaas machines or each deployment, so it is much faster than
    Get-VCFAMachine -IncludeDeploymentDetails for large environments.

    Results are VCFAMachineInventoryItem objects: deployment resources, so day-2 actions work on them
    (GetActions(), InvokeAction()). GetMachine() returns the full VCFAMachine.

    Only machines in deployments are listed, including onboarded ones. Machines outside deployments
    are listed by Get-VCFAMachine.

    .PARAMETER Name
    Only machines with these names. Wildcards (*, ?) are allowed.

    .PARAMETER Project
    Only machines in these projects, from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER ProjectId
    Only machines in the projects with these ids

    .PARAMETER Origin
    Only machines with these origins

    .PARAMETER ResourceType
    The machine resource types to list. Default: Cloud.vSphere.Machine, Cloud.Machine,
    Cloud.AWS.EC2.Instance, Cloud.Azure.Machine and Cloud.GCP.Machine

    .PARAMETER Server
    The connection to use. Defaults to the default connection; ignored with -Project.

    .OUTPUTS
    VCFAMachineInventoryItem

    .EXAMPLE
    Get-VCFAMachineInventory -Origin ONBOARDED | Format-Table Name, OwnedBy, OsType, OperatingSystem

    .EXAMPLE
    Get-VCFAMachineInventory | Group-Object OsType | Select-Object Name, Count

    .EXAMPLE
    Get-VCFAProject -Name 'Finance' | Get-VCFAMachineInventory | Export-Csv machines.csv

    .EXAMPLE
    (Get-VCFAMachineInventory -Name 'web01').GetMachine().PowerOff()
#>
[CmdletBinding(DefaultParameterSetName="Standard")][OutputType([VCFAMachineInventoryItem])]

    Param (
        [Parameter(Position=0)]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByProject")]
        [VCFAProject[]]$Project,

        [Parameter(ParameterSetName="Standard")]
        [ValidateNotNullOrEmpty()]
        [String[]]$ProjectId,

        [Parameter()]
        [ValidateSet('DEPLOYED', 'ONBOARDED', 'MIGRATED', 'DISCOVERED')]
        [String[]]$Origin,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]]$ResourceType,

        [Parameter(ParameterSetName="Standard")]
        [Object]$Server
    )

    Process {
        $Targets = if ($PSCmdlet.ParameterSetName -eq 'ByProject') {
            $Project | Group-Object -Property Server | ForEach-Object {
                [pscustomobject]@{ Connection = $_.Group[0].Connection; ProjectIds = @($_.Group.Id) }
            }
        }
        else {
            [pscustomobject]@{ Connection = (Resolve-VCFAConnection -Server $Server); ProjectIds = $ProjectId }
        }

        foreach ($Target in $Targets) {
            $Query = @{}
            if ($Target.ProjectIds) { $Query['projects'] = @($Target.ProjectIds) }
            if ($Origin) { $Query['origin'] = @($Origin) }
            if ($ResourceType) { $Query['resourceTypes'] = @($ResourceType) }
            # --- One name: let the server search for its longest literal part; the full pattern is matched here
            if ($Name -and @($Name).Count -eq 1) {
                $Literal = @(($Name[0] -split '[*?\[\]]') | Sort-Object -Property Length -Descending)[0]
                if ($Literal.Length -ge 2) { $Query['search'] = $Literal }
            }
            try {
                [VCFAMachineInventoryItem]::Query($Target.Connection, $Query) | Where-Object { Test-VCFANameMatch -Value $_.Name -Pattern $Name }
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_))
            }
        }
    }
}
