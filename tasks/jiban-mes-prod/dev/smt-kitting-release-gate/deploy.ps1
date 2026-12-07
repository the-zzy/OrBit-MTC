<#
.SYNOPSIS
    SMT 套料检查放行门禁 —— 一键部署（按功能分）

.DESCRIPTION
    按功能分组部署到指定库。每个功能可单独装，也可一次全装（-All）。
    功能之间有依赖：装上层功能会自动补装下层依赖。

    功能分组：
      Table   3 张业务表 + 元对象登记
      Core    5 个新过程 + 门禁配置项（含推送过程，核对过程会调它）
      Gate    改造 2 个上料过程（插入门禁块）—— 改的是在线过程，最敏感
      UI      移动事务对象 + PDA/PC 两处挂载（ID 按目标库实时生成）
      Plugin  新插件 SMTK + 撤销核对页面（移动事务 SMTKittingCancel）
      Report  3 个报表取数过程 + 查询元对象（3 个页签）
      Push    推送配置项（群机器人 Key 等）

.EXAMPLE
    # 测试库全装 + 装完自检
    powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -All -Verify

.EXAMPLE
    # 生成正式库待审清单，仅准备实际 SQL 文件
    powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod -All -Prepare

.EXAMPLE
    # 只装界面挂载（自动补装 Core 和 Table）
    powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -Feature UI

.EXAMPLE
    # 列出各功能包含哪些步骤，不执行
    powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-test -List
#>
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('jiban-mes-test', 'jiban-mes-prod')]
    [string]$Env,

    [ValidateSet('Table', 'Core', 'Gate', 'UI', 'Plugin', 'Report', 'All')]
    [string[]]$Feature = @(),

    [switch]$All,

    [switch]$Verify,

    [switch]$List,

    [switch]$Prepare,

    [string]$ReviewManifest,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$base = $PSScriptRoot
$repo = Split-Path (Split-Path (Split-Path (Split-Path $base -Parent) -Parent) -Parent) -Parent
$runner = Join-Path $repo 'scripts/proc_sql.ps1'
$python = Join-Path $repo '.venv/Scripts/python.exe'

if (-not (Test-Path $runner)) { throw "runner not found: $runner" }

