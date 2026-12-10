# 锡膏设备网关：报表对象开发 + 接口逻辑补充（任务计划）

- 库：jiban-mes-prod（基板正式）
- 需求卡：`tasks/requirements/req12-solder-device-gateway.md`
- 现状与依据（本目录已出的四份）：
  - `review.md` —— 两个 API 过程的缺陷清单
  - `current-logic.md` —— 两个过程当前逻辑与可覆盖场景
  - `target-scope.md` —— 库里 11 个锡膏插件盘点、10 条已编码业务规则
  - `report-requirements.md` —— 报表需求（搅拌转速 / 48 小时无领用 / 冰箱温湿度）

---

## 一、任务目标

两件事，顺序有依赖：

| # | 事项 | 依赖 |
|---|---|---|
| **A** | **接口逻辑补充** —— `API_GetSolderData` / `API_UploadSolderData` 从「报文暂存壳」补成可用的设备接口 | 无（可独立做） |
| **B** | **报表对象开发** —— 剩余锡膏明细看板/报表对象，含新增字段与新增数据线 | A 的 Upload 落地后才有数据（转速、温湿度） |

**B 里不依赖 A 的部分可以先做**：搅拌时间、二次入冰箱时间、48 小时后无领用三列，全部能靠现有 `Accessory*` 表派生，不等设备。

---

## 二、阶段划分

### 阶段 0：口径确认（阻塞项，必须先做）

不确认就动手 = 返工。逐条找需求方/现场确认：

1. **上传报文的 JSON Schema** —— 字段名、事件类型枚举、时间戳、设备号、锡膏条码字段名。
   （现状：`API_UploadSolderData` 一个字段都没解析）
2. **事件类型覆盖范围** —— 领用 / 入冰箱 / 出冰箱 / 搅拌 / 上料 / 空瓶回收 / 退回 / 上线，设备本期报哪几类？
3. **设备事件没有员工号** —— 现有 10 条业务规则第一条就是「员工号必填 + 合法性校验」。设备自动事件用什么代替？设备号？绑定班组？
4. **4 小时限制 / 解冻状态机 / FIFO / 空瓶未回收禁领** 这四条规则，是**要设备侧自动执行**（API 复制规则），还是**仍人工扫码触发**（API 只落库，规则留在原过程里）？
   → 这一条决定工作量差一个数量级，**最高优先级确认**。
5. **「48 小时后无领用」的计时起点** —— 出冰箱（`AccessoryOutRefrigerator.CreateDate`，与现有 `AccessoryTimeOutSendMsgToOADoMethod` 的 2880 分钟一致）还是二次入冰箱之后？
   → 图上这一列排在「二次入冰箱时间」之后，两种口径结果不同。
6. **是否沿用现有推送的特例排除** —— `AccessoryTimeOutSendMsgToOADoMethod` 排除了条码 `RAFWTO0000001492`。
7. **搅拌转速的量纲** —— rpm？保留几位？是否要留设备号和上报时间戳？
8. **锡膏冰箱型号与数量** —— 决定温湿度表建一张带设备类型，还是按冰箱分表。
9. **温湿度供应商上报格式** —— 设备号、时标、精度、传输协议、半小时一次断网怎么补传。
10. **温湿度与条码维度怎么并存** —— 温湿度是设备维度，报表是条码维度，图上没温湿度列，说明是另一张表/另一个看板。
11. **报表挂在哪** —— 新建看板还是挂进已有的「SMT辅料管控看板」（现只有 1 个表项「辅料出冰箱」，`Kanban_AccessoryThawingState`）？

### 阶段 1：接口逻辑补充（阶段 0 的 1、2、3、4 确认后开工）

**1.1 `API_GetSolderData` 修正**（范围小，可先上线）

| 改什么 | 现状 | 目标 |
|---|---|---|
| 校验表与取数表统一 | 校验 `WW_RMInventory`、取数 `VendorDeliveryItemLot` | 统一到一张表；或两边都查、任一缺失即报错 |
| 空结果集要报错 | 查不到仍返回 0 +「获取成功」 | 无数据返回 -1 + 明确文案 |
| `@LotSN` 宽度 | `NVARCHAR(50)` vs 列 `nvarchar(100)` | 改 `NVARCHAR(100)` |
| 错误码 | 只有中文文案 | 定义错误码（如 `SOLDER_01`…）+ 中英文案；参数名与文案统一（`InputParParameter` vs `InputRequest`） |
| 异常回吐 | `ERROR_MESSAGE()` 原样回外 | 对外只回错误码 + 泛化文案，详情写内部日志 |
| 隔离级别 | `READ UNCOMMITTED` | 改默认 READ COMMITTED（避免刚入库未提交的条码被判不存在） |
| xml_tmp 写入 | 每次无条件 INSERT | 加 `CreateDate` 索引 + 清理策略，或改窄表 |

**1.2 `API_UploadSolderData` 补业务**

- 解析报文 → 按事件类型分支 → 写对应 `Accessory*` 表。
- 幂等键（设备流水号 / 事件 ID + 唯一索引），重复推送直接忽略。
- 错误码 + 多语言。
- 业务规则接入（取决于阶段 0 第 4 条的答案）：
  - **方案 A（推荐）**：设备事件落**新表**（如 `SolderDeviceEvent`），MES 侧定时/人工触发转写进 `Accessory*` 表，复用现有过程里的规则。
    理由：现有 40 万行历史 + 看板 `AccessoryThawingState` + 查询元 `MTD1000000O9` 全依赖那批表，API 不落进它们，设备数据就是孤岛；且人工扫码与设备两个入口并发写同一批表，状态机冲突需要一层转写兜底。
  - **方案 B**：API 直接写现有 `Accessory*` 表，规则在 API 过程里重写。链路短但规则要重写一遍、并发风险高。

