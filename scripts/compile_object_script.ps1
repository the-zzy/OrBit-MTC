# Compiles a UTF-8 ObjectScript with the Windows .NET Framework compiler.
# Example:
# .\scripts\compile_object_script.ps1 -Source .\ObjectScript.cs -ImportDll Microsoft.Office.Interop.Excel.dll
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [string]$Source,

    [string]$ClientDir = (Join-Path ${env:ProgramFiles(x86)} 'OrBit Systems Inc/OrBit-Browser Pro'),

    [string[]]$ImportDll = @()
)

$ErrorActionPreference = 'Stop'
$sourcePath = (Get-Item -LiteralPath $Source).FullName
$clientPath = (Get-Item -LiteralPath $ClientDir).FullName
$compiler = Join-Path $env:WINDIR 'Microsoft.NET/Framework/v4.0.30319/csc.exe'
$references = @('System.dll', 'System.Core.dll', 'System.Data.dll', 'System.Windows.Forms.dll', 'System.Xml.dll', 'Microsoft.CSharp.dll')
# -ImportDll 是数组参数，从命令行/Python 传进来可能是一个分号分隔的长串，展开一下
$dllList = @()
foreach ($item in $ImportDll) { $dllList += ($item -split ';') }
foreach ($dll in (@('OrBitScript.dll') + $dllList)) {
    $dllPath = if ([IO.Path]::IsPathRooted($dll)) { $dll } else { Join-Path $clientPath $dll }
    $references += (Get-Item -LiteralPath $dllPath).FullName
}

$assemblyPath = Join-Path ([IO.Path]::GetTempPath()) "OrBitObjectScript-$([Guid]::NewGuid()).dll"
$previousEncoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = [Text.Encoding]::UTF8
    $compilerArgs = @('/nologo', '/target:library', '/codepage:65001', '/utf8output', "/out:$assemblyPath")
    $compilerArgs += $references | ForEach-Object { "/reference:$_" }
    & $compiler @compilerArgs $sourcePath
    $compileExitCode = $LASTEXITCODE
    if ($compileExitCode -eq 0) {
        Write-Output "Compiled successfully: $sourcePath"
    }
    exit $compileExitCode
}
finally {
    [Console]::OutputEncoding = $previousEncoding
    if (Test-Path -LiteralPath $assemblyPath) {
        Remove-Item -LiteralPath $assemblyPath
    }
}
