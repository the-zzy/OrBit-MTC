# AUPS 上线拦截提示补全基板订单/工单号并保持红色

> 来源：工作台任务卡 `plan-fe54add0abc0`（状态 review / 已转接管理员）
> 状态：**已上线**（2026-12-01 08:46 通信正式 `OrBitXICH` @ `192.168.0.246`）
> 实际落库：**通信正式 `tongxin-mes-prod`**（AUPS 在通信库，卡上原登记的 `zongzhuang-mes-prod` 有误）

## 一句话

AUPS（组装上线扫描）扫到被【中兴PCN变更首件】锁定的板子时，拦截提示补上基板订单号、基板工单号，提示仍走红色失败样式。

## 落点（查库结论）

| 项 | 实测 |
|---|---|
| AUPS 插件 | 通信正式 `OrBitXICH`，插件命令 `AUPS` → 静态事务 `Assy UpLineScan`（`MTO10000003S`） |
| 拦截过程 | `dbo.Txn_AssyUpLineScanX`（静态事务方法 02 `AssyUpLineScan` → `SQLDoTxn`） |
| 拦截判定 | `dbo.PCNFirstArticle_Lock`（通信侧镜像表）`IsLocked=1 AND LotSN=@ItemValue` |
| 订单/工单来源 | 同表 `SOName`（基板订单，10 位）/ `MOName`（基板工单，12 位） |
| 数据可用性 | 2026-11-30 实测 10 条锁定行 `SOName`/`MOName` **全部有值**，无需补链路 |

> ⚠️ 查库口径修正：通信库 `sys.sql_modules` 用 `AIAssistant` 账号**看不到过程定义**（只暴露 36 个模块，实库 5670 个）。2026-12-01 改用 `Zhuozheny` 后才能定位到拦截过程。

## 改动（3 处，其余零改动）

| 位置 | 改动 |
|---|---|
| 声明区 | 新增 `@PCN_SOName` / `@PCN_MOName`（不占用已有输入参数 `@MOName`，那是通信侧工单号） |
| 拦截块 | 锁定命中时取镜像表的 `SOName`/`MOName`，`TRY/CATCH` 包裹，取不到就置空串 |
| 提示串 | `产品条码[条码]已被【中兴PCN变更首件】锁定，首件尚未还回，暂不可上线!基板订单【X】基板工单【X】` |

红色保持不变：仍为 `ServerMessage:Say{FAIL.wav}` 前缀 + `error.png` 警告图，客户端按原样渲染。

## 样例提示（用库内真实锁定行拼）

```text
ServerMessage:Say{FAIL.wav}产品条码[515TF6705M15/1011226458-06379]已被【中兴PCN变更首件】锁定，首件尚未还回，暂不可上线!基板订单【2010175831】基板工单【001011226448】
```

## 交付件

| 文件 | 说明 |
|---|---|
| `Txn_AssyUpLineScanX.sql` | 改后完整脚本（`ALTER PROCEDURE`，UTF-8） |
| `backup/Txn_AssyUpLineScanX.before.sql` | 改前正文（65,584 字符，`CREATE PROCEDURE` 版） |

## 部署与回退

```bash
# 部署（先 dry-run 编译校验，再正式）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env tongxin-mes-prod -Action put -File <脚本> -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env tongxin-mes-prod -Action put -File <脚本>

# 回退：把 backup/ 里的原始脚本改回 CREATE PROCEDURE 再 put
```

## 遗留

- 拦截只判 `PCNFirstArticle_Lock` 镜像表；基板→通信的推送链路一旦断，通信侧会漏拦（母体变更单的定时兜底已拍板不做）。
- `AUPS2` / `AUPS3` 等变体走其它过程，本次未改（当前全库只有这一个过程带该提示文案）。
- 需求池里的**需求2（PCN 锁定批号在总装上线扫描时群推送企微、@ 对应人员）**仍未做：通信库无 `API_SendWXGroupMsg`，镜像表也没有 `LockPersonNumber`，需先补列再移植推送函数。
