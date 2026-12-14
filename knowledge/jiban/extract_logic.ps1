param(
    [string]$ScriptDom,
    [string]$Roslyn,
    [string]$Output = (Join-Path $PSScriptRoot 'logic-events.tsv')
)

$ErrorActionPreference = 'Stop'
if (-not $ScriptDom) {
    $ads = Join-Path $env:ProgramFiles 'Azure Data Studio/resources/app/extensions/mssql/sqltoolsservice/Windows'
    $candidate = Get-ChildItem -LiteralPath $ads -Directory -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName 'Microsoft.SqlServer.TransactSql.ScriptDom.dll' } |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $candidate) { throw 'Specify the .NET-compatible ScriptDom 161 assembly via -ScriptDom.' }
    $ScriptDom = $candidate
}
if (-not $Roslyn) {
    $Roslyn = $PSHOME
}

$roslynCore = Join-Path $Roslyn 'Microsoft.CodeAnalysis.dll'
$roslynCSharp = Join-Path $Roslyn 'Microsoft.CodeAnalysis.CSharp.dll'
Add-Type -Path $ScriptDom
Add-Type -Path $roslynCore
Add-Type -Path $roslynCSharp
$references = @(Get-ChildItem -LiteralPath (Join-Path $PSHOME 'ref') -Filter '*.dll' |
    Select-Object -ExpandProperty FullName)
$references += @($ScriptDom, $roslynCore, $roslynCSharp)
Add-Type -Path (Join-Path $PSScriptRoot 'ExtractLogic.cs') -IgnoreWarnings -WarningAction SilentlyContinue -ReferencedAssemblies $references
[JibanLogic.ExtractLogic]::Run($PSScriptRoot, $Output)
