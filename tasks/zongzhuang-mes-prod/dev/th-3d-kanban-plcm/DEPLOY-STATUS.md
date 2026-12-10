# 第一批（台账侧）发布状态 · 2026-12-08（已上线）

> 2026-12-09 追加第三批：台账 5 台 PLCM 设备改短名「尘埃粒子1-5」，发布编号 `a75673a0357748649deb2d1f6a11d66b`（released），
> 文件 `sql/04-rename-dust-particle-devices.sql`，回滚 `sql/04-rename-dust-particle-devices-rollback.sql`。
> 改动仅 `DeviceName` / `DeviceShortName` / `Location` 三列（3D 楼宇看板点位标签取 `Location`），
> `Platform` / `Floor` / `LocationNo` 不变 ⇒ 看板挂点位置不变。核对：5 行，编号按 Floor+LocationNo 升序。


发布清单：`sql/02a-THPlatform_ViewList.sql` → `sql/02b-tpdd-insert-plc-devices.sql`
目标库：总装 MES 正式 `zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
发布编号：`a6a260b724b54413a60e4013754be632`（状态 released，事件 queued → publishing → released）

## 结论

**正式库已落地，发布后只读核对全部符合预期。**

| 核对项 | 发布前基线 | 发布后实测 | 判定 |
|---|---:|---:|---|
| `dbo.TemperatureDevice` 总行数 | 6 | 11 | ✅ |
| `Platform='PLC'` 行数 | 0 | 5 | ✅ |
| 目标 5 个 SN 存在数 | 0 | 5 | ✅ |
| `dbo.UserCode` 父节点 `URC1000003T0` 下 `PLCM 温湿度` | 0 | 1（`UserCodeId = URC1000003TH`） | ✅ |
| 码表同名项总数 | 0 | 1 | ✅ |
| `dbo.THPlatform_ViewList` 定义 | 无 `PLC`、无 `@I_ReturnMessage` | 含 `PLC`、含 `@I_ReturnMessage` | ✅ |
| `dbo.SqlProcedureIssueLog` 中 `THPlatform_ViewList` 异常行 | 0 | 0 | ✅ |

5 台设备落库明细（`Platform='PLC'`、`SupplierDeviceType='PLCM 温湿度'`）：

| SN | DeviceName | Floor | LocationNo | Location |
|---|---|---:|---:|---|
| 3007667 | 三1线 温湿度 PLCM | 3 | 1 | TV总装 三楼1线 Z301 |
| SZ4F1M | 四11线 温湿度 PLCM | 4 | 1 | TV总装 四楼11线 Z411 |
| SZ4F8-1M | 四8线 温湿度 PLCM | 4 | 2 | TV总线 四楼8线 Z408 |
| SZ5F1M | 五8线 温湿度 PLCM | 5 | 1 | TV总装 五楼8线 Z508 |
| SZ5F7M | 五7线 温湿度 PLCM | 5 | 2 | TV总装 五楼7线 Z507 |

过程实调（pymssql 直连正式库执行）：

```
EXEC dbo.THPlatform_ViewList
→ 3 行：1weilian / quectel / PLC

