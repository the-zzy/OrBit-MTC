param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('jiban-mes-test', 'jiban-mes-prod')]
    [string]$Env,

    [switch]$WithGate,

    [switch]$WithReport,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$base = $PSScriptRoot
$repo = Split-Path (Split-Path (Split-Path (Split-Path $base -Parent) -Parent) -Parent) -Parent
$runner = Join-Path $repo 'scripts/proc_sql.ps1'

if (-not (Test-Path $runner)) { throw "runner not found: $runner" }

$steps = @(
    @{ Name = 'ddl/SMTKittingRelease_MTable.sql';       File = 'ddl/SMTKittingRelease_MTable.sql' },
    @{ Name = 'ddl/SMTKittingReleaseItem_MTable.sql';   File = 'ddl/SMTKittingReleaseItem_MTable.sql' },
    @{ Name = 'ddl/SMTKittingReleaseLog_MTable.sql';    File = 'ddl/SMTKittingReleaseLog_MTable.sql' },
    @{ Name = 'config/SysObject_Register.sql';          File = 'config/SysObject_Register.sql' },
    @{ Name = 'config/SysParameter.insert.sql';         File = 'config/SysParameter.insert.sql' },
    @{ Name = 'proc/PDA_SMTKittingShiftPushDoMethod.sql'; File = 'proc/PDA_SMTKittingShiftPushDoMethod.sql' },
    @{ Name = 'proc/PDA_SMTKittingAudit.sql';           File = 'proc/PDA_SMTKittingAudit.sql' },
    @{ Name = 'proc/PDA_SMTKittingAbnormalListDoMethod.sql'; File = 'proc/PDA_SMTKittingAbnormalListDoMethod.sql' },
    @{ Name = 'proc/PDA_SMTKittingGateCheck.sql';       File = 'proc/PDA_SMTKittingGateCheck.sql' }
)

if ($WithGate) {
    $steps += @(
        @{ Name = 'proc/patched/PDA_SMTCheckMLotInput.sql';  File = 'proc/patched/PDA_SMTCheckMLotInput.sql' },
        @{ Name = 'proc/patched/PDA_SMTCheckMLotInput2.sql'; File = 'proc/patched/PDA_SMTCheckMLotInput2.sql' }
    )
}

if ($WithReport) {
    $steps += @(
        @{ Name = 'proc/PDA_SMTKittingLogQueryDoMethod.sql';         File = 'proc/PDA_SMTKittingLogQueryDoMethod.sql' },
        @{ Name = 'proc/PDA_SMTKittingOpenNGQueryDoMethod.sql';       File = 'proc/PDA_SMTKittingOpenNGQueryDoMethod.sql' },
        @{ Name = 'proc/PDA_SMTKittingShiftSummaryQueryDoMethod.sql'; File = 'proc/PDA_SMTKittingShiftSummaryQueryDoMethod.sql' },
        @{ Name = 'config/SysParameter.Push.insert.sql';              File = 'config/SysParameter.Push.insert.sql' }
    )
}

Write-Host "=== deploy SMT kitting release gate -> $Env (gate=$($WithGate.IsPresent), report=$($WithReport.IsPresent), dryRun=$($DryRun.IsPresent))"

# 界面配置：ID 必须按目标库实时计算（两个库的计数器不同，硬编码会撞号）
$gen = Join-Path $base 'config/gen_config.py'
$python = Join-Path $repo '.venv/Scripts/python.exe'

if (-not (Test-Path $gen)) { throw "generator not found: $gen" }

# 1) 移动事务挂载
Write-Host '--- generate interface config ids'
$tpl = Join-Path $base 'config/MobileObject.insert.sql.tpl'
$genOut = Join-Path $base "config/generated/$Env.MobileObject.insert.sql"
& $python -I $gen $Env $tpl $genOut
if ($LASTEXITCODE -ne 0) { throw 'generate interface config failed' }
$steps += @{ Name = "config/generated/$Env.MobileObject.insert.sql"; File = "config/generated/$Env.MobileObject.insert.sql" }

# 2) 报表元对象（查询元对象 + 三个页签 + 按钮）
if ($WithReport) {
    Write-Host '--- generate report metadata ids'
    $tpl2 = Join-Path $base 'config/ReportMetadata.insert.sql.tpl'
    $genOut2 = Join-Path $base "config/generated/$Env.ReportMetadata.insert.sql"
    & $python -I $gen $Env $tpl2 $genOut2
    if ($LASTEXITCODE -ne 0) { throw 'generate report metadata failed' }
    $steps += @{ Name = "config/generated/$Env.ReportMetadata.insert.sql"; File = "config/generated/$Env.ReportMetadata.insert.sql" }
}

foreach ($step in $steps) {
    $path = Join-Path $base $step.File
    if (-not (Test-Path $path)) { throw "missing file: $path" }
    Write-Host "--- $($step.Name)"
    $args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $runner, '-Env', $Env, '-Action', 'put', '-File', $path)
    if ($DryRun) { $args += '-DryRun' }
    & powershell @args
    if ($LASTEXITCODE -ne 0) { throw "step failed: $($step.Name)" }
}

Write-Host "=== done"
