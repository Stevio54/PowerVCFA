# VCFA-API: GET /deployment/api/deployments/names/{name}
function Test-VCFADeploymentName {
<#
    .SYNOPSIS
    Test whether a deployment name is already used

    .DESCRIPTION
    Returns $true when a deployment with the name exists. Deployment names are unique, so use this
    before a catalog request or a rename.

    .PARAMETER Name
    The deployment names to test. Accepts pipeline input.

    .PARAMETER Server
    The connection to use. Defaults to the default connection.

    .OUTPUTS
    System.Boolean

    .EXAMPLE
    if (Test-VCFADeploymentName -Name 'app-prod') { throw 'Pick another name' }
#>
[CmdletBinding()][OutputType([bool])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, Position=0)]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter()]
        [Object]$Server
    )

    Begin {
        $Connection = Resolve-VCFAConnection -Server $Server
    }

    Process {
        foreach ($Item in $Name) {
            try { [VCFADeployment]::NameExists($Connection, $Item) }
            catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
        }
    }
}
