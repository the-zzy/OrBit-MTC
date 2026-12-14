#requires -Version 5.1
<#
ObjectScript 本地编译校验 / 发布 SQL 生成工具。

背景：客户端编译报错只出现在客户端，本地看不到；旧脚本 compile_object_script.ps1
默认客户端目录指向不存在的 'OrBit Systems Inc/OrBit-Browser Pro'，也没有引用
Infragistics 程序集，静态事务对象只要用了 UltraGrid 就编不过。

用法：
  # 1. 编译校验（只看能不能编过，不写库）
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/object_script_tool.ps1 `
      -Action check -Source tasks/jiban-mes-prod/dev/duty-schedule/ObjectScript.cs

  # 2. 生成入库 SQL（ObjectScript 原样写入，不转义单引号）
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/object_script_tool.ps1 `
      -Action sql -Source tasks/jiban-mes-prod/dev/duty-schedule/ObjectScript.cs `
      -ObjectName DutySchedule -OutFile tasks/jiban-mes-prod/dev/duty-schedule/ObjectScript.apply.sql

  # 3. 校验 + 生成，一步做完
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/object_script_tool.ps1 `
      -Action all -Source <cs> -ObjectName <对象名> -OutFile <sql>

客户端目录自动探测顺序：
  -ClientDir 参数 -> ORBIT_CLIENT_DIR 环境变量 -> 常见安装目录 -> 报错
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('check', 'sql', 'all')]
    [string]$Action,

    [Parameter(Mandatory)]
    [string]$Source,

    [string]$ObjectName = '',
    [string]$OutFile = '',
    [string]$ClientDir = ''
)

$ErrorActionPreference = 'Stop'
$sourcePath = (Get-Item -LiteralPath $Source).FullName

# ------------------------------------------------------------------
# 找客户端目录
# ------------------------------------------------------------------
function Find-ClientDir {
    param([string]$Explicit)

    if ($Explicit) {
        if (-not (Test-Path -LiteralPath $Explicit)) { throw "客户端目录不存在: $Explicit" }
        return (Get-Item -LiteralPath $Explicit).FullName
    }

    $envDir = $env:ORBIT_CLIENT_DIR
    if ($envDir -and (Test-Path -LiteralPath $envDir)) {
        return (Get-Item -LiteralPath $envDir).FullName
    }

    $candidates = @(
        'C:\OrBit Systems MOM\OrBit-Browser+',
        'C:\Program Files (x86)\OrBit Systems Inc\OrBit-Browser Pro',
        'C:\Program Files\OrBit Systems Inc\OrBit-Browser Pro'
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $c 'OrBitScript.dll')) {
            return $c
        }
    }

    throw ('找不到客户端目录（含 OrBitScript.dll）。用 -ClientDir 指定，或设环境变量 ORBIT_CLIENT_DIR。' +
           '已查目录: ' + ($candidates -join '; '))
}

$clientPath = Find-ClientDir -Explicit $ClientDir

# ------------------------------------------------------------------
# 引用程序集：平台 DLL + Infragistics（用了 UltraGrid 就必须）
# ------------------------------------------------------------------
$references = @(
    'System.dll', 'System.Core.dll', 'System.Data.dll',
    'System.Windows.Forms.dll', 'System.Xml.dll', 'Microsoft.CSharp.dll'
)

function Add-Reference {
    param([string]$FileName)
    $path = Join-Path $clientPath $FileName
    if (Test-Path -LiteralPath $path) {
        $script:references += (Get-Item -LiteralPath $path).FullName
        return $true
    }
    return $false
}

if (-not (Add-Reference 'OrBitScript.dll')) {
    throw "客户端目录缺少 OrBitScript.dll: $clientPath"
}

# Infragistics 16.2：UltraGrid 在 Win.UltraWinGrid 里，基础类型在 Win / Shared 里
foreach ($dll in @(
    'Infragistics4.Win.UltraWinGrid.v16.2.dll',
    'Infragistics4.Win.UltraWinEditors.v16.2.dll',
    'Infragistics4.Win.v16.2.dll',
    'Infragistics4.Shared.v16.2.dll'
)) {
    [void](Add-Reference $dll)
}

