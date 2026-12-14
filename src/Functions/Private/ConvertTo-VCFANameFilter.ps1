function ConvertTo-VCFANameFilter {
<#
    .SYNOPSIS
    Turn -Name values into an OData $filter, so the server returns only matching objects

    .DESCRIPTION
    A name without wildcards becomes "name eq 'value'". With -Wildcard, a name with wildcards becomes a
    case-insensitive filter on its most selective literal part:
      web*      startswith(toupper(name),'WEB')
      *-db      endswith(toupper(name),'-DB')
      *prod*    substringof('PROD',toupper(name))
    The filter only narrows the list: callers still match the full pattern with Test-VCFANameMatch.
    Returns $null when the names cannot be filtered on the server (a pattern with no literal part,
    such as *, or a wildcard without -Wildcard); the caller then lists everything.

    .PARAMETER Name
    The -Name values of the command

    .PARAMETER Field
    The API field to filter on. Default: name

    .PARAMETER Wildcard
    Also filter wildcard names on the server. Not every API supports the functions this uses: see
    Test-VCFAFilterRejected.

    .EXAMPLE
    ConvertTo-VCFANameFilter -Name 'web*', 'db01' -Wildcard
#>
[CmdletBinding()][OutputType([String])]

    Param (
        [Parameter(Mandatory=$true)]
        [AllowEmptyCollection()]
        [String[]]$Name,

        [Parameter()]
        [String]$Field = 'name',

        [Parameter()]
        [Switch]$Wildcard
    )

    $Clauses = [System.Collections.Generic.List[string]]::new()
    foreach ($Item in $Name) {
        if (-not [WildcardPattern]::ContainsWildcardCharacters($Item)) {
            $Clauses.Add("$Field eq '$([VCFAObject]::EscapeOData([WildcardPattern]::Unescape($Item)))'")
            continue
        }
        if (-not $Wildcard.IsPresent) { return $null }

        # --- Split the pattern into literal text and wildcards (*, ?, [...]); ` escapes a character
        $Tokens = [System.Collections.Generic.List[object]]::new()
        $Literal = [System.Text.StringBuilder]::new()
        for ($Position = 0; $Position -lt $Item.Length; $Position++) {
            $Character = $Item[$Position]
            if ($Character -eq '`' -and $Position + 1 -lt $Item.Length) {
                $Position++
                [void]$Literal.Append($Item[$Position])
                continue
            }
            if ($Character -in '*', '?', '[') {
                if ($Literal.Length) { $Tokens.Add($Literal.ToString()); [void]$Literal.Clear() }
                $Tokens.Add($null)
                if ($Character -eq '[') {
                    $Close = $Item.IndexOf(']', $Position + 1)
                    $Position = if ($Close -lt 0) { $Item.Length } else { $Close }
                }
                continue
            }
            [void]$Literal.Append($Character)
        }
        if ($Literal.Length) { $Tokens.Add($Literal.ToString()) }

        $Literals = @($Tokens | Where-Object { $null -ne $_ })
        if ($Literals.Count -eq 0) { return $null }
        $Upper = { param($Text) [VCFAObject]::EscapeOData($Text.ToUpperInvariant()) }
        if ($null -ne $Tokens[0]) {
            $Clauses.Add("startswith(toupper($Field),'$(& $Upper $Tokens[0])')")
        }
        elseif ($null -ne $Tokens[$Tokens.Count - 1] -and $Literals.Count -eq 1) {
            $Clauses.Add("endswith(toupper($Field),'$(& $Upper $Tokens[$Tokens.Count - 1])')")
        }
        else {
            $Longest = $Literals | Sort-Object -Property Length -Descending | Select-Object -First 1
            $Clauses.Add("substringof('$(& $Upper $Longest)',toupper($Field))")
        }
    }
    if ($Clauses.Count -eq 0) { return $null }
    if ($Clauses.Count -eq 1) { return $Clauses[0] }
    ($Clauses | ForEach-Object { "($_)" }) -join ' or '
}

function Test-VCFAFilterRejected {
<#
    .SYNOPSIS
    True when an error means the server does not support a $filter from ConvertTo-VCFANameFilter

    .DESCRIPTION
    Some APIs document only eq, ne, and, or for $filter. A filter with functions (startswith, toupper,
    ...) is then answered with an error. Callers retry without it and set the connection's
    UseServerNameFilter to $false, so later commands do not try again.

    .PARAMETER ErrorRecord
    The error from the request

    .PARAMETER Filter
    The filter that was sent
#>
[CmdletBinding()][OutputType([Bool])]

    Param (
        [Parameter(Mandatory=$true)]
        [Object]$ErrorRecord,

        [Parameter()]
        [AllowEmptyString()]
        [AllowNull()]
        [String]$Filter
    )

    if (-not $Filter -or $Filter -notmatch '\(') { return $false }
    foreach ($StatusCode in 400, 422, 500, 501) {
        if ([VCFAObject]::IsHttpStatus($ErrorRecord, $StatusCode)) { return $true }
    }
    $false
}
