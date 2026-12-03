# VCFA-API: POST /iaas/api/machines
function New-VCFAMachine {
<#
    .SYNOPSIS
    Provision a machine through the iaas API

    .DESCRIPTION
    Creates a machine directly from a flavor and image mapping, without a template or catalog item.
    Approval and lease policies of the catalog do not apply. Use a catalog request for governed
    provisioning.

    .PARAMETER Name
    The machine name

    .PARAMETER Project
    The project to provision in, from Get-VCFAProject

    .PARAMETER ProjectId
    The Id of the project to provision in

    .PARAMETER Flavor
    The flavor mapping name, e.g. small

    .PARAMETER FlavorRef
    A provider instance type instead of a flavor mapping, e.g. t2.micro

    .PARAMETER Image
    The image mapping name, e.g. ubuntu

    .PARAMETER ImageRef
    A provider image reference instead of an image mapping

    .PARAMETER Description
    The machine description

    .PARAMETER DeploymentId
    Add the machine to this existing deployment

    .PARAMETER Tag
    Tags, as @{ key = 'value' }

    .PARAMETER Constraint
    Placement constraints as tag expressions, e.g. 'env:dev' or '!pci:true'. Constraints are hard
    (mandatory); prefix one with ~ to make it soft, e.g. '~ssd:true'.

    .PARAMETER CustomProperties
    Custom properties

    .PARAMETER BootConfig
    cloud-init or cloudbase-init content to run on first boot

    .PARAMETER Specification
    The full iaas MachineSpecification as a hashtable, for fields without a parameter (nics, disks,
    imageDiskConstraints, ...)

    .PARAMETER WaitForCompletion
    Wait for provisioning to finish and return the new machine instead of the request

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 1800.

    .PARAMETER Server
    The connection to use. Defaults to the default connection.

    .OUTPUTS
    VCFAIaasRequest, or VCFAMachine with -WaitForCompletion

    .EXAMPLE
    New-VCFAMachine -Name 'test01' -Project (Get-VCFAProject -Name 'Dev') -Flavor small -Image ubuntu -WaitForCompletion

    .EXAMPLE
    New-VCFAMachine -Specification @{ name = 'test02'; projectId = $ProjectId; flavor = 'small'; image = 'ubuntu'; nics = @(@{ networkId = $NetId }) }
#>
[CmdletBinding(DefaultParameterSetName="ByProject", SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFAIaasRequest], [VCFAMachine])]

    Param (
        [Parameter(Mandatory=$true, ParameterSetName="ByProject", Position=0)]
        [Parameter(Mandatory=$true, ParameterSetName="ByProjectId", Position=0)]
        [ValidateNotNullOrEmpty()]
        [String]$Name,

        [Parameter(Mandatory=$true, ParameterSetName="ByProject")]
        [VCFAProject]$Project,

        [Parameter(Mandatory=$true, ParameterSetName="ByProjectId")]
        [ValidateNotNullOrEmpty()]
        [String]$ProjectId,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [ValidateNotNullOrEmpty()]
        [String]$Flavor,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [ValidateNotNullOrEmpty()]
        [String]$FlavorRef,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [ValidateNotNullOrEmpty()]
        [String]$Image,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [ValidateNotNullOrEmpty()]
        [String]$ImageRef,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [String]$Description,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [ValidateNotNullOrEmpty()]
        [String]$DeploymentId,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [Hashtable]$Tag,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [String[]]$Constraint,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [Hashtable]$CustomProperties,

        [Parameter(ParameterSetName="ByProject")]
        [Parameter(ParameterSetName="ByProjectId")]
        [String]$BootConfig,

        [Parameter(Mandatory=$true, ParameterSetName="BySpecification")]
        [Hashtable]$Specification,

        [Parameter()]
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 1800,

        [Parameter()]
        [Object]$Server
    )

    if ($PSCmdlet.ParameterSetName -eq 'BySpecification') {
        $Body = $Specification
        $Connection = Resolve-VCFAConnection -Server $Server
    }
    else {
        if (-not ($Flavor -or $FlavorRef)) { throw 'Give -Flavor or -FlavorRef' }
        if (-not ($Image -or $ImageRef)) { throw 'Give -Image or -ImageRef' }
        if ($Project) {
            $ProjectId = $Project.Id
            $Connection = $Project.Connection
        }
        else {
            $Connection = Resolve-VCFAConnection -Server $Server
        }
        $Body = @{ name = $Name; projectId = $ProjectId }
        if ($Flavor) { $Body.flavor = $Flavor }
        if ($FlavorRef) { $Body.flavorRef = $FlavorRef }
        if ($Image) { $Body.image = $Image }
        if ($ImageRef) { $Body.imageRef = $ImageRef }
        if ($Description) { $Body.description = $Description }
        if ($DeploymentId) { $Body.deploymentId = $DeploymentId }
        if ($Tag) { $Body.tags = [VCFAObject]::HashtableToTags($Tag) }
        if ($Constraint) {
            $Body.constraints = @($Constraint | ForEach-Object { @{ mandatory = -not $_.StartsWith('~'); expression = $_.TrimStart('~') } })
        }
        if ($CustomProperties) { $Body.customProperties = $CustomProperties }
        if ($BootConfig) { $Body.bootConfig = @{ content = $BootConfig } }
    }

    if (-not $PSCmdlet.ShouldProcess($Connection.Server, "Create machine '$($Body.name)'")) { return }

    try {
        $Request = [VCFAMachine]::Create($Connection, $Body)
        if (-not $WaitForCompletion.IsPresent) { return $Request }
        $Final = Complete-VCFARequest -Request $Request -Wait -TimeoutSeconds $CompletionTimeout
        if ($Final -is [VCFARequest] -and $Final.IsSuccessful()) { return $Final.GetMachines() }
        $Final
    }
    catch {
        $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Body.name))
    }
}
