# VCFA-API: PATCH /project-service/api/projects/{id}/principals
function Add-VCFAProjectPrincipal {
<#
    .SYNOPSIS
    Add users or groups to projects, or change their role

    .DESCRIPTION
    Other users and groups of the project are kept.

    .PARAMETER Project
    Projects from Get-VCFAProject. Accepts pipeline input.

    .PARAMETER Id
    The Id of the project

    .PARAMETER Name
    The name of the project

    .PARAMETER Email
    The email addresses of users, or the names of groups as the identity provider shows them

    .PARAMETER Role
    Administrator, Member, Viewer or Supervisor

    .PARAMETER Type
    User (default) or Group

    .PARAMETER Force
    Do not ask for confirmation

    .PARAMETER Server
    The connection to use with -Id or -Name. Defaults to the default connection.

    .OUTPUTS
    VCFAProject

    .EXAMPLE
    Get-VCFAProject -Name 'Engineering' | Add-VCFAProjectPrincipal -Email 'dev1@corp.local', 'dev2@corp.local' -Role Member

    .EXAMPLE
    Add-VCFAProjectPrincipal -Name 'Engineering' -Email 'eng-admins@corp.local' -Type Group -Role Administrator

    .EXAMPLE
    $Project.AddPrincipal('dev1@corp.local', 'member')
#>
[CmdletBinding(DefaultParameterSetName="ByProject", SupportsShouldProcess, ConfirmImpact='Medium')][OutputType([VCFAProject])]

    Param (
        [Parameter(Mandatory=$true, ValueFromPipeline=$true, ParameterSetName="ByProject")]
        [VCFAProject[]]$Project,

        [Parameter(Mandatory=$true, ParameterSetName="ById")]
        [Alias('ProjectId')]
        [ValidateNotNullOrEmpty()]
        [String[]]$Id,

        [Parameter(Mandatory=$true, ParameterSetName="ByName")]
        [ValidateNotNullOrEmpty()]
        [String[]]$Name,

        [Parameter(Mandatory=$true, Position=0)]
        [ValidateNotNullOrEmpty()]
        [String[]]$Email,

        [Parameter(Mandatory=$true)]
        [ValidateSet('Administrator', 'Member', 'Viewer', 'Supervisor')]
        [String]$Role,

        [Parameter()]
        [ValidateSet('User', 'Group')]
        [String]$Type = 'User',

        [Parameter()]
        [Switch]$Force,

        [Parameter(ParameterSetName="ById")]
        [Parameter(ParameterSetName="ByName")]
        [Object]$Server
    )

    Process {
        foreach ($Target in (Resolve-VCFAProject -Project $Project -Id $Id -Name $Name -Server $Server)) {
            if (-not ($Force.IsPresent -or $PSCmdlet.ShouldProcess($Target.ToString(), "Add $($Email -join ', ') as $Role"))) { continue }
            try {
                $Changes = @($Email | ForEach-Object { @{ email = $_; role = $Role.ToLowerInvariant(); type = $Type.ToLowerInvariant() } })
                $Target.ModifyPrincipals($Changes, @())
            }
            catch {
                $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Target))
            }
        }
    }
}
