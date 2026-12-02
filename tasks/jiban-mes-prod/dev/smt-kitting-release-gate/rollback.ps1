<#
.SYNOPSIS
    SMT 套料检查放行门禁 —— 回滚

.DESCRIPTION
    按功能回滚已部署的对象。
    Gate 回滚用 proc/*.rollback.sql（改造前的原始定义），把两个上料过程还原。

.EXAMPLE
    # 只回滚门禁（把两个上料过程还原成改造前）
    powershell -NoProfile -ExecutionPolicy Bypass -File rollback.ps1 -Env jiban-mes-test -Feature Gate

.EXAMPLE
    # 演练，不落库
    powershell -NoProfile -ExecutionPolicy Bypass -File rollback.ps1 -Env jiban-mes-prod -Feature Gate -DryRun
#>
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('jiban-mes-test', 'jiban-mes-prod')]
    [string]$Env,

    [ValidateSet('Gate', 'Plugin', 'All')]
    [string]$Feature = 'Gate',

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$base = $PSScriptRoot
$repo = Split-Path (Split-Path (Split-Path (Split-Path $base -Parent) -Parent) -Parent) -Parent
$runner = Join-Path $repo 'scripts/proc_sql.ps1'

if (-not (Test-Path $runner)) { throw "runner not found: $runner" }

$all = @(
    # 只回滚换料（上门禁的那半边）。上料那份 2026-11-27 已撤销，不再发布。
    @{ Feature = 'Gate';   Name = 'proc/PDA_SMTCheckMLotInput2.rollback.sql'; File = 'proc/PDA_SMTCheckMLotInput2.rollback.sql' },
    # 回滚新插件 SMTK + 撤销核对页面（核对页签放回旧组）
    @{ Feature = 'Plugin'; Name = 'config/Plugin.rollback.sql';             File = 'config/Plugin.rollback.sql' }
)

$steps = if ($Feature -eq 'All') { $all } else { @($all | Where-Object { $_.Feature -eq $Feature }) }
if ($steps.Count -eq 0) { throw "没有可回滚的步骤：$Feature" }

Write-Host "=== rollback SMT kitting gate -> $Env (feature=$Feature, dryRun=$($DryRun.IsPresent))"

foreach ($step in $steps) {
    $path = Join-Path $base $step.File
    if (-not (Test-Path $path)) { throw "missing file: $path" }
    Write-Host "--- $($step.Name)"
    $runnerArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $runner,
                    '-Env', $Env, '-Action', 'put', '-File', $path)
    if ($DryRun) { $runnerArgs += '-DryRun' }
    & powershell @runnerArgs
    if ($LASTEXITCODE -ne 0) { throw "step failed: $($step.Name)" }
}

Write-Host "=== done"
Write-Host "提示：门禁已从两个上料过程移除；表、过程、界面配置仍在（重装用 deploy.ps1）"
