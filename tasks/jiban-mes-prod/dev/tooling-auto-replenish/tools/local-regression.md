# 本地回归：怎么在开发机上把 Excel 解析逻辑跑起来

> 目的：客户端脚本（`ObjectScript.v2.cs`）不必等现场才验证 —— 在本机用
> **真文件 + 真客户端 DLL** 编译并跑一遍，能复现「Excel 里没找到日期行」这类问题。

## 0. 环境（本机已具备）

| 组件 | 位置 / 状态 |
|---|---|
| C# 编译器 | `%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe`（C# 5） |
| 客户端 DLL | `C:\OrBit Systems MOM\OrBit-Browser+\`（`OrBitScript.dll` 等） |
| Excel 读取引擎 | `Microsoft.ACE.OLEDB.12.0`（本机 16.0 / Jet 未装，脚本里三种 provider 会依次尝试） |
| 测试文件 | `inbox/DIP-2车间生产计划表2026-11-09.xlsx`（PMC 原件） |

## 1. 把 v2 源码编成库

```bash
CSC="$WINDIR/Microsoft.NET/Framework/v4.0.30319/csc.exe"
"$CSC" -nologo -target:library -codepage:65001 -utf8output \
  "-out:E:\OrBitMES\var\test_tooling\OrBitTooling.dll" \
  -r:System.dll -r:System.Core.dll -r:System.Data.dll -r:System.Windows.Forms.dll \
  "-r:C:\OrBit Systems MOM\OrBit-Browser+\OrBitScript.dll" \
  "E:\OrBitMES\tasks\jiban-mes-prod\dev\tooling-auto-replenish\ObjectScript.v2.cs"
```

> Git Bash 会把 `/r:` 之类的参数当成路径改写，**一律用 `-` 前缀 + Windows 绝对路径**。

## 2. 跑「sheet 探测 + 定位」

```bash
"$CSC" -nologo -target:exe -codepage:65001 -utf8output \
  "-out:E:\OrBitMES\var\test_tooling\harness.exe" -r:System.Data.dll \
  "E:\OrBitMES\tasks\jiban-mes-prod\dev\tooling-auto-replenish\tools\harness_sheet_probe.cs"

./var/test_tooling/harness.exe "E:\OrBitMES\var\test_tooling\dip2.xlsx" \
                                 "E:\OrBitMES\var\test_tooling\OrBitTooling.dll"
```

输出三段：ACE schema 的 `TABLE_NAME` 原样、每个 sheet 的表头行/日期行/日期列、最终选中的 sheet。

## 3. 跑「完整解析行数」回归

```bash
"$CSC" -nologo -target:exe -codepage:65001 -utf8output \
  "-out:E:\OrBitMES\var\test_tooling\h3.exe" -r:System.Data.dll \
  "E:\OrBitMES\tasks\jiban-mes-prod\dev\tooling-auto-replenish\tools\h3_parse_check.cs"

./var/test_tooling/h3.exe "E:\OrBitMES\var\test_tooling\dip2.xlsx" \
                          "E:\OrBitMES\var\test_tooling\OrBitTooling.dll"
```

判定口径：**解析出计划行数必须等于正式库 `DIPPlan` 的行数**（当前 1578）。

## 4. 2026-12-08 实测结果（v2.1 / v2.2）

```
=== 1. ACE schema TABLE_NAME 原样 ===
   [Sheet5$]  [已完工$]  [已完工$_xlnm#_FilterDatabase]  [正表$]  [正表$_xlnm#_FilterDatabase]

=== 2. 逐个 sheet ===
   [正表$]  rows=2554 cols=65  headerRow=5  dateRow=3  dateCols=40
            range=2026-11-09 ~ 2026-12-18

=== 3. 最终选中 ===
   [正表$]（r1=深圳市兆驰股份有限公司）

=== 完整解析 ===
   表头行=5  品号列=5  线别列=6  工单号列=7  机型列=10
   批次号(制表日期)=2026-11-09  日期行=3  日期列数=40
   解析出计划行数 = 1578   ← 与正式库 DIPPlan 1578 行一致 ✅
```

## 5. 两个坑（这次真踩到了）

1. **ACE 的 `TABLE_NAME` 对 xlsx 返回带 `$` 的整表名**（`正表$`），
   带 `_xlnm#` 的是 Excel 自动筛选命名区域。
   旧代码把带 `$` 的跳过 → 只剩命名区域 → **读到的只是自动筛选范围（表头行往下），
   表头上面的日期行/星期行根本不在里面** → 必然报「没找到日期行」。
   正确做法：`SELECT * FROM [正表$]` 读整表。
2. **日期格式单元格被 ACE 读成短日期文本**（`11/9`，无年份），不是序列号。
   识别日期必须同时支持：序列号 / `DateTime` / 带年份的日期文本 / **无年份的 `M/D`（用制表日期补年）**。