# ------------------------------------------------------------------
# 功能定义：每个功能一组步骤 + 依赖的功能
# 步骤用 'literal:<路径>' 或 'generated:<tpl>:<输出名>' 表示
# ------------------------------------------------------------------
$features = [ordered]@{
    Table = @{
        DependsOn = @()
        Steps = @(
            'literal:ddl/SMTKittingRelease_MTable.sql',
            'literal:ddl/SMTKittingReleaseItem_MTable.sql',
            'literal:ddl/SMTKittingReleaseLog_MTable.sql',
            'literal:config/SysObject_Register.sql'
        )
    }
    Core = @{
        DependsOn = @('Table')
        Steps = @(
            'literal:config/SysParameter.insert.sql',
            'literal:proc/PDA_SMTKittingAudit.sql',
            'literal:proc/PDA_SMTKittingAbnormalListDoMethod.sql',
            'literal:proc/PDA_SMTKittingGateCheck.sql',
            'literal:proc/PDA_SMTKittingShiftPushDoMethod.sql'
        )
    }
    # Gate = **换料**放行门禁（2026-11-27 口径澄清后保留）。
    #   卡的是：核对有异常时，正常站位不许再"正常换正常"，必须先处理异常站位；
    #   异常站位放行（修复通道）。
    #   ⚠️ 上料那份（proc/patched/PDA_SMTCheckMLotInput.sql）**已撤销，不要发布**：
    #     上料那一刻还没有核对状态 → 永远走"未纳管"放行，方向还是反的。
    #   ⚠️ 正式库发布前必须先补影子模式（SMTKittingGateShadowMode 现在没有过程读它），
    #     否则一装就是硬拦。
    Gate = @{
        DependsOn = @('Core')
        Steps = @(
            'literal:proc/patched/PDA_SMTCheckMLotInput2.sql'
        )
    }
    UI = @{
        DependsOn = @('Core')
        Steps = @(
            'generated:config/MobileObject.insert.sql.tpl:config/generated/$Env.MobileObject.insert.sql'
        )
    }
    # Plugin = 新插件 SMTK（普通插件）+ 撤销核对页面（移动事务 SMTKittingCancel）
    #   依赖 UI：核对页签要从旧组「上料缺漏查询PDA」迁到新组 '[MOBILETXN:SMT套料核对]'。
    #   OrDroid 插件由脚本调平台过程 CreateOrDriodPluginDoMethod 生成（与客户端按钮同一条路径）。
    Plugin = @{
        DependsOn = @('Core', 'UI')
        Steps = @(
            'literal:proc/PDA_SMTKittingCancel.sql',
            'generated:config/Plugin.insert.sql.tpl:config/generated/$Env.Plugin.insert.sql',
            'generated:config/MoveKittingToABNOR.insert.sql.tpl:config/generated/$Env.MoveKittingToABNOR.insert.sql'
        )
    }
    # Report = 3 个报表取数过程 + 查询元对象（插件 SKRP「SMT套料检查报表」）
    #   元对象 SMTKittingAuditReport，3 个页签：核对流水 / 未闭环NG / 按班汇总（含「按班推送」按钮）。
    #   菜单挂载单独用 config/ReportMenu.insert.sql.tpl（目标用户组待定，不在 -All 里自动跑）。
    Report = @{
        DependsOn = @('Table')
        Steps = @(
            'literal:proc/PDA_SMTKittingLogQueryDoMethod.sql',
            'literal:proc/PDA_SMTKittingOpenNGQueryDoMethod.sql',
            'literal:proc/PDA_SMTKittingShiftSummaryQueryDoMethod.sql',
            'literal:proc/Query_SMTKittingAuditDoMethod.sql',
            'literal:config/Report_MigrateSingleGroup.sql',
            'generated:config/ReportMetadata.insert.sql.tpl:config/generated/$Env.ReportMetadata.insert.sql',
            'generated:config/ReportMenu.insert.sql.tpl:config/generated/$Env.ReportMenu.insert.sql',
            'generated:config/ReportInQUMR.insert.sql.tpl:config/generated/$Env.ReportInQUMR.insert.sql'
        )
    }
    # Push = 企微推送 —— 2026-12-03 客户决定**不做**，功能分组已撤（配置与过程留在库里不动）
}

# ------------------------------------------------------------------
# -List：只列，不执行
# ------------------------------------------------------------------
if ($List) {
    Write-Host "=== 功能清单（Env=$Env）"
    foreach ($key in $features.Keys) {
        $f = $features[$key]
        $dep = if ($f.DependsOn.Count) { $f.DependsOn -join ',' } else { '-' }
        Write-Host ""
        Write-Host "[$key]  依赖: $dep"
        foreach ($s in $f.Steps) {
            $shown = if ($s.StartsWith('generated:')) { ($s -split ':')[2] } else { ($s -split ':', 2)[1] }
            Write-Host ("    - " + ($shown -replace '\$Env', $Env))
        }
    }
    Write-Host ""
    Write-Host "执行顺序（依赖在前）: Table -> Core -> Gate/UI/Plugin/Report"
    exit 0
}

# ------------------------------------------------------------------
# 选定功能 + 依赖闭包
# ------------------------------------------------------------------
if ($All) {
    $selected = @($features.Keys)
}
elseif ($Feature.Count -gt 0) {
    $selected = @($Feature)
}
else {
    throw '指定 -Feature <Table|Core|Gate|UI|Plugin|Report|All> 或 -All'
}

# 展开依赖
$resolved = New-Object System.Collections.Generic.List[string]
function Add-Feature([string]$name) {
    if ($resolved.Contains($name)) { return }
    foreach ($d in $features[$name].DependsOn) { Add-Feature $d }
    $resolved.Add($name)
}
foreach ($s in $selected) { Add-Feature $s }

# ------------------------------------------------------------------
# 按依赖顺序展开成实际步骤
# ------------------------------------------------------------------
$steps = New-Object System.Collections.Generic.List[object]
foreach ($name in $resolved) {
    foreach ($s in $features[$name].Steps) {
        $isGen = $s.StartsWith('generated:')
        $file = if ($isGen) { ($s -split ':')[2] -replace '\$Env', $Env } else { ($s -split ':', 2)[1] }
        $steps.Add(@{ Feature = $name; File = $file; Generated = $isGen; Spec = $s })
    }
}

