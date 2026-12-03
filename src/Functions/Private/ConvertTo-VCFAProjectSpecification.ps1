function ConvertTo-VCFAProjectSpecification {
<#
    .SYNOPSIS
    Build an iaas ProjectSpecification from the bound parameters of New-VCFAProject or Set-VCFAProject

    .DESCRIPTION
    Only parameters that were given are added, so Set-VCFAProject changes only those fields.
#>
[CmdletBinding()][OutputType([hashtable])]

    Param (
        [Parameter(Mandatory=$true)]
        [System.Collections.IDictionary]$BoundParameters
    )

    $Spec = @{}
    $Map = @{
        Description = 'description'; OperationTimeout = 'operationTimeout'; PlacementPolicy = 'placementPolicy'
        MachineNamingTemplate = 'machineNamingTemplate'; CustomProperties = 'customProperties'; Constraints = 'constraints'
    }
    foreach ($Key in $Map.Keys) {
        if ($BoundParameters.ContainsKey($Key)) { $Spec[$Map[$Key]] = $BoundParameters[$Key] }
    }
    foreach ($Role in 'Administrators', 'Members', 'Viewers', 'Supervisors') {
        if ($BoundParameters.ContainsKey($Role)) { $Spec[$Role.ToLowerInvariant()] = [VCFAProject]::ToUsers($BoundParameters[$Role]) }
    }
    if ($BoundParameters.ContainsKey('Zones')) {
        $Spec.zoneAssignmentConfigurations = @($BoundParameters['Zones'] | ForEach-Object {
            if ($_ -is [VCFAProjectZoneAssignment]) { $_.ToSpecification() } else { $_ }
        })
    }
    if ($BoundParameters.ContainsKey('SharedResources')) {
        $Value = $BoundParameters['SharedResources']
        $Spec.sharedResources = if ($Value -is [System.Management.Automation.SwitchParameter]) { $Value.IsPresent } else { "$Value" -eq 'true' }
    }
    $Spec
}
