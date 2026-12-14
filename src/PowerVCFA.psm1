<#
     ____                       __     ______ _____ _
    |  _ \ _____      _____ _ _\ \   / / ___|  ___/ \
    | |_) / _ \ \ /\ / / _ \ '__\ \ / / |   | |_ / _ \
    |  __/ (_) \ V  V /  __/ |   \ V /| |___|  _/ ___ \
    |_|   \___/ \_/\_/ \___|_|    \_/  \____|_|/_/   \_\

    PowerShell module for VMware Cloud Foundation Automation.
    Forked from PowervRA (https://github.com/jakkulabs/PowervRA).
#>

# --- 1. Classes. Every file in Classes\ is read and run as ONE script, in file-name order, so
# ---    classes in different files can refer to each other (a separate parse per file cannot).
$ClassFiles = Get-ChildItem -Path (Join-Path $PSScriptRoot 'Classes') -Filter '*.ps1' | Sort-Object -Property Name
$ClassSource = ($ClassFiles | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) }) -join "`n"
# ---    PowerShell caches the classes compiled from a script by its text, and cached classes stay bound to
# ---    the module instance that first loaded them. A unique line makes Import-Module -Force compile them
# ---    again for the new instance.
$ClassSource += "`n# Loaded $([guid]::NewGuid())"
. ([scriptblock]::Create($ClassSource))

# --- 2. Functions. Read and run as one script too: dot-sourcing several hundred files one at a time
# ---    is slow. Set $env:POWERVCFA_DEBUG_LOAD = 1 to dot-source them one by one instead, so errors and
# ---    breakpoints point at the right file and line.
$PrivateFiles = @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'Functions\Private') -Filter '*.ps1' -Recurse)
$PublicFiles = @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'Functions\Public') -Filter '*.ps1' -Recurse)
if ($env:POWERVCFA_DEBUG_LOAD) {
    foreach ($File in $PrivateFiles + $PublicFiles) { . $File.FullName }
}
else {
    # --- The unique line again: the functions' parameter types must resolve to this load's classes
    $FunctionSource = (($PrivateFiles + $PublicFiles) | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) }) -join "`n"
    . ([scriptblock]::Create($FunctionSource + "`n# Loaded $([guid]::NewGuid())"))
}
$PublicFunctions = $PublicFiles.BaseName

# --- 3. Session state: every open connection, and the default one (the most recent)
$Script:VCFAConnections = [System.Collections.Generic.List[object]]::new()  # --- object: the classes are compiled after this script
$Script:VCFADefaultConnection = $null

# --- 4. Make the classes usable by name ([VCFAMachine]) after Import-Module, without 'using module'
$TypeAccelerators = [psobject].Assembly.GetType('System.Management.Automation.TypeAccelerators')
$Script:VCFAExportedTypes = foreach ($Match in [regex]::Matches($ClassSource, '(?m)^\s*(?:class|enum)\s+(\w+)')) {
    $Type = $Match.Groups[1].Value -as [type]
    if ($Type) {
        $TypeAccelerators::Add($Type.FullName, $Type)
        $Type
    }
}

# --- 5. Lazy properties. PowerShell classes have no property getters, so these are script properties
# ---    on the class, computed when read (see VCFAMachine).
# ---    The type is looked up by name: this script is cached too, so a type literal could still mean
# ---    the classes of an earlier import.
$MachineType = 'VCFAMachine' -as [type]
foreach ($LazyProperty in $MachineType::LazyProperties) {
    Update-TypeData -TypeName VCFAMachine -MemberType ScriptProperty -MemberName $LazyProperty -Force `
        -Value ([scriptblock]::Create("`$this.GetLazyValue('$LazyProperty')"))
}

$ExecutionContext.SessionState.Module.OnRemove = {
    Remove-TypeData -TypeName VCFAMachine -ErrorAction SilentlyContinue
    foreach ($Type in $Script:VCFAExportedTypes) { [void]$TypeAccelerators::Remove($Type.FullName) }
    Remove-Variable -Name DefaultVCFAServer, DefaultVCFAServers -Scope Global -Force -ErrorAction SilentlyContinue
}

Export-ModuleMember -Function $PublicFunctions
