# VCFA-API: GET /iaas/api/machines
# VCFA-API: GET /iaas/api/machines/{id}
function Get-VCFAMachine {
<#
    .SYNOPSIS
    Get VCF Automation machines

    .DESCRIPTION
    Get machines from the iaas API as VCFAMachine objects. Every page of results is returned.

    Methods: PowerOn(), PowerOff(), Shutdown(), Reboot(), Reset(), Suspend(), Resize(cpu, memoryMB),
    Resize(flavor), NewSnapshot(name), GetSnapshots(), RevertToSnapshot(id), RemoveSnapshot(id),
    GetDisks(), AttachDisk(blockDeviceId), DetachDisk(id), GetNetworkInterfaces(), ChangeSecurityGroups(),
    Update(description, tags, customProperties), Unregister(), Remove(), GetDeployment(),
    GetDeploymentResource(), GetProject(), GetRequests(), Refresh()

    .PARAMETER Id
    The Id of the machine

    .PARAMETER Name
    The name of the machine. Wildcards (*, ?) are matched on the client.

    .PARAMETER Deployment
    Return the machines of these deployments. Accepts pipeline input.

    .PARAMETER Project
    Return the machines of these projects. Accepts pipeline input.

    .PARAMETER Filter
    An OData $filter expression, e.g. "powerState eq 'OFF'"

    .PARAMETER IncludeDeploymentDetails
    Read the machines' deployments now, in bulk (one call per 25 deployments), for OwnedBy, OwnerType,
    Origin and the OS. Without it these properties are read the first time you use them, one deployment
    at a time. Use it when you will filter or show these properties for many machines.

    .PARAMETER Server
    The connection to use. Defaults to the default connection; ignored for -Deployment and -Project.

    .OUTPUTS
    VCFAMachine

    .EXAMPLE
    Get-VCFAMachine

    .EXAMPLE
    Get-VCFAMachine -Name 'web*' | Where-Object PowerState -eq Off | Start-VCFAMachine

    .EXAMPLE
    Get-VCFADeployment -Name 'my-app' | Get-VCFAMachine

    .EXAMPLE
    Get-VCFAMachine -IncludeDeploymentDetails | Where-Object Origin -eq 'ONBOARDED' | Format-Table Name, OwnedBy, Origin

    .EXAMPLE
    (Get-VCFAMachine -Name 'web01').GetResource().GetActions()

    .EXAMPLE
    $Machine = Get-VCFAMachine -Name 'web01'
    $Machine.Resize(4, 8192).Wait()
#>
[CmdletBinding(DefaultParameterSetName="Standard")][OutputType([VCFAMachine])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ById")]
        [Alias('MachineId')]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(Mandatory=$true, ParameterSetName="ByName", Position=0)]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByDeployment")]
        [VCFADeployment[]]$Deployment,

        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByProject")]
        [VCFAProject[]]$Project,

        [Parameter(ParameterSetName="Standard")]
        [ValidateNotNullOrEmpty()]
        [String]$Filter,

        [Parameter()]
        [Switch]$IncludeDeploymentDetails,

        [Parameter()]
        [Object]$Server
    )

    Begin {
        if ($PSCmdlet.ParameterSetName -notin 'ByDeployment', 'ByProject') {
            $Connection = Resolve-VCFAConnection -Server $Server
        }
    }

    Process {
        $Machines = try {
            switch ($PSCmdlet.ParameterSetName) {
                'ById' {
                    foreach ($Item in $Id) {
                        try { [VCFAMachine]::Get($Connection, $Item) }
                        catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
                    }
                }
                'ByName' {
                    # --- One query for all names, filtered on the server where it can be (see
                    # --- ConvertTo-VCFANameFilter); the full patterns are then matched here
                    $NameFilter = ConvertTo-VCFANameFilter -Name $Name -Wildcard:$Connection.UseServerNameFilter
                    $Found = try { [VCFAMachine]::Query($Connection, $NameFilter) }
                    catch {
                        if (-not (Test-VCFAFilterRejected -ErrorRecord $_ -Filter $NameFilter)) { throw }
                        Write-Verbose -Message "$($Connection.Server) does not support the name filter $NameFilter; matching names here"
                        $Connection.UseServerNameFilter = $false
                        [VCFAMachine]::Query($Connection, (ConvertTo-VCFANameFilter -Name $Name))
                    }
                    $Found | Where-Object { Test-VCFANameMatch -Value $_.Name -Pattern $Name }
                }
                'ByDeployment' { foreach ($Item in $Deployment) { $Item.GetMachines() } }
                'ByProject'    { foreach ($Item in $Project) { $Item.GetMachines() } }
                'Standard'     { [VCFAMachine]::Query($Connection, $Filter) }
            }
        }
        catch {
            $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_))
        }
        $Machines = @($Machines | Where-Object { $_ -is [VCFAMachine] })
        if ($Machines.Count -and $IncludeDeploymentDetails.IsPresent) {
            try { [VCFAMachine]::LoadDeploymentDetails([VCFAMachine[]]$Machines) }
            catch {
                Write-Warning -Message "Could not read the machines' deployments now; OwnedBy, Origin and the OS will be read when you use them: $($_.Exception.Message)"
            }
        }
        $Machines
    }
}