Write-Host "=== deploy SMT kitting release gate -> $Env"
Write-Host "    功能: $($resolved -join ' -> ')"
Write-Host "    步骤数: $($steps.Count)    dryRun: $($DryRun.IsPresent)"

# ------------------------------------------------------------------
# 先把所有 generated 步骤算出来（ID 必须按目标库实时算，两库计数器不同）
# ⚠️ 所有模板**一次调用** gen_config：多个模板共用一套计数器，
#    否则各算各的会算出同一个 ID（SysParameter / SysText / MobileObject 都可能撞车）。
# ------------------------------------------------------------------
$genSpecs = @()
foreach ($step in $steps) {
    if (-not $step.Generated) { continue }
    $parts = $step.Spec -split ':'
    $tpl = Join-Path $base $parts[1]
    $out = Join-Path $base ($parts[2] -replace '\$Env', $Env)
    $genSpecs += $tpl
    $genSpecs += $out
    Write-Host "--- generate [$($step.Feature)] $($parts[1])"
}
if ($Prepare -and $ReviewManifest) { throw 'Choose Prepare or ReviewManifest.' }
if ($Env -eq 'jiban-mes-prod' -and -not $Prepare -and -not $ReviewManifest) {
    throw 'Production requires a review manifest. Run -Prepare first.'
}
if ($genSpecs.Count -gt 0 -and -not $ReviewManifest) {
    & $python -I -X utf8 (Join-Path $base 'config/gen_config.py') $Env @genSpecs | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "generate failed" }
}

$files = @(
    foreach ($step in $steps) {
        $path = Join-Path $base $step.File
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "missing file: $path" }
        [pscustomobject]@{ file = $step.File; sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash }
    }
)
if ($Prepare) {
    [pscustomobject]@{ environment = $Env; status = 'incomplete'; files = $files } | ConvertTo-Json -Depth 4
    exit 0
}
if ($ReviewManifest) {
    $review = Get-Content -LiteralPath $ReviewManifest -Encoding UTF8 -Raw | ConvertFrom-Json
    if ($review.environment -cne $Env -or $review.status -cne 'passed' -or
        $review.model -cne 'gpt-6.2-sol' -or -not $review.evidence -or
        @($review.files).Count -ne $files.Count) {
        throw 'Review manifest must match the target, model, passed status, evidence and step count.'
    }
    for ($i = 0; $i -lt $files.Count; $i++) {
        if ($review.files[$i].file -cne $files[$i].file -or $review.files[$i].sha256 -ne $files[$i].sha256) {
            throw "Review manifest mismatch at step $($i + 1): $($files[$i].file)"
        }
    }
}

# ------------------------------------------------------------------
# 逐步执行
# ------------------------------------------------------------------
$snapshot = Join-Path ([System.IO.Path]::GetTempPath()) ("orbit-smt-" + [guid]::NewGuid())
try {
    New-Item -ItemType Directory -Path $snapshot | Out-Null
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $path = Join-Path $snapshot "$i.sql"
        Copy-Item -LiteralPath (Join-Path $base $steps[$i].File) -Destination $path
        if ((Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash -ne $files[$i].sha256) {
            throw "SQL changed while preparing execution: $($steps[$i].File)"
        }
    }
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $step = $steps[$i]
        Write-Host "--- [$($step.Feature)] $($step.File) SHA256=$($files[$i].sha256)"
        $runnerArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $runner,
                        '-Env', $Env, '-Action', 'put', '-File', (Join-Path $snapshot "$i.sql"))
        if ($DryRun) { $runnerArgs += '-DryRun' }
        & powershell @runnerArgs
        if ($LASTEXITCODE -ne 0) { throw "step failed: $($step.File)" }
    }
}
finally {
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $path = Join-Path $snapshot "$i.sql"
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
    }
    if (Test-Path -LiteralPath $snapshot) { Remove-Item -LiteralPath $snapshot }
}

# ------------------------------------------------------------------
# -Verify：装完自检
# ------------------------------------------------------------------
if ($Verify) {
    Write-Host "--- verify"
    & $python -I -X utf8 (Join-Path $base 'config/verify.py') $Env ($resolved -join ',')
    if ($LASTEXITCODE -ne 0) { throw 'verify failed' }
}

Write-Host "=== done"
