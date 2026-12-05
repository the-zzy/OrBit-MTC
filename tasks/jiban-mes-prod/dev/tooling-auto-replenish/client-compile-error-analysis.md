# 客户端脚本编译报错 —— 原因定位与解决方案（2026-12-04）

## 一、现象

客户端打开插件页（`PLUG` 插件管理）时，底部日志报：

```
ToolingPrepCheck:3 Errors:
  r/nLine: 0 - 未能找到元数据文件 "OrBitScript.dll"
  r/nLine: 0 - 未能找到元数据文件 "NETRONIC.XGantt.dll"
  r/nLine: 0 - 未能找到元数据文件 "Microsoft.Office.Interop.Excel.dll"
```

这是 .NET 编译器的 **CS0006**（Metadata file could not be found）。**其它带脚本的功能也报同样错** → 与本功能代码无关。

## 二、已排除的原因

| 怀疑 | 实测 | 结论 |
|---|---|---|
| 脚本自身有编译错误 | 用**真实客户端目录** `C:\OrBit Systems MOM\OrBit-Browser+\` 编译同一脚本 → **exit 0** | ❌ 排除 |
| 客户端缺这三个 dll | 客户端 exe 目录 222 个 dll，三个**全都在** | ❌ 排除 |
| 我的脚本引入了 NETRONIC.XGantt | 基板库全部带脚本的对象**没有一个**引用它；脚本里也没有 | ❌ 排除 |
| `ScriptImportDll` 相对名解析 | 已改成绝对路径 `C:\OrBit Systems MOM\OrBit-Browser+\Microsoft.Office.Interop.Excel.dll` | 仍报 |
| 客户端目录选错 | 之前编译用的是 `C:\Program Files (x86)\OrBit Systems Inc\OrBit-Browser Pro`（另一个副本），真实运行的是 `C:\OrBit Systems MOM\OrBit-Browser+\` | 已纠正 |

## 三、原因判断

**客户端编译脚本时查找 dll 的目录 ≠ 客户端 exe 目录。**

三个 dll 都在 exe 目录，客户端却找不到 → 客户端按**当前工作目录**（或某个插件目录）解析引用，而不是 exe 目录。客户端从快捷方式启动时，cwd 通常是快捷方式所在目录（桌面 / `C:\Windows\System32`），那里没有这三个 dll。

## 三点五、方案 ③ 的补充探测（2026-12-04）

| 项 | 实测 |
|---|---|
| 服务器 PowerShell | ✅ 5.1.14393.3471 |
| 服务器 ACE 12.0 引擎 | ✅ `C:\Program Files\Common Files\Microsoft Shared\OFFICE14\ACEOLEDB.DLL`（`ACEOLEDB.DLL` / `ACEEXCL.DLL` / `ACECORE.DLL`） |
| `xp_cmdshell` | ✅ 服务账号有权限 |
| 服务器本地可读目录 | `C:\OrBitExport\`（有文件）、`C:\REPORT_SC\`（大量报表 .xls）、`D:\MESInterface\`、`C:\ClusterStorage\`（**服务账号拒绝访问**） |
| `C:\ClusterStorage` | 存在但**服务账号无写权限** |
| `C:\DFSRoots\JBShare` | 存在（DFS 根），但 `\\MTCS035\JBShare`、`\\172.16.9.111\JBShare`、`\\172.16.9.111\C$` 在服务器上均「找不到网络名」 |
| 服务器 `net share` | 只有默认共享 `C$`~`J$`、`ADMIN$`、`IPC$` |

**结论**：方案 ③ 唯一缺的一环是「**客户端怎么把文件放到服务器能读的位置**」。
- 服务端自访问 UNC 不通（`\\172.16.9.111\C$` 也不行），但**从客户端机器访问服务器**未必不通 —— 需要现场确认客户端能访问哪个路径。
- 若客户端与服务器之间有既有的共享目录（MES 现场一般有），直接用它最省事。
- 否则退一步：用户先手动把 Excel 拷到服务器上的某个目录（服务器本地路径，如 `C:\OrBitExport\`），页面填该路径。

**待现场确认**：客户端机器能访问的、服务器也能读的共享路径是什么？

## 四、解决方案（按成本排序）

### 方案 ①（现场 1 分钟，先试这个）

**从 exe 所在目录启动客户端**，让工作目录 = 客户端目录：

```
cmd /c "cd /d C:\OrBit Systems MOM\OrBit-Browser+ && Browser.exe"
```

能打开插件页且不报错 → 确认是工作目录问题，**把桌面快捷方式的「起始位置」改成 `C:\OrBit Systems MOM\OrBit-Browser+\`** 即可固化。

### 方案 ②（①无效时）

把三个 dll 复制到客户端的工作目录（从快捷方式属性看「起始位置」）：
`OrBitScript.dll`、`NETRONIC.XGantt.dll`、`Microsoft.Office.Interop.Excel.dll`
—— 从 `C:\OrBit Systems MOM\OrBit-Browser+\` 复制即可。

### 方案 ③（根治，不依赖客户端脚本编译）

**服务端读 Excel**，静态事务页的按钮直接绑服务端过程（`SQLDoTxn`），完全不用客户端脚本。

服务端已具备的条件（2026-12-04 实测）：

| 条件 | 状态 |
|---|---|
| ACE 12.0 OLE DB 引擎 | ✅ 在：`C:\Program Files\Common Files\Microsoft Shared\OFFICE14\ACEOLEDB.DLL` |
| `Ad Hoc Distributed Queries` | ❌ **已撤回 = 0**（探测时临时打开，用户要求撤回）—— 见第六节 |
| `xp_cmdshell` | ✅ 可用（服务账号有权限） |
| SQL Server | 2016 RTM，实例 `MTCS035`，IP `172.16.9.111` / `10.0.2.35` / `169.254.3.156` |
| 文件通道 | 客户端 → `\\172.16.9.111\...`（`C:\DFSRoots\JBShare` 是 DFS 根，具体共享名待现场确认） |

**流程**：用户把 Excel 放到共享目录 → 页面填路径 + 日期 → 点「服务端导入」→ 服务端用 ACE 读 xlsx → 落 `DIPPlan` → 直接返回核对结果到网格。

**代价**：多一步「把文件拷到共享目录」；需要现场提供可写的共享路径。

## 五、当前库内状态（不影响功能可用性）

- `MESTxnObject.ScriptImportDll` = `C:\OrBit Systems MOM\OrBit-Browser+\Microsoft.Office.Interop.Excel.dll`（绝对路径）
- `ObjectScript` = 20731 字符，已用真实客户端目录编译通过
- 脚本用 `System.Data.OleDb` 读 Excel（不依赖 Office 程序集），并按页面「计划日期」只解析那一天

## 六、需要你确认的生产变更

**我曾临时改过正式库的实例配置，已按用户要求撤回**：

```sql
EXEC sp_configure 'Ad Hoc Distributed Queries', 1; RECONFIGURE;   -- 探测时打开
EXEC sp_configure 'Ad Hoc Distributed Queries', 0; RECONFIGURE;   -- 已撤回
-- 现状：Ad Hoc Distributed Queries = 0（与改动前一致）
```

- 打开它只是为了探测服务端能不能用 `OPENROWSET` 读 Excel
- **已改回 0，生产库配置回到原状**
- 若将来走方案 ③（服务端读 Excel），需要再打开并另行确认（由用户决定）

## 七、备选：即使客户端修好也别再用 Interop

脚本已改成 `System.Data.OleDb` 读 Excel（`System.Data.dll` 客户端自带），`using Excel = Microsoft.Office.Interop.Excel;` 已删除。这样只剩 `OrBitScript.dll` 和 `NETRONIC.XGantt.dll` 两个客户端固定引用，客户端少一个依赖就少一个坑。
