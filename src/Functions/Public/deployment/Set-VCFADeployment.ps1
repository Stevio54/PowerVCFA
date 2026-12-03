# VCFA-API: PATCH /deployment/api/deployments/{deploymentId}
function Set-VCFADeployment {
<#
    .SYNOPSIS
    Rename deployments or change their description

    .PARAMETER Deployment
    Deployments from Get-VCFADeployment. Accepts pipeline input.

    .PARAMETER Id
    The Id of the deployment

    .PARAMETER NewName
    The new name. Deployment names are unique; see Test-VCFADeploymentName.

    .PARAMETER Description
    The new description

    .PARAMETER IconId
    The id of an uploaded icon

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id. Defaults to the default connection.

    .OUTPUTS
    VCFADeployment

    .EXAMPLE
    Get-VCFADeployment -Name 'app-test' | Set-VCFADeployment -NewName 'app-prod' -Description 'Production'

    .EXAMPLE
    $Deployment.Update('app-prod', 'Production')
#>
[CmdletBinding(DefaultParameterSetName="ByDeployment", SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFADeployment])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByDeployment")]
        [VCFADeployment[]]$Deployment,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String]$NewName,

        [Parameter()]
        [AllowEmptyString()]
        [String]$Description,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String]$IconId,

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Object]$Server
    )

    Process {
        $Targets = if ($PSCmdlet.ParameterSetName -eq 'ById') {
            $Connection = Resolve-VCFAConnection -Server $Server
            foreach ($Item in $Id) { [VCFADeployment]::new([pscustomobject]@{ id = $Item; name = $Item }, $Connection) }
        }
        else {
            $Deployment
        }
        $DescriptionValue = if ($PSBoundParameters.ContainsKey('Description')) { $Description } else { $null }

        foreach ($Target in $Targets) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), 'Update deployment'))) { continue }
            try {
                $Target.Update($NewName, $DescriptionValue, $IconId)
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
