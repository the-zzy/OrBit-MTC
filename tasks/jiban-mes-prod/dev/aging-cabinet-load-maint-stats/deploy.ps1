#requires -Version 5.1
<#
 ACLWB 老化柜负载维保统计 —— 一键发布

 用法：
   # 1) 空跑（全部事务回滚，只验证脚本能过）
   powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod -DryRun
   # 2) 实跑
   powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod
   # 3) 只跑前四步（不动菜单）
   powershell -NoProfile -ExecutionPolicy Bypass -File deploy.ps1 -Env jiban-mes-prod -SkipMenu

 步骤：按目标库实时算 ID -> 表 -> 过程 -> 元对象 -> 文案 -> 菜单
 顺序不能反：按钮要挂过程，菜单要挂插件。
 #>
param(
    [string]$Env = 'jiban-mes-prod',
    [switch]$DryRun,
    [switch]$SkipMenu
)

$ErrorActionPreference = 'Stop'

$here = $PSScriptRoot
$repo = Split-Path (Split-Path (Split-Path (Split-Path $here -Parent) -Parent) -Parent) -Parent

$genDir = Join-Path $here 'config'
$genOut = Join-Path $genDir 'generated'
$python = Join-Path $repo '.venv/Scripts/python.exe'
$procSql = Join-Path $repo 'scripts/proc_sql.ps1'

if (-not (Test-Path $python)) { throw "找不到 Python: $python" }
if (-not (Test-Path $procSql)) { throw "找不到 proc_sql.ps1: $procSql" }
if (-not (Test-Path (Join-Path $repo "db/catalog/$Env"))) { throw "没有该环境的配置: $Env" }

New-Item -ItemType Directory -Path $genOut -Force | Out-Null

Write-Output "=== 1/2 按 $Env 实时计算 ID ==="
& $python -I (Join-Path $genDir 'gen_config.py') $Env `
    (Join-Path $genDir 'AgingCabinetLoadMaintStats.insert.sql.tpl') (Join-Path $genOut "$Env.metadata.sql") `
    (Join-Path $genDir 'AgingCabinetLoadMaintStats.text.sql.tpl') (Join-Path $genOut "$Env.text.sql") `
    (Join-Path $genDir 'menu.sql.tpl') (Join-Path $genOut "$Env.menu.sql")
if ($LASTEXITCODE -ne 0) { throw 'gen_config.py 执行失败' }

$steps = @(
    @{ Name = '表';     File = (Join-Path $here 'AgingCabinetLoadMaintLog_MTable.sql') },
    @{ Name = '过程';   File = (Join-Path $here 'proc/Query_AgingCabinetLoadMaintStatsDoMethod.sql') },
    @{ Name = '元对象'; File = (Join-Path $genOut "$Env.metadata.sql") },
    @{ Name = '文案';   File = (Join-Path $genOut "$Env.text.sql") }
)
if ($WithMenu) {
    $steps += @{ Name = '菜单'; File = (Join-Path $genOut "$Env.menu.sql") }
}

$mode = '正式提交'
if ($DryRun) { $mode = 'DryRun：全部回滚' }
Write-Output "=== 2/2 执行发布脚本（$mode）==="

foreach ($step in $steps) {
    if (-not (Test-Path $step.File)) { throw "脚本不存在: $($step.File)" }
    Write-Output ("--- {0}：{1}" -f $step.Name, (Split-Path $step.File -Leaf))
    $callArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $procSql,
                  '-Env', $Env, '-Action', 'put', '-File', $step.File)
    if ($DryRun) { $callArgs += '-DryRun' }
    & powershell @callArgs
    if ($LASTEXITCODE -ne 0) { throw ("{0} 执行失败，后面的步骤已停止" -f $step.Name) }
}

Write-Output '=== 发布完成 ==='
Write-Output ("回读判据（库 {0}）：" -f $Env)
Write-Output @"
SELECT PluginCommand, PluginName, MetadataId FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'ACLWB';
SELECT MetadataName, ObjectId FROM dbo.SysMetadata WITH(NOLOCK) WHERE MetadataName = N'AgingCabinetLoadMaintStats';
SELECT FieldGroupName FROM dbo.SysMetadataFieldGroup WITH(NOLOCK) WHERE MetadataId = (SELECT MetadataId FROM dbo.SysMetadata WITH(NOLOCK) WHERE MetadataName = N'AgingCabinetLoadMaintStats');
SELECT FieldName, DataType FROM dbo.SysMetadataQuery WITH(NOLOCK) WHERE MetadataFieldGroupId = (SELECT MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WITH(NOLOCK) WHERE FieldGroupName = N'AgingCabinetLoadMaintStats Default Group');
SELECT MethodName, SQLDoMethod FROM dbo.SysMetadataMethod WITH(NOLOCK) WHERE MetadataFieldGroupId = (SELECT MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WITH(NOLOCK) WHERE FieldGroupName = N'AgingCabinetLoadMaintStats Default Group');
SELECT COUNT(*) AS MenuRows FROM dbo.SysMenu WITH(NOLOCK) WHERE PlugInId = (SELECT PluginId FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'ACLWB');
"@

if ($WithMenu) {
    Write-Output '提醒：菜单的 AccessList（可见权限）脚本造不出，需在客户端「插件管理」补权限后重新登入。'
}
else {
    Write-Output '本次不挂菜单（SysMenu）：客户端从「插件」列表打开该功能；要挂菜单加 -WithMenu。'
}