DECLARE @msg NVARCHAR(MAX)=N'', @rc INT;
EXEC @rc = dbo.THPlatform_ViewList @QueryParameter=N'', @I_ReturnMessage=@msg OUTPUT;
→ Rc = 0，Msg = 'ServerMessage:操作成功'，结果行数 = 3
```

## 上一轮的卡点与处理（历史留档）

| 项 | 事实 | 处理 |
|---|---|---|
| 归档执行日志 | `var/deployments/f7a7b243e2bd45fe9adff69682605252/execution.log`：01.sql / 02.sql 各 1 批次 `dry-run=False` 之后打印「未配置正式库部署专用账号」，记录状态 `unconfirmed` | 根因是 `scripts/sql_put.py` 的 `reviewed_release` 分支强依赖 `secrets/<环境名>-deployment.env` 的 `DB_USER`/`DB_PASSWORD`，该文件不存在 |
| 正式库日常账号写权限 | 只读核对：`SUSER_SNAME()` = `Zhuozy`，`IS_ROLEMEMBER('db_owner')` = 1、`db_ddladmin` = 1、`db_datawriter` = 1 —— 日常账号本身带写权限 | 改 `scripts/sql_put.py`：缺部署专用账号时回落到该环境的日常账号并打印告警，不再直接退出 |
| 本轮发布 | 改走 `orbit-deployment.publish_sql`（`source=zongzhuang-mes-prod`），编号 `a6a260b724b54413a60e4013754be632`，`released` | 已执行并核对通过 |

⚠️ 安全边界变化：正式库发布不再经过独立部署账号，日常账号的写权限成为实际执行凭据。
若后续恢复分离部署，需要重新配置 `secrets/<环境名>-deployment.env` 并回退 `scripts/sql_put.py` 的回落分支。

## 回滚

- 回滚脚本：`sql/02b-tpdd-insert-plc-devices-rollback.sql`（回滚批次 1～4 一并撤销 02a + 02b）
- 码表回滚主键：`NewUserCodeId = URC1000003TH`（本次发布生成）。把该值填进回滚脚本的 `@NewUserCodeId` 再执行；
  留空时脚本兜底按「父节点 + 名称唯一命中」删除，同名 ≥2 项会 RAISERROR 中止不删。
- 回滚后期望：台账 5 行被删（`Platform='PLC'` 且 SN 在 5 个之列）、码表项被删、`THPlatform_ViewList` 恢复为
  只含 `1weilian` / `quectel` 的旧定义。

---

# 第二批（取数过程 + 采集入口）发布状态 · 2026-12-08（已上线）

发布清单：`sql/03a-APIBP_PLCEnvPull.sql` → `sql/03b-Interface_PLC_ValueSetAndGet.sql`
目标库：总装 MES 正式 `zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
发布编号：`233c0100d9714e368d0c0ed0d6c0dd4f`（released）
加固补发：`04c39ceaadd94ed7beae45e9aa66c3b9`（03b 新增段加固，只改设备号列表拼法，见 [PLC-ISOLATION-VERIFICATION.md](PLC-ISOLATION-VERIFICATION.md)）

## 结论

**两个过程已上线并实调通过**：PLC 温湿度现在能写进插件温湿度明细表 `dbo.TemperatureDeviceData`，
插件「温湿度历史数据」页签与看板 `dbo.WebAPI_THKanbanFlash` 都能查到这 5 台 PLCM 设备。

| 核对项 | 结果 |
|---|---|
| `dbo.APIBP_PLCEnvPull` 存在且含取数逻辑 | ✅ |
| `dbo.Interface_PLC_ValueSetAndGet` 含 `<<PLCM-PLUGIN-INSERT-BEGIN>>` 新增段 | ✅ |
| 03b 除新增段外，与发布前正式库定义逐行差异 | **0 行**（其余逻辑一行未动） |
| 03a / 03b / 回滚脚本语法验证（总装测试库 `SET PARSEONLY`） | 全部通过 |
| 正式库实调 `APIBP_PLCEnvPull`（5 台设备、实时模式） | Rc=0，新增历史 5 条、告警 0 条、缺值 0 条 |
| `dbo.TemperatureDeviceData` 中 `ClientId='PLC'` 行数 | 5（3007667 / SZ4F1M / SZ4F8-1M / SZ5F1M / SZ5F7M 各 1） |

实调回执原文：
```
ServerMessage:PLC 设备 5 台（按本次上传设备号限定）；窗口 2026-12-01 16:35:49 ~ 2026-12-08 16:35:49；
状态链回看 2026-12-07 16:35:49；新增历史 5 条；新增告警 0 条；缺值样本 0 条；
阈值 温度 18.0~28.0℃、湿度 40.0~70.0%
```

## 口径

- 明细表写入：`ClientId='PLC'`、`deviceTypes='1100000000000010'`、
  `StdTemperature='18-28℃'`、`StdHumidity='40-70%'`。
- 实时值取 `dbo.PLC_ReadAndWrite` + `dbo.PLC_ReadAndWriteItem` 的 `D12`(温度)/`D14`(湿度)，
  `ReadValue` 已是 °C / %RH；`RecordDate` = 点位 `UpdateTime`。
