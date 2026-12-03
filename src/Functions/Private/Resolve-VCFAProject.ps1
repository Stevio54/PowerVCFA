function Resolve-VCFAProject {
<#
    .SYNOPSIS
    Turn the -Project / -Id / -Name parameters of a project command into VCFAProject objects

    .DESCRIPTION
    -Project objects are returned as they are. -Id and -Name look the project up. A name that matches
    no project writes an error.
#>
[CmdletBinding()][OutputType([VCFAProject])]

    Param (
        [Parameter()]
        [VCFAProject[]]$Project,

        [Parameter()]
        [String[]]$Id,

        [Parameter()]
        [String[]]$Name,

        [Parameter()]
        [Object]$Server
    )

    if ($Project) { return $Project }

    $Connection = Resolve-VCFAConnection -Server $Server

    foreach ($Item in $Id) {
        try { [VCFAProject]::Get($Connection, $Item) }
        catch { $PSCmdlet.WriteError((ConvertTo-VCFAErrorRecord -ErrorRecord $_ -TargetObject $Item)) }
    }

    foreach ($Item in $Name) {
        $Found = [VCFAProject]::Query($Connection, "name eq '$([VCFAObject]::EscapeOData($Item))'")
        if (-not $Found) {
            Write-Error -Message "No project named '$Item' was found on $($Connection.Server)" -TargetObject $Item -Category ObjectNotFound
        }
        $Found
    }
}
