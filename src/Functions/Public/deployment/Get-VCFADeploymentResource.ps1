# VCFA-API: GET /deployment/api/deployments/{deploymentId}/resources
# VCFA-API: GET /deployment/api/resources
# VCFA-API: GET /deployment/api/resources/{resourceId}
function Get-VCFADeploymentResource {
<#
    .SYNOPSIS
    Get deployment resources: machines, disks, networks, custom resources, ...

    .DESCRIPTION
    Get the resources of deployments, or search resources across all deployments, as
    VCFADeploymentResource objects.
    Methods: GetActions(), GetAction(id), InvokeAction(id[, inputs[, reason]]), GetRequests(),
    GetMachine(), GetDeployment(), Delete(), Refresh()

    .PARAMETER Deployment
    Deployments from Get-VCFADeployment. Accepts pipeline input.

    .PARAMETER Id
    The Id of the resource

    .PARAMETER ResourceType
    Only resources of these types, e.g. Cloud.vSphere.Machine

    .PARAMETER ProjectId
    Search: only resources in these projects

    .PARAMETER Tag
    Search: only resources with these tags, as key:value

    .PARAMETER Search
    Search: only resources whose name or properties contain this text

    .PARAMETER Server
    The connection to use with -Id or a search. Defaults to the default connection.

    .OUTPUTS
    VCFADeploymentResource

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFADeploymentResource

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFADeploymentResource -ResourceType Cloud.vSphere.Machine

    .EXAMPLE
    # Every vSphere disk in the organization tagged env:prod
    Get-VCFADeploymentResource -ResourceType Cloud.vSphere.Disk -Tag 'env:prod'
#>
[CmdletBinding(DefaultParameterSetName="Search")][OutputType([VCFADeploymentResource])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByDeployment", Position=0)]
        [VCFADeployment[]]$Deployment,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(ParameterSetName="ByDeployment")]
        [Parameter(ParameterSetName="Search")]
        [ValidateNotNullOrEmpty()]
        [String[]]$ResourceType,

        [Parameter(ParameterSetName="Search")]
        [ValidateNotNullOrEmpty()]
        [String[]]$ProjectId,

        [Parameter(ParameterSetName="Search")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Tag,

        [Parameter(ParameterSetName="Search")]
        [ValidateNotNullOrEmpty()]
        [String]$Search,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="Search")]
        [Object]$Server
    )

    Process {
        switch ($PSCmdlet.ParameterSetName) {
            'ByDeployment' {
                foreach ($Item in $Deployment) {
                    try {
                        if ($ResourceType) { $Item.GetResources($ResourceType) } else { $Item.GetResources() }
                    }
                    catch {
                        $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item))
                    }
                }
            }
            'ById' {
                $Connection = Resolve-VCFAConnection -Server $Server
                foreach ($Item in $Id) {
                    try { [VCFADeploymentResource]::Get($Connection, $Item) }
                    catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
                }
            }
            'Search' {
                $Connection = Resolve-VCFAConnection -Server $Server
                $Query = @{}
                if ($ResourceType) { $Query.resourceTypes = $ResourceType }
                if ($ProjectId) { $Query.projects = $ProjectId }
                if ($Tag) { $Query.tags = $Tag }
                if ($Search) { $Query.search = $Search }
                try { [VCFADeploymentResource]::Query($Connection, $Query) }
                catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_)) }
            }
        }
    }
}