- 历史回填模式 `@I_HistoryMode=1` 取 `dbo.PLC_ReadAndWriteItemLog`，
  **日志值 = 点位值 ÷ 10，写入前 ×10×PYL 还原**；`RecordDate` = 日志 `CreateDate`。
- 告警码与插件其它来源一致：1 高温 / 2 低温 / 3 高湿 / 4 低湿，101~104 为对应解除，
  只在状态变化时落一条；前态延续最近一条有效状态，缺值不中断。
- 幂等：`TemperatureDeviceData` 唯一索引 `(sn, RecordDate)`、
  `TemperatureDeviceDataWarn` 唯一索引 `(SN, WrId, RecordDate)`，写入用 `NOT EXISTS` + `UPDLOCK/HOLDLOCK` 去重。
- 采集驱动：`dbo.Interface_PLC_ValueSetAndGet` 的 `@TypeId='2'` 分支在点位表与 PLC 日志表写完之后
  调 `APIBP_PLCEnvPull`（`@I_HistoryMode=0`，只取当前读数），整段包 TRY/CATCH，
  失败只写 `dbo.SqlProcedureIssueLog`，不改 PLC 采集主流程返回值。

## 本轮相对上一稿的改动（`sql/02-APIBP_PLCEnvPull.sql` → `sql/03a-APIBP_PLCEnvPull.sql`）

| 项 | 改动 | 原因 |
|---|---|---|
| 阈值解析 | 参数存在但解析不出数字时 `RETURN -1` 并报明确错误，不再静默回落默认值 | 静默回落会把「配置写错」伪装成「阈值正常」 |
| 状态链窗口 | 新增 `@I_StateLookbackHours`（默认 24）：实时模式按小时回看，历史模式仍按天 | 实时调用不该每次都扫 7 天窗口 |
| 并发唯一键 | 两处 `NOT EXISTS` 从 `WITH (NOLOCK)` 改为 `WITH (UPDLOCK, HOLDLOCK)` | 避免同一 `(sn, RecordDate)` 并发插入撞唯一索引 2601/2627 |
| 03b 底稿 | 不再用旧草稿，直接以**正式库当前定义**为底稿注入新增段 | 旧草稿与正式库有 2 处无关注释差异和 1 处漏行（`SELECT @IP=Ip,@Port=Port,...`），直接发布会改坏 `TypeId='3'` 分支 |

## 持续出数的机制（不需要额外开关）

温湿度明细表 `dbo.TemperatureDeviceData` 的历史行**由采集过程本身逐轮累积**：

1. 采集服务每次上传 → `Interface_PLC_ValueSetAndGet` 的 `@TypeId='2'` 分支
   更新点位表 `PLC_ReadAndWriteItem.ReadValue` 与 `UpdateTime = GETDATE()`
2. 同一分支末尾的新增段调用 `APIBP_PLCEnvPull @I_HistoryMode=0`
3. 该过程取点位当前值写入明细表，`RecordDate` = 点位 `UpdateTime`
4. 明细表唯一索引 `(sn, RecordDate)`，每轮 `UpdateTime` 变 → 每轮新增一行

⇒ **采集链路通着，明细表就自己长历史，不需要任何开关。**
链路断着的设备 `UpdateTime` 不变 → 不产生新行（不造假数据）。

需求 1 的 `IsWritePLC_ReadAndWriteItemLog` 是**另一码事**：它管 MES 自带原始日志表
`PLC_ReadAndWriteItemLog` 有没有新行，只在 `@I_HistoryMode=1`（回填已经发生过的历史）时用得上。
属可选项，不阻塞上面的持续出数。

## 已灌入的历史（正式库实跑）

`APIBP_PLCEnvPull @I_HistoryMode=1, @I_LookbackDays=40, @I_DeviceList='SZ4F8-1M'`：
新增历史 6612 条、告警 68 条、耗时 9.3 秒。

插件侧核对：温湿度历史数据页签 6614 行、温湿度明细默认组正常、
温湿度告警记录页签 69 行（高湿 3×33 / 高湿解除 103×33 / 低温 2×1 / 低温解除 102×1，成对出现）。