# ------------------------------------------------------------------
# 编译
# ------------------------------------------------------------------
function Invoke-Compile {
    param([string]$SrcPath)

    $compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
    if (-not (Test-Path -LiteralPath $compiler)) {
        throw "找不到 .NET Framework 编译器: $compiler"
    }

    $assemblyPath = Join-Path ([IO.Path]::GetTempPath()) "OrBitObjectScript-$([Guid]::NewGuid()).dll"
    $previousEncoding = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [Text.Encoding]::UTF8
        $compilerArgs = @('/nologo', '/target:library', '/codepage:65001', '/utf8output', "/out:$assemblyPath")
        $compilerArgs += $references | ForEach-Object { "/reference:$_" }
        # csc stdout 必须吃掉，否则混进函数返回值把退出码污染成输出数组
        & $compiler @compilerArgs $SrcPath 2>&1 | ForEach-Object { Write-Host $_ }
        $code = $LASTEXITCODE
    }
    finally {
        [Console]::OutputEncoding = $previousEncoding
        if (Test-Path -LiteralPath $assemblyPath) {
            Remove-Item -LiteralPath $assemblyPath -Force
        }
    }
    return $code
}

Write-Host "客户端目录: $clientPath"
Write-Host "源码: $sourcePath"

$exitCode = Invoke-Compile -SrcPath $sourcePath
if ($exitCode -ne 0) {
    Write-Error "编译失败（退出码 $exitCode），不要发布到正式库"
    exit $exitCode
}
Write-Host "编译通过"

# ------------------------------------------------------------------
# 生成入库 SQL
# ------------------------------------------------------------------
if ($Action -eq 'check') { exit 0 }

if (-not $ObjectName) { throw '生成 SQL 需要 -ObjectName（事务对象名）' }

$src = [IO.File]::ReadAllText($sourcePath, [Text.Encoding]::UTF8)

# 客户端按 Windows 换行解析脚本，LF-only 会让脚本静默不执行（2026-12-14 实证：
# 库里所有既有 ObjectScript 都是 CRLF，我们的 LF 版脚本一行日志都打不出来）。
# 统一规范成 CRLF 再入库。
$src = $src.Replace("`r`n", "`n").Replace("`n", "`r`n")

# 客户端不转义单引号；我们这里也不转义，转义一次就会变成 '' 传到客户端，
# 客户端 C# 编译器报 CS1011「空字符」。
# 源码里不能出现单引号（字符字面量一律用 (char) 数字代替）。
if ($src.Contains("'")) {
    Write-Error "源码含单引号，不能直接嵌进 N'...' 字面量（客户端会报 CS1011）。字符字面量请改用 (char) 数字。"
    exit 1
}

$outPath = if ($OutFile) { $OutFile } else { Join-Path (Split-Path $sourcePath -Parent) 'ObjectScript.apply.sql' }
$outFull = if ([IO.Path]::IsPathRooted($outPath)) { $outPath } else { Join-Path (Get-Location) $outPath }

$sql = @"
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName NVARCHAR(200) = N'$ObjectName';
DECLARE @Script NVARCHAR(MAX) = N'$src';

IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = @ObjectName)
BEGIN
    RAISERROR(N'找不到事务对象 %s，未写入脚本', 16, 1, @ObjectName);
    RETURN;
END;

UPDATE dbo.MESTxnObject
SET    ObjectScript = @Script
WHERE  MESTxnObjectName = @ObjectName;

SELECT RTRIM(MESTxnObjectName) AS ObjectName,
       LEN(ISNULL(ObjectScript, N'')) AS ScriptLen
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjectName;
GO
"@

[IO.File]::WriteAllText($outFull, $sql, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "SQL 已生成: $outFull （脚本字符数 $($src.Length)）"
exit 0
