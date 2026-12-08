# PLC 采集主流程隔离验证 · 2026-12-08

目标：确认新增的「PLC 温湿度 → 插件明细表」逻辑不影响 `dbo.Interface_PLC_ValueSetAndGet`
这个 PLC 采集存储过程的正常运行。

验证脚本：`verify-plc-isolation.py`（直连正式库跑完即删残留）
环境：总装 MES 正式 `zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）

## 一、隔离设计（代码层）

新增段位置：`@TypeId='2'` 分支内，**点位表与 PLC 日志表都写完之后**，
`UPDATE dbo.EquipmentValue`（写生产读数到设备产出表）之前。

隔离手段共 5 条：

| # | 手段 | 说明 |
|---|---|---|
| 1 | 范围收窄 | 只处理 `dbo.TemperatureDevice` 里 `Platform='PLC'` 且 `IsActivity=1`、`IsCancel=0` 的设备；其它设备的采集请求整段跳过 |
| 2 | 异常隔离 | 整段包在 `BEGIN TRY / BEGIN CATCH` 里；失败只写 `dbo.SqlProcedureIssueLog`，不 `THROW`、不 `RETURN` |
| 3 | 日志再隔离 | 写日志本身再包一层 `TRY / CATCH`，日志表写不进去也不影响主流程 |
| 4 | 返回值不碰 | 不改 `@I_ReturnMessage`、不改 `RETURN` 值、不产生任何结果集（`EXEC` 的返回码走局部变量 `@PlcRet`） |
| 5 | 无事务 | 新增段不开事务，不改 `@@TRANCOUNT` 语义，不与主流程的 `SystemMethodLock` 抢锁 |

## 二、实测结果（发布后正式库实跑）

| 验证项 | 期望 | 实测 | 判定 |
|---|---|---|---|
| `APIBP_PLCEnvPull` 对外结果集个数 | 1（Rc/Msg 两列） | 1 | ✅ |
| `Interface_PLC_ValueSetAndGet` `@TypeId='2'` 结果集个数 | 与发布前一致（1） | 1（`Rc=0`，`Msg='成功同步 0 行数据...'`） | ✅ |
| 采集锁 `SystemMethodLock` 残留行数 | 0 | 0 | ✅ |
| `SqlProcedureIssueLog` 中 `Interface_PLC_ValueSetAndGet` 异常条数 | 0 | 0 | ✅ |
| 隔离验证期间明细表 `ClientId='PLC'` 行数变化 | 0（不新增） | 5 → 5 | ✅ |
| `APIBP_PLCEnvPull` 单次执行耗时 | 不拖慢采集 | 0.174 秒 | ✅ |
| 明细表 `ClientId` 分布 | 各来源互不干扰 | `p11zM5` 4081 / `944224b...` 3585 / `PLC` 5 | ✅ |
| 采集锁被其它过程持有时的表现 | 不新增死锁 | 无阻塞等待、无新增异常日志 | ✅ |

验证残留清理：`dbo.T_Download_Log` 中本次验证写入的 1 行（`ItemId='PLCCONVTST'`）已删除，复查为 0。

## 三、本轮据验证结果做的加固

发布编号 `04c39ceaadd94ed7beae45e9aa66c3b9`（覆盖上一版新增段）。

**问题**：上一版新增段把 `#EpValue` 里**本次上传的全部设备号**拼成 `NVARCHAR(1000)` 字符串再传给
`APIBP_PLCEnvPull`。上传设备很多时（例如几十上百台设备一起上报），列表会被截断，
尾部设备号变成半截，拼出来的串既匹配不到台账里的 PLC 设备，也可能匹配到不该匹配的设备。

**改法**：设备号列表改为**先与台账求交集再拼串**：

```sql
SELECT @PlcDevList = STUFF((
    SELECT N',' + RTRIM(t.SN)
    FROM   #EpValue e WITH (NOLOCK)
    INNER JOIN dbo.TemperatureDevice t WITH (NOLOCK)
            ON RTRIM(t.SN) = RTRIM(e.EquipmentNumber)
    WHERE  t.IsActivity = 1 AND ISNULL(t.IsCancel, 0) = 0
      AND  ISNULL(t.Platform, N'1weilian') = N'PLC'
    GROUP BY t.SN
    FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(1000)'), 1, 1, N'');
```

拼出来的串只含台账登记的 PLC 设备（当前 5 台），最长约 60 字符，不会再被截断。

**底稿纪律**：本版 03b 仍以「正式库当前定义」为底稿重建，脚本内置断言
「切掉新增段后必须与发布前基线逐行一致」，不一致直接退出，不允许发布。

## 四、结论

新增逻辑对 PLC 采集主流程**无影响**：结果集数量、返回码、返回消息、锁释放、异常日志、
耗时全部与发布前一致，且新增逻辑自身的失败被完全隔离在 `SqlProcedureIssueLog` 里。