**1.3 接口契约补齐**

- BP/WG 编排侧对接方式、`@I_ReturnMessage` 是否带 `OUTPUT`（不带就取不回值）。
- 报文留存策略（`xml_tmp` 还是新窄表）。

### 阶段 2：报表对象开发

**2.1 不等设备就能做的部分**（现有表派生）

| 列 | 来源 |
|---|---|
| 辅料条码 | `AccessoryGetUse.AccessoryBarcodeScan` / `AccessoryPickingOutStorage.AccessoryBarcodeScan` |
| 产品名称 | `Product.prdname` + `ProductRoot.ProductName` |
| 入冰箱时间 | `AccessoryInRefrigerator.CreateDate` |
| 出冰箱时间 | `AccessoryOutRefrigerator.CreateDate` |
| 搅拌时间 | `AccessoryStir.CreateDate` |
| 线体 | `AccessoryGetUse.WorkcenterId` → `Workcenter` |
| 产线领用时间 | `AccessoryGetUse.CreateDate` |
| 产线领取人 | `AccessoryGetUse.ScanOperator` → `PersonInfo.PersonName` |
| 二次入冰箱时间 | 同条码第二条有效 `AccessoryInRefrigerator` 记录 |
| **48 小时后无领用** | `AccessoryOutRefrigerator.IsUsed = 0` 且 `DATEDIFF(MINUTE, CreateDate, GETDATE()) > 2880` |

**2.2 要等设备/表改造的**

| 列 | 前置 |
|---|---|
| **搅拌转速** | `AccessoryStir` 加列 + 设备上报（`AccessoryStir` 现无该列，全库无来源，人工填不出） |
| **锡膏冰箱温湿度** | 新建锡膏冰箱温湿度表（设备维度、半小时一条）+ 设备上报通道 |

⚠️ **温湿度不能塞进这张按条码维度的表** —— 图里没有温湿度列，说明是独立表/独立看板。

**2.3 报表对象形态待定**

库里现有两种做法：
- **看板表项**（`KanBanItem.ItemType='TABLE'` + `SQLDoMethod`）：`SMT辅料管控看板` → `Kanban_AccessoryThawingState`；`基板车间温湿度看板` → `Kanban_jibanhumiture`。这是**表格型看板**，返回带列名的结果集 + 分页参数（`@PageIndex` / `@HeaderShowText`）。**本需求这种「多列逐条码明细」最贴近这种形态**。
- **ECharts 图位**（`KanBanITEM_Echart`）：一组件一过程，返回一列 `value`，内容是 `option = {...}`。适合图表/大屏，不适合逐条码明细列表。

→ 倾向：**明细走 TABLE 型看板表项**；若还要图表（各线体剩余瓶数、48 小时未领用排行、冰箱温度趋势），另配 ECharts 图位。

### 阶段 3：验证与上线

- 测试库编译 + 实跑取串/取数（`jiban-mes-test`）。
- 正式库发布（`orbit-deployment.publish_sql`），发布前留回滚脚本。
- 现场联调：设备实际报文打进来，核对 `Accessory*` 表新增行。

---

## 三、交付物清单

| 文件 | 内容 | 状态 |
|---|---|---|
| `review.md` | 两个 API 过程缺陷清单 | ✅ 已出 |
| `current-logic.md` | 当前逻辑与可覆盖场景 | ✅ 已出 |
| `target-scope.md` | 11 个锡膏插件盘点 + 10 条业务规则 | ✅ 已出 |
| `report-requirements.md` | 报表需求拆解 | ✅ 已出 |
| `plan.md` | 本文件 | ✅ |
| `deploy/API_GetSolderData.sql` | Get 修正版 + 回滚 | ⬜ 待阶段 1 |
| `deploy/API_UploadSolderData.sql` | Upload 业务版 + 回滚 | ⬜ 待阶段 1 |
| `deploy/SolderDeviceEvent.sql` | 设备事件表（如走方案 A） | ⬜ 待阶段 1 |
| `report/` | 报表对象 SQL 与看板配置 | ⬜ 待阶段 2 |
| `接口契约.md` | 报文 Schema、错误码字典、幂等规则 | ⬜ 待阶段 1 |

---

## 四、待确认汇总（阻塞项）

见阶段 0 的 11 条。其中 **第 4 条（业务规则由谁执行）** 和 **第 5 条（48 小时计时起点）** 决定工作量，必须先答。

## 五、已确认事实（不用再查）

- 两个 API 过程在 `jiban-mes-prod`（基板正式），源码在 `library/jiban/_procedures/`，2026-12-10 与现网一致。
- 11 个锡膏插件全部 `IsActivity=1`，业务表是活的生产数据（最大 `AccessoryOutRefrigerator` 40.6 万行）。
- `AccessoryStir` 无转速列；全库搜「搅拌转速/转速」零命中。
- 无锡膏冰箱专用温湿度表；`TemperatureDeviceData`（34.1 万行）是厂区环境维度。
- `AccessoryTimeOutSendMsgToOADoMethod` 已有 2880 分钟（48 小时）口径 + OA 推送。
- `SMT辅料管控看板`（`Kanban`，`RefreshTime=300`）只有 1 个 TABLE 表项；`基板车间温湿度看板`（`RefreshTime=45`）1 个 TABLE 表项。
- `KanBanITEM_Echart` 58 行，`EchartScript` 里绑定的数据源过程名是 `apiName`；`SQLPROCEDUREMethod` 列基本为空。
- 库内 `OrDroidPlugin` 表没有这 11 个命令。
