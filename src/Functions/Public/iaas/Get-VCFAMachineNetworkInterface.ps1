# VCFA-API: GET /iaas/api/machines/{id}/network-interfaces/{networkId}
function Get-VCFAMachineNetworkInterface {
<#
    .SYNOPSIS
    Get the network interfaces of machines

    .DESCRIPTION
    Get machine network interfaces as VCFAMachineNetworkInterface objects, ordered by device index.
    Methods: Update(), SetSecurityGroups(), GetMachine(), Refresh()

    .PARAMETER Machine
    Machines from Get-VCFAMachine. Accepts pipeline input.

    .PARAMETER Id
    The Id of the machine

    .PARAMETER Name
    The name of the machine

    .PARAMETER NetworkInterfaceId
    Only the interfaces with these ids

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAMachineNetworkInterface

    .EXAMPLE
    Get-VCFAMachine -Name 'web01' | Get-VCFAMachineNetworkInterface

    .EXAMPLE
    $Machine.GetNetworkInterfaces()[0].Addresses
#>
[CmdletBinding(DefaultParameterSetName="ByMachine")][OutputType([VCFAMachineNetworkInterface])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByMachine")]
        [VCFAMachine[]]$Machine,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [Alias('MachineId')]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(Mandatory=$true, ParameterSetName="ByName")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String[]]$NetworkInterfaceId,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAMachine -Machine $Machine -Id $Id -Name $Name -Server $Server)) {
            try {
                if ($NetworkInterfaceId) { foreach ($Item in $NetworkInterfaceId) { $Target.GetNetworkInterface($Item) } }
                else { $Target.GetNetworkInterfaces() }
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
