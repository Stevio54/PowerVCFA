# VCFA-API: PATCH /iaas/api/machines/{id}/network-interfaces/{networkId}
# VCFA-API: POST /iaas/api/machines/{id}/operations/change-security-groups
function Set-VCFAMachineNetworkInterface {
<#
    .SYNOPSIS
    Change machine network interfaces: name, description, address, custom properties and security groups

    .DESCRIPTION
    Uses the iaas API. Day-2 policies do not govern these calls.

    .PARAMETER NetworkInterface
    Interfaces from Get-VCFAMachineNetworkInterface. Accepts pipeline input.

    .PARAMETER NewName
    The new name of the interface

    .PARAMETER Description
    The new description

    .PARAMETER Address
    The new IP address

    .PARAMETER CustomProperties
    Custom properties to set

    .PARAMETER SecurityGroupId
    Replace the interface's security groups with these (vSphere machines). Starts a request.

    .PARAMETER WaitForCompletion
    With -SecurityGroupId: wait for the request and return the refreshed interface

    .PARAMETER CompletionTimeout
    Seconds to wait with -WaitForCompletion. Default 300.

    .PARAMETER Force
    Do not ask for confirmation

    .OUTPUTS
    VCFAMachineNetworkInterface, or VCFAIaasRequest with -SecurityGroupId and no -WaitForCompletion

    .EXAMPLE
    Get-VCFAMachine -Name 'web01' | Get-VCFAMachineNetworkInterface | Set-VCFAMachineNetworkInterface -Description 'front end'

    .EXAMPLE
    $Nic | Set-VCFAMachineNetworkInterface -SecurityGroupId $WebGroup.id, $MgmtGroup.id -WaitForCompletion
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFAMachineNetworkInterface], [VCFAIaasRequest])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, Position=0)]
        [VCFAMachineNetworkInterface[]]$NetworkInterface,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String]$NewName,

        [Parameter()]
        [AllowEmptyString()]
        [String]$Description,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String]$Address,

        [Parameter()]
        [Hashtable]$CustomProperties,

        [Parameter()]
        [AllowEmptyCollection()]
        [String[]]$SecurityGroupId,

        [Parameter()]
        [Switch]$WaitForCompletion,

        [Parameter()]
        [Int]$CompletionTimeout = 300,

        [Parameter()]
        [Switch]$Force
    )

    Process {
        $Patch = $PSBoundParameters.ContainsKey('NewName') -or $PSBoundParameters.ContainsKey('Description') -or
                 $PSBoundParameters.ContainsKey('Address') -or $PSBoundParameters.ContainsKey('CustomProperties')
        $DescriptionValue = if ($PSBoundParameters.ContainsKey('Description')) { $Description } else { $null }

        foreach ($Item in $NetworkInterface) {
            $Target = "$($Item.MachineName) / $Item"
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target, 'Update network interface'))) { continue }
            try {
                if ($Patch) { $null = $Item.Update($NewName, $DescriptionValue, $Address, $CustomProperties) }
                if ($PSBoundParameters.ContainsKey('SecurityGroupId')) {
                    $Request = $Item.SetSecurityGroups($SecurityGroupId)
                    Complete-VCFARequest -Request $Request -Wait:$WaitForCompletion -TimeoutSeconds $CompletionTimeout -Target $Item
                }
                else {
                    $Item
                }
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item))
            }
        }
    }
}
