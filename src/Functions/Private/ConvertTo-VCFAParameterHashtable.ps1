function ConvertTo-VCFAParameterHashtable {
<#
    .SYNOPSIS
    Build an API body or query hashtable from the parameters a command was called with

    .DESCRIPTION
    Used by the generated commands. -Map maps command parameter names to API field names; only
    parameters that were given are included. Switches become booleans, DateTime values become ISO 8601
    strings, and the parameters named in -TagParameter (hashtables) become the API's tag list
    (@{ key = ...; value = ... } items).

    .PARAMETER BoundParameters
    $PSBoundParameters of the calling command

    .PARAMETER Map
    Command parameter name = API field name

    .PARAMETER TagParameter
    Parameters whose hashtable value is a set of tags

    .EXAMPLE
    ConvertTo-VCFAParameterHashtable -BoundParameters $PSBoundParameters -Map @{ Name = 'name'; RegionId = 'regionId' }
#>
[CmdletBinding()][OutputType([hashtable])]

    Param (
        [Parameter(Mandatory=$true)]
        [System.Collections.IDictionary]$BoundParameters,

        [Parameter(Mandatory=$true)]
        [System.Collections.IDictionary]$Map,

        [Parameter()]
        [String[]]$TagParameter = @()
    )

    $Result = @{}
    foreach ($ParameterName in $Map.Keys) {
        if (-not $BoundParameters.ContainsKey($ParameterName)) { continue }
        $Value = $BoundParameters[$ParameterName]
        if ($Value -is [System.Management.Automation.SwitchParameter]) { $Value = $Value.IsPresent }
        elseif ($Value -is [datetime]) { $Value = $Value.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ') }
        elseif ($TagParameter -contains $ParameterName -and $Value -is [System.Collections.IDictionary]) {
            $Value = [VCFAObject]::HashtableToTags($Value)
        }
        $Result[$Map[$ParameterName]] = $Value
    }
    $Result
}

function Merge-VCFABody {
<#
    .SYNOPSIS
    Merge parameter values into a request body given as a hashtable or object

    .DESCRIPTION
    Used by the generated commands that take both -Body and typed parameters: the typed parameters win.

    .PARAMETER Body
    The body given with -Body

    .PARAMETER Overrides
    Fields from typed parameters
#>
[CmdletBinding()][OutputType([hashtable])]

    Param (
        [Parameter(Mandatory=$true)]
        [Object]$Body,

        [Parameter()]
        [System.Collections.IDictionary]$Overrides = @{}
    )

    $Result = @{}
    if ($Body -is [System.Collections.IDictionary]) {
        foreach ($Key in $Body.Keys) { $Result[$Key] = $Body[$Key] }
    }
    elseif ($Body -is [string]) {
        $Parsed = $Body | ConvertFrom-Json
        foreach ($Property in $Parsed.PSObject.Properties) { $Result[$Property.Name] = $Property.Value }
    }
    else {
        foreach ($Property in $Body.PSObject.Properties) { $Result[$Property.Name] = $Property.Value }
    }
    foreach ($Key in $Overrides.Keys) { $Result[$Key] = $Overrides[$Key] }
    $Result
}