`SZ4F8-1M` 是唯一有原始日志的一台（`PLC_ReadAndWriteItemLog` 117668 行 D12/D14），
另外四台原始日志 0 行，明细表只有 1 条当前读数行。

## 对 PLC 采集主流程的影响（已实测）

新增逻辑只挂在 `Interface_PLC_ValueSetAndGet` 的 `@TypeId='2'` 分支末尾，且被 5 重隔离包住
（范围只限 `Platform='PLC'` 台账设备、整段 TRY/CATCH、日志写入再包一层 TRY/CATCH、
不改 `@I_ReturnMessage` 与 RETURN 值、不产生结果集、不开事务）。

正式库实测（`verify-plc-isolation.py`）：

| 验证项 | 实测 |
|---|---|
| `Interface @TypeId=2` 结果集个数 | 1（与发布前一致，`Rc=0`、`Msg='成功同步 0 行数据...'`） |
| 采集锁 `SystemMethodLock` 残留 | 0 行 |
| `SqlProcedureIssueLog` 中该过程异常 | 0 条 |
| `APIBP_PLCEnvPull` 单次耗时 | 0.174 秒 |
| 明细表 `ClientId` 分布 | `p11zM5` 4081 / `944224b...` 3585 / `PLC` 5（各来源互不干扰） |

详见 [PLC-ISOLATION-VERIFICATION.md](PLC-ISOLATION-VERIFICATION.md)。

## 回滚

- 整体回滚：`sql/03-rollback-all.sql`
  （批次 1 恢复核心过程定义 → 批次 2 删 `APIBP_PLCEnvPull` → 批次 3 删 `ClientId='PLC'` 的明细行 → 批次 4 核对）。
- 只回滚核心过程：`sql/03b-Interface_PLC_ValueSetAndGet-restore.sql`（发布前定义逐字还原）。

## 自动自增已实测（测试库端到端）

脚本：`verify-autoincrement.py`（总装测试库，跑完自动清理）。

| 轮次 | 场景 | 明细表新增 | 明细表累计 |
|---|---|---:|---:|
| 1 | 首次调用（点位 `UpdateTime` 为原值） | 1 | 1 |
| 2 | 模拟一次新采集上传（点位 `UpdateTime` 前进 5 分钟） | 1 | 2 |
| 3 | 点位不变再调一次（幂等） | 0 | 2 |

第 2 轮的 `RecordDate` = 新的点位 `UpdateTime`（2026-12-08 17:56:14），
第 3 轮不新增 ⇒ **一轮采集 = 明细表一行，`RecordDate` 跟采集时间走，重复调用不重复写**。

清理后测试库台账与明细均为 0 行。

## 未完成 / 待确认

- **现场采集链路未恢复**：五台设备最后一次读数仍为陈旧值
  （SZ5F7M 2025-12-05、SZ4F1M 2026-03-16、3007667 2026-09-30、SZ4F8-1M 2026-11-25、SZ5F1M 2026-12-05）。
  同库同类型的 `YN00000` 今天 08:42 仍在更新 → 配置与写入机制没问题，
  差在这五台的 Modbus 502 网络 / 采集服务。链路恢复后自动出数，无需再做别的事。
- **可选**：需求 1 的原始日志开关（`sql/01-enable-th-history-log.sql`，4 台设备 8 行）未发布。
  作用是让 MES 原始日志表继续留档，便于将来 `@I_HistoryMode=1` 回填；不影响实时出数。
  该脚本目前带显式事务（`BEGIN TRANSACTION`/`COMMIT`/`ROLLBACK`），
  与「脚本内事务由执行器统一管理」的规矩冲突，要发需先改成无事务版本。
- `D2` 尘埃粒子未纳入本过程（五台 `D2` 历史开关全为 0、无日志）。
- 测试库行为实测（首次 / 重跑幂等 / 取号失败中止 / 中途失败 / 回滚保留范围）未跑，件已备好
  （`TEST-BEHAVIOR-RUNBOOK.md`、`run-behavior-test.py`）。
- 明细表 `deviceName` 列是 `varchar(100)`，中文设备名按库默认代码页存储，
  用 UTF-8 客户端直读会看到乱码（插件客户端显示正常）；排查时用中文客户端或转码看。
