function Test-VCFANameMatch {
<#
    .SYNOPSIS
    True when $Value matches any of the wildcard patterns (or when there are no patterns)
#>
[CmdletBinding()][OutputType([bool])]

    Param (
        [Parameter()]
        [AllowEmptyString()]
        [AllowNull()]
        [String]$Value,

        [Parameter()]
        [String[]]$Pattern
    )

    if (-not $Pattern) { return $true }
    foreach ($Item in $Pattern) { if ($Value -like $Item) { return $true } }
    return $false
}
