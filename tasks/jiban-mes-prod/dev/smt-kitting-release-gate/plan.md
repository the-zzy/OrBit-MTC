# SMT 套料检查放行门禁 —— 开发计划

> 版本：v1.0　编制日期：2026-11-24　目标库：`jiban-mes-prod`（基板 MES 正式，172.16.9.111 / OrBitXIZC）
> 需求来源：客户工作台计划模式会话最终确认稿（2026-11-24 15:57）
> 本文所有事实标注了实测来源；与历史方案附件不一致的地方以本文为准，并已注明原因。

---

## 0. 结论

**需求成立，可以进入开发。** 三个曾被认为阻塞的前提已用生产库实测推翻或坐实：

| 原疑点 | 实测结论 | 依据 |
|---|---|---|
| SMT 上料数据 2026-10-24 后断档，方案无对象 | **断档已不存在**，数据持续写入 | `MOLotOnRecord` 近 14 天 494,268 行，11-24 当日 23,510 行 |
| 贴片表无法定位 | **扫描侧受限、门禁侧不受限** | 上料过程本身带 `@SMTMountId`，门禁不需要反查贴片表 |
| 挂载位置不确定 | **确定** | `OD0100000005` 组现有 26 行，序号 `00`~`24`，新对象取 `25` 即末位 |

尚有 3 项需客户或 IT 确认（见 §11），都不阻塞主体开发。

---

## 1. 需求口径（客户最终确认）

| # | 条目 | 确认内容 |
|---|---|---|
| 1 | 入口 | OrBit Browser Pro 打开 `ABNOR`，第二排按钮**末位**新增「（新）SMT套料检查」 |
| 2 | 动作 | 品质扫**一次机台号**，自动全量比对贴片表与上料记录，一次列出全部异常 |
| 3 | 异常清单列 | 机台编号 / 站位 / 工单号 / 正确料号 / 当前料号（未扫显示「未扫描」），顺序不可调 |
| 4 | 判定 | **有异常即默认不通过**；异常清零后品质点 OK → 全部放行 |
| 5 | 门禁 | NG 期间**仅异常站位可上料**；正常站位的换盘、续料一并拦下 |
| 6 | 重置 | 每天 **07:30 / 18:30** 自动清空所有状态（**含已通过**）；"扫了才管控，重置后等于没扫就不管控" |
| 7 | 申请复扫 | **不做**。生产修好后线下通知品质复扫，页面无「申请复扫」按钮 |
| 8 | PDA | PDA 端也会出现该按钮（客户已确认接受），用 `AccessCode` 收口到品质账号 |
| 9 | 报表 | 核对流水报表 + 未闭环 NG 清单 + 按班推送（企业微信群） |
| 10 | 不动 | 原「SMT 套料检查」`MBO1000000Y5`、原逐位扫过程 `PDA_SMTOnLineVerify`、原有料号校验，全部不改 |

---

## 2. 实测结论（2026-11-24 实测 `jiban-mes-prod`）

### 2.1 表规模与分级

| 表 | 行数 | 体积 | 分级 | 本次用途 |
|---|---:|---:|---|---|
| `MOLotOnRecord` | 47,551,646 | 3.78 GB | **P1** | 比对事实源（只读） |
| `SMTOnLineVerify` | 23,508,860 | 6.22 GB | **P1** | 不读、不写，仅作对照 |
| `SMTMountItem` | 1,612,248 | 375 MB | P2 | 比对左表 |
| `SMTMount` | 33,560 | 10 MB | — | 定位贴片表 |
| `SMTMountItemReplace` | 211,412 | 22 MB | — | 替代料判定 |
| `MO` | 866,438 | 367 MB | P2 | 工单号 |
| `Product` | 883,457 | 566 MB | P2 | 料号名称 |
| `SysMetadata` / `SysMetadataFieldGroup` / `SysMetadataQuery` / `SysMetadataMethod` | 1512 / 2029 / 1492 / 1862 | <1 MB | — | 报表配置 |
| `SysParameter` | 2,579 | 0 MB | — | 门禁开关等 4 项配置 |

P1 表只走 `CreateDate` / `(MOId, ProductId)` 已有索引，禁 `SELECT *`、禁前导通配符。

### 2.2 上游数据在流（推翻历史方案的阻断项）

`MOLotOnRecord` 近 16 天每日写入量：

| 日期 | 行数 | 日期 | 行数 |
|---|---:|---|---:|
| 11-24 | 23,510 | 11-18 | 33,745 |
| 11-23 | 30,835 | 11-17 | 38,625 |
| 11-22 | 36,024 | 11-16 | 37,990 |
| 11-21 | 39,874 | 11-15 | 24,355 |
| 11-20 | 27,045 | 11-14 | 32,923 |
| 11-19 | 50,827 | 11-13 | 30,296 |

`smt_mount` 侧：`SMTMount` 2026-11 新增 **814** 张（2026-10 为 679），贴片表持续上传。

> 结论：历史方案附件里"SMT 上料与套料数据在 2026-10-24 之后基本停止写入"的前提**已不成立**，方案有对象。

### 2.3 贴片表定位能力（决定扫描过程怎么写）

`SMTMount` 33,560 张的字段填充率：

| 列 | 填充 | 说明 |
|---|---:|---|
| `MachineModel` | 33,560 / 100% | **唯一可用的定位维度** |
| `MOId` | 1,293 / 3.9% | 绝大多数贴片表与工单无关联 |
| `MachineNumber` | 0 | 无法按机台定位 |
| `WorkcenterId` | 0 | 无法按线体定位 |

→ **扫描侧定位贴片表只能靠 `ProductId + Side + MachineModel`**（`MOId` 有值时优先精确匹配）。
→ **门禁侧完全不需要定位**：上料过程 `PDA_SMTCheckMLotInput` / `Input2` 本身就带 `@SMTMountId`，直接比对即可。

> 这是本文对历史方案的第一处修正：历史方案让门禁去比对 `SMTMount.ModifyDate` 版本号，实际直接比对 `SMTMountId` 更准、更简单——贴片表换了（新 ID）自然不匹配，不需要版本时间戳。

### 2.4 上料记录的脏数据（历史方案未覆盖，本设计新增处理）

`MOLotOnRecord` 近 5 天（`CreateDate >= 2026-11-20`）157,374 行统计：

| 指标 | 数量 | 占比 |
|---|---:|---:|
| `MachineNumber` 为空 | 12,107 | 7.7% |
| `Side` 为空 | 11,859 | 7.5% |
| `UnLoadDate` 非空（已卸料） | 127,671 | 81.2% |
| 不同机台数 | 69 | — |

两个直接后果：

1. **在机料只占约 19%**，比对必须以 `UnLoadDate IS NULL` 判定在机，不能只看有没有记录。
2. **缺 `MachineNumber` / `Side` 的记录无法参与站位匹配**。若直接把「无匹配记录」一律判成"未扫"，这些站位会被误报异常 → 机台误判 NG → 误拦产线。
   → 本设计新增第 5 类异常 `AbnormalType = 4`「上料记录缺机台/面别」，**单列统计、不计入 NG 判定**，并在扫描结果表头提示"存在 N 条缺机台/面别的上料记录，请人工确认"。这是本文对历史方案的第二处修正。

### 2.5 门禁插入点（已定位到具体行）

**`PDA_SMTCheckMLotInput`（首上料，2037 行）**

| 行号 | 内容 | 处置 |
|---|---|---|
| L123-124 | `@SLotNO` / `@MachineNumber` 已做 `UPPER(LTRIM(RTRIM()))` | 复用，不重复归一化 |
| L1669-1681 | **站位校验**：`SMTMountItem WHERE SMTMountId=@SMTMountId AND SLotNO=@SLotNO`，失败 `RETURN -1` | 门禁插在 **L1681 之后**（此时 `@SLotNO`、`@SMTMountItemId` 已知） |
| L1703-1760 | 错料校验（`SMTMountItemReplace` / `MOItem.ReplaceGroup`） | 不动 |
| L1868 | `INSERT INTO LotOnSMT` | — |
| L1895 | `INSERT INTO MOLotOnRecord` | — |

**`PDA_SMTCheckMLotInput2`（换料，1818 行）**

| 行号 | 内容 | 处置 |
|---|---|---|
| L1427-1440 | **站位校验**（与上同构） | 门禁插在 **L1440 之后** |
| L1676-1699 | 自动卸料（`UPDATE MOLotOnRecord SET UnLoadQty`） | 不动 |
| L1708 | `INSERT INTO MOLotOnRecord` | — |

两个过程都写 `MOLotOnRecord`，换料也走同一条写入路径 → **换料入口无法绕过门禁**，这一点满足了验收第 6 条。

> 注意：`@Side` 在两个过程中的声明类型是 `VARCHAR(50)`，而 `MOLotOnRecord.Side` 是 `NVARCHAR(40)`；门禁查状态表时必须 `UPPER(LTRIM(RTRIM()))` 归一化后再比对，避免大小写/空格造成漏匹配。

### 2.6 移动对象现状（实测 `MobileObject` / `MobileObjectMethod` / `MobileObjectParameter` / `OrDroid_MobileObject`）

**模板对象**

| MobileObjectId | Name | Desc | ColumnCount | FieldWidth | FieldSpace | MsgCount | AccessCode |
|---|---|---|---:|---:|---:|---:|---|
| `MBO1000000Y5` | SMTOnLineVerify | SMT 套料检查 | 3 | 76 | 1 | 5 | `''` |
| `MBO10000011G` | MaterialCheckTimeout | 物料核对超时查询 | 2 | 100 | 4 | 0 | `''` |
| `MBO100000020` | SMT PutMaterial | SMT 上料 | 3 | 76 | 1 | 3 | `''` |
| `MBO100000053` | SMT PutMaterial2 | SMT 换料 | 3 | 76 | 2 | 3 | `''` |

**模板方法**

| MethodId | 所属 | 方法名 | 序 | SQLDoTxn | RefreshGridParameter | AccessCode |
|---|---|---|---|---|---|---|
| `MBOM0000013S` | Y5 | PutMaterialScan | 01 | `PDA_SMTOnLineVerify` | `''` | `0` |
| `MBOM0000013T` | Y5 | PutMaterialbefore | 02 | `PDA_SMTOnLineVerify` | `''` | `0` |
| `MBOM0000019P` | 11G | SLotNOShow | 01 | `PDA_MaterialCheckTimeoutDoMethod` | **`SLotNOList`** | `0` |
| `MBOM0000002N` | 020 | PutMaterialScan | 01 | `PDA_SMTCheckMLotInput` | `''` | `0` |
| `MBOM0000008E` | 053 | PutMaterialScan | 01 | `PDA_SMTCheckMLotInput2` | `''` | `0` |

`TxnParameter` 实测值：

- `MBOM0000013S/1T`：`MOName,MachineNumber,Side,SLotNO,ScanSN,Operator,ProductName,MakeupNumber,MOId,MOQtyRequired,ProductId,Workcenter_MachineId,WorkcenterId,MachineModel,SMTMountId,SMTType,SMTMountName,WorkcenterName,ScanProductId`（19 个）
- `MBOM0000019P`：`WorkcenterName`
- `MBOM0000002N`（上料）：19 个，含 `AIIsW` 而**不含** `ScanProductId`

**`MBO1000000Y5` 的 `MobileObjectParameter` 实为 22 行**（MOName、Operator、capacity、OldProductName、WorkcenterName、SMTMountName、Side、MachineNumber、SLotNO、FeederNumber、ScanSN、ProductId、MOQtyRequired、ProductName、MakeupNumber、MOId、Workcenter_MachineId、WorkcenterId、MachineModel、SMTMountId、SMTType、ScanProductId），其方法的 `TxnParameter` 只引用其中 19 个。

> 这是本文对历史方案的第三处修正：历史方案写"复制 19 个参数"，实测参数表是 22 行。新对象参数**按新过程的实际入参定义**，不照抄 22 行——抄多了会出现界面上多出的无效输入框，抄少了取不到值。

**挂载组 `OD0100000005`（SMTP / SMT 上料）现状**：26 行，序号 `00`~`24`（`03` 已被占用两次，属先例）。

```
00 SMT B面工单核验   01 SMT 上料        02 SMT 换料
03 SMT 套料检查      03 SMT抛料信息保存 04 SMT 领料点收
05 领料点收查询      06 SMT异常录入PDA版 07 物料核对
08 物料核对超时查询  09 移动料车接收    …  …  …
22 上料缺漏查询PAD   23 飞达备料转线    24 手贴物料扫描
```

→ 新对象 `MobileObjectSequence = '25'`，排在「手贴物料扫描」之后，即 ABNOR 第二排最末位。

---

## 3. 总体设计

### 3.1 状态模型

- **纳管键**：`MOId + MachineNumber + Side`
- **状态取值**：

  | 状态 | 含义 | 来源 |
  |---|---|---|
  | 未纳管 | 该键没有有效状态行，或状态行已过班次重置点，或贴片表已换 | 判定时推导 |
  | NG（1） | 已扫描且存在异常 | `SMTKittingRelease.ReleaseStatus = 1` |
  | OK（2） | 已扫描且异常清零后品质点 OK | `SMTKittingRelease.ReleaseStatus = 2` |

- **重置采用软重置**：不建 SQL Agent Job，不物理改状态表。门禁判定时比较状态行 `ModifyDate` 与"最近一次重置时点"，过期即视为未纳管。
  - 理由：Job 失败会让状态残留 → 产线被锁死（fail-closed），代价是停线。软重置是 fail-open，最坏是多管一个班。
  - 重置时点：`07:30` / `18:30`。`@ResetTime` 取当天不早于当前时刻的最近一个重置点；早于 `07:30` 的时刻取前一天 `18:30`。
  - 班次归属：`07:30`~`18:30` 为 D 班，`18:30`~次日 `07:30` 为 N 班；`ShiftDate` 取班次开始日。

### 3.2 一次扫描的完整流程（`PDA_SMTKittingAudit`）

```
1. 入参：MOName, MOId, ProductId, Side, MachineNumber, MachineModel, Operator
2. 定位贴片表 SMTMount
     2.1 ProductId + Side + MachineModel + IsActivity=1 + MOId=@MOId   → 命中优先
     2.2 同上但 MOId IS NULL（机型通用表）
     2.3 同 ProductId + Side + MachineModel，按 CreateDate DESC 取最新 1 张
3. 取该表站位：SMTMountItem WHERE SMTMountId=@SMTMountId（按 LineSequence 升序）
4. LEFT JOIN 在机上料记录（**口径已由客户确认：只判断在机的料**）：
     MOLotOnRecord WHERE MOId=@MOId AND MachineNumber=@MachineNumber
       AND Side=@Side AND SLotNO=mi.SLotNO AND UnLoadDate IS NULL
5. 判定（§3.3）
6. 落库：写状态行 + 异常明细 + 流水行（§4.3）
7. 返回：第 1 段表头（工单/产品/面别/机台/机型/贴片表/站位数/正常数/异常数/结论），
        第 2 段异常明细（机台编号/站位/工单号/正确料号/当前料号）
```

### 3.3 判定规则

| 判定 | 条件 | 是否计入 NG |
|---|---|---|
| 正常 | 有在机记录且 `LotProductId = SMTMountItem.ProductId` | 否 |
| 替代料 | 料号不等，但存在于 `SMTMountItemReplace`（按 `SMTMountItemId + ProductId` 匹配） | **否**（类型 3，计入正常数，单列 `ReplaceCount`）；口径对齐旧的「SMT 套料检查」，那边只提示「下一站有替代料」不判 NG |
| 料号不符 | 有记录，料号既不等于 BOM，也不在替代表 | 是（类型 2） |
| 未扫描 | 该站位在 `MOLotOnRecord` 无在机记录 | 是（类型 1） |
| 记录缺机台/面别 | 该站位在 `MOLotOnRecord` 存在记录，但该记录缺 `MachineNumber` 或缺 `Side`，无法与本机台站位直接对应 | **否**，单列提示（类型 4） |

> 类型 4 的判定实现：在第 4 步的 LEFT JOIN 之外，再取一次「同一 MOId + UnLoadDate IS NULL」的孤儿记录（缺机台号或缺口别），按站位号汇总。
>
> **归属必须收紧**，否则别的机台的脏记录会掩盖本机台的真实未扫描。只认这两种：
> - 缺机台号、但**面别 = 本面别** → 可能属于本机台，归属存疑 → 类型 4
> - 缺口别、但**机台号 = 本机台** → 一定属于本机台 → 类型 4
> - **机台号和面别都缺** → 归不到任何机台 → 不算类型 4，该站位仍按"未扫描"计入 NG

### 3.4 门禁判定（插入两个上料过程）

```
IF 门禁总开关 = 关闭                          → 放行
IF 影子模式 = 开                              → 只写影子日志，不拦截
取状态行 = SMTKittingRelease(MOId, MachineNumber, Side) AND IsCancel = 0
IF 无状态行                                   → 放行（未纳管）
IF 状态行.SMTMountId <> @SMTMountId           → 放行（贴片表已换，视为未纳管）
IF 状态行.ModifyDate < @ResetTime             → 放行（班次已过，未纳管）
IF 状态行.ReleaseStatus = 2 (OK)              → 放行
-- 以下为 NG
IF EXISTS(SMTKittingReleaseItem WHERE SMTKittingReleaseId=@状态行 AND SLotNO=@SLotNO)
    → 放行（异常站位 = 待修区，允许修复）
ELSE
    → RETURN -1
      '该机台套料未通过（异常 N 处），仅允许处理异常站位。当前站位 [X] 不在异常清单内，请先完成套料核对。'
```

设计要点：

- **白名单而非黑名单**：异常站位是"待修区"，锁住它等于焊死唯一修复通道，系统会永久卡在 NG。白名单只堵"推进生产"，不堵"修复"。
- **影子模式与总开关必须与门禁同时上线**，否则无法先量化误伤面。
- 门禁判定是**只读热路径**，不写库、不取号、不开事务。

### 3.5 放行 ≠ 认可

异常站位放行后仍受三道关约束：

| 环节 | 拦截内容 |
|---|---|
| 上料时 | 料号必须 = BOM 或在 `SMTMountItemReplace` 内，否则报错料（现有逻辑，不改） |
| 上料后 | 状态仍是 NG，不自动转 OK |
| 复扫 | 品质再扫一轮，异常清零才允许点 OK |

---

## 4. 数据模型

三张表，按 `.claude/skills/dev-create-table` 规范：英文 PascalCase、列名 ≤30 字符、字符串 `NOT NULL DEFAULT ''`、整型 `NOT NULL DEFAULT 0`、每列 `MS_Description` 中文说明、主键约束 `PK_{表名}`。

### 4.1 `SMTKittingRelease`（放行状态 · 业务表）

主键 `SMTKittingReleaseId CHAR(12)`，序列 `SMTKittingRelease_PK`，需登记 `SysObject`。

| 列 | 类型 | 说明 |
|---|---|---|
| `SMTKittingReleaseId` | CHAR(12) | 主键，系统取号 |
| `MOId` | CHAR(12) | 工单 |
| `MachineNumber` | NVARCHAR(50) | 机台号（大写去空格归一化后存） |
| `Side` | NVARCHAR(10) | 面别，归一化为 A / B |
| `SMTMountId` | CHAR(12) | 核对时使用的贴片表 |
| `ReleaseStatus` | INT | 1 = NG（白名单拦截），2 = OK（全放行） |
| `AbnormalCount` | INT | 异常站位数 |
| `ScanOperator` | NVARCHAR(50) | 扫描人工号，**取 PDA 页面参数 `@Operator`，不查库** |
| `ScanTime` | DATETIME | 首次扫描时间 |
| `OKTime` | DATETIME | 点 OK 时间（未通过时为空） |
| `OKOperator` | NVARCHAR(50) | 点 OK 工号，**取 PDA 页面参数 `@Operator`，不查库** |
| `IsCancel` | BIT | 作废标记（班次重置时旧行置 1） |
| `CreateDate` | DATETIME | |
| `ModifyDate` | DATETIME | |

索引：

```sql
CREATE UNIQUE INDEX UX_SMTKittingRelease
    ON dbo.SMTKittingRelease (MOId, MachineNumber, Side) WHERE IsCancel = 0;
```

### 4.2 `SMTKittingReleaseItem`（异常站位明细 · 业务表）

主键 `SMTKittingReleaseItemId CHAR(12)`，序列 `SMTKittingReleaseItem_PK`。

| 列 | 类型 | 说明 |
|---|---|---|
| `SMTKittingReleaseItemId` | CHAR(12) | 主键 |
| `SMTKittingReleaseId` | CHAR(12) | 关联放行状态 |
| `SLotNO` | NVARCHAR(50) | 站位号 |
| `LineSequence` | INT | 贴片表顺序 |
| `BOMProductId` | CHAR(12) | 应扫料号 |
| `LotProductId` | CHAR(12) | 实扫料号（未扫为空） |
| `LotSN` | NVARCHAR(100) | 实物批号 |
| `AbnormalType` | INT | 1 未扫 / 2 料号不符 / 3 替代料（合法，不计异常）/ 4 记录缺机台或面别 |
| `IsProcessed` | BIT | 是否已处理 |
| `ProcessTime` | DATETIME | 处理时间 |
| `ProcessOperator` | NVARCHAR(50) | 处理人工号（取页面参数） |
| `IsCancel` | BIT | |
| `CreateDate` | DATETIME | |
| `ModifyDate` | DATETIME | |

索引：

```sql
CREATE INDEX IX_SMTKittingReleaseItem_Release
    ON dbo.SMTKittingReleaseItem (SMTKittingReleaseId, SLotNO);
```

> 这张表就是白名单的依据——门禁只放开这里出现的站位。

### 4.3 `SMTKittingReleaseLog`（核对流水 · 日志表）

主键 `SMTKittingReleaseLogId BIGINT IDENTITY(1,1)`，**不登记 `SysObject`、不建序列**。

| 列 | 类型 | 说明 |
|---|---|---|
| `SMTKittingReleaseLogId` | BIGINT IDENTITY | 主键 |
| `MOId` | CHAR(12) | 工单 |
| `MachineNumber` | NVARCHAR(50) | 机台号 |
| `Side` | NVARCHAR(10) | 面别 |
| `SMTMountId` | CHAR(12) | 本次使用的贴片表 |
| `ShiftDate` | DATE | 归属班次日 |
| `ShiftCode` | VARCHAR(4) | `D` 白班 07:30-18:30 / `N` 夜班 |
| `RoundNo` | INT | 该班次内该键的第几轮 |
| `ConfirmSource` | VARCHAR(10) | `EMP` / `SYS_RESET` / `ENG` |
| `ConfirmOperator` | NVARCHAR(50) | 确认人工号，**取页面参数**；系统来源固定写 `SYSTEM` |
| `ConfirmTime` | DATETIME | 确认时刻 |
| `ResultStatus` | INT | 1 NG / 2 OK / 0 重置放行 |
| `StatusBeforeReset` | INT | 仅 `SYS_RESET` 行填：重置前是 1(NG) / 2(OK) / 0(无) |
| `ClosureStatus` | INT | 0 不适用 / 1 未闭环 / 2 已闭环 |
| `SlotTotal` | INT | 站位总数 |
| `SlotOK` | INT | 正常站位数（含替代料） |
| `SlotMiss` | INT | 未扫站位数 |
| `SlotMismatch` | INT | 料号不符站位数 |
| `SlotReplace` | INT | 替代料站位数（合法上料，不计异常） |
| `SlotDataIssue` | INT | 记录缺机台或面别的站位数 |
| `AbnormalCount` | INT | = SlotMiss + SlotMismatch |
| `DurationSec` | INT | 本轮核对耗时（秒） |
| `Remark` | NVARCHAR(200) | 备注（如「班次重置」「异常清零」） |
| `CreateDate` | DATETIME | |

索引：

```sql
CREATE INDEX IX_SMTKittingLog_Key  ON dbo.SMTKittingReleaseLog (MOId, MachineNumber, Side, ConfirmTime DESC);
CREATE INDEX IX_SMTKittingLog_Time ON dbo.SMTKittingReleaseLog (ShiftDate, ShiftCode, ConfirmTime DESC);
CREATE INDEX IX_SMTKittingLog_OpenNG ON dbo.SMTKittingReleaseLog (ClosureStatus, ConfirmTime DESC) WHERE ClosureStatus = 1;
```

**流水表两条铁律**

1. **只增不改**：点 NG 的行永不删除、永不覆盖业务事实字段；只允许 UPDATE `ClosureStatus` 一列（后续 OK 到来时把同班次未闭环 NG 置为已闭环）。流水是历史，主表是当下，不能用主表状态回写流水。
2. **一行 = 一个动作**：同一人连点两次 NG 写两行，不合并（合并会丢中间时间点，"卡了多久"就查不出来了）。

**班次重置怎么留痕**：软重置本身不写库。为让报表能证明"这一班重置过、上一班是 NG 还是 OK"，采用**惰性补写**——品质在新班次扫描时，若发现该键的旧状态行已过期，先写一条 `SYS_RESET` 行（`ResultStatus=0`、`StatusBeforeReset` 记旧状态、`Remark='班次重置'`），再把旧状态行 `IsCancel=1`，随后写本次 `EMP` 行。
某班品质完全没扫 → 该班次流水里没有行 → 报表按班次统计时天然显示"该班无扫描"，不需要靠重置行反推。

---

## 5. 存储过程

### 5.1 新建 4 个

| 过程 | 职责 | 关键点 |
|---|---|---|
| `PDA_SMTKittingAudit` | 扫描比对、状态落库、OK 提交 | `@Command` = `SCAN` / `OK` / `QUERY`；返回表头 + 异常明细两段结果集 |
| `PDA_SMTKittingAbnormalListDoMethod` | 异常明细清单 | **复制 `PDA_MaterialCheckTimeoutDoMethod` 的界面载体，不复制其算法**（详见下方三条差异） |
| `PDA_SMTKittingAuditQuery_DoMethod` | MES 报表取数 | 参数：班次日期、班别、机台、工单；返回流水 / 状态 / 未闭环三段 |
| `SMTKittingAuditPush_DoMethod` | 按班推送取数 | 取本班异常明细 + 未闭环项，按班次汇总 |

`PDA_SMTKittingAbnormalListDoMethod` 与被复制对象的三处根本差异（照抄会得到另一份东西）：

| # | `PDA_MaterialCheckTimeoutDoMethod` 的写法 | 为什么会错 | 新清单的做法 |
|---|---|---|---|
| 1 | `FROM MOLotOnRecord a LEFT JOIN SMTOnLineVerify b`，以**上料记录**为驱动表 | 没有上料记录的站位根本不在结果集里，而"未扫"恰恰是没记录的那批 → **一条都查不出来** | 以 `SMTMountItem` 为驱动表，`LEFT JOIN` 在机上料记录 |
| 2 | `AND DATEDIFF(MINUTE, a.CreateDate, GETDATE()) < 120` | 这是"超时"语义；本清单要**全量异常**，与上料多久无关 | 不加时间条件 |
| 3 | `SELECT TOP 1 @MOId ... ORDER BY CreateDate DESC` 靠最近一条上料记录猜工单 | 实测单线在线料可对应 2,000+ 工单，这个猜法不可靠 | 工单由界面直接传入 `@MOId` |

另：该过程用 `RIGHT(c.MOName, 10)` 截成 10 位，本清单按口径输出 12 位 `MO.MOName`。

### 5.2 改造 2 个（正式库在线过程，风险最高）

| 过程 | 插入位置 | 改动量 |
|---|---|---|
| `PDA_SMTCheckMLotInput` | L1681 之后（站位校验通过、错料校验之前） | 新增一段门禁判定块 + 一次只读查询 |
| `PDA_SMTCheckMLotInput2` | L1440 之后 | 同上 |

改造约束（`stored-procedure-rules`）：

- 门禁判定块**独立封装**为一段内联逻辑，不新增事务、不改原有 TRY/CATCH 结构、不动原有 `RETURN -1` 语义。
- 判定只读，不取号、不写库、不加锁提示；`MOLotOnRecord` 等大表引用一律带 `WITH (NOLOCK)`（与现有代码风格一致）。
- 失败必须 fail-open：门禁自身出异常时**放行并记一条日志**，不能因为门禁挂了把产线锁死。
- 改前先 `proc_tool.py get` 备份当前定义到 `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/<过程名>.rollback.sql`，改完 `put --dry-run` → `put` → 查 `OBJECT_DEFINITION` 确认生效。

### 5.3 影子模式

影子模式下，门禁判定命中拦截条件时**只写一条影子日志**（记 `MOId / MachineNumber / SLotNO / 命中原因 / 发生时间`），不 `RETURN -1`。影子日志表：

`SMTKittingGateShadowLog`（日志表）：`SMTKittingGateShadowLogId BIGINT IDENTITY`、`MOId`、`MachineNumber`、`SLotNO`、`ReleaseId`、`AbnormalCount`、`HitReason`、`Operator`、`CreateDate`；索引 `(CreateDate DESC)`、`(MachineNumber, CreateDate DESC)`。

用于在正式拦截前量化"本会被拦多少、拦的是不是合理场景"。

---

## 6. 移动对象与界面配置

### 6.1 `MobileObject` 新增 1 行

| 字段 | 值 |
|---|---|
| `MobileObjectId` | 新 ID（按 `MBO` 规则生成） |
| `MobileObjectName` | `SMTKittingAudit` |
| `MobileObjectDesc` | **`（新）SMT套料检查`** ← 界面显示这一列 |
| `ColumnCount` / `FieldWidth` / `FieldSpace` | `3` / `76` / `1`（照抄 `MBO1000000Y5`） |
| `MsgCount` | `5`（照抄） |
| `AccessCode` | **品质专用权限码**（客户确认 PDA 端也会出现此按钮，靠这个收口） |
| `IsActivity` | `1` |

### 6.2 `MobileObjectMethod` 新增 3 行

| 序 | 方法名 | `SQLDoTxn` | `RefreshGridParameter` | 用途 |
|---|---|---|---|---|
| 01 | `KittingScan` | `PDA_SMTKittingAudit`（`@Command='SCAN'`） | — | 扫机台 → 全量比对 → 有异常即落 NG |
| 02 | `KittingOK` | `PDA_SMTKittingAudit`（`@Command='OK'`） | — | 异常清零后点 OK → 全放行 |
| 03 | `AbnormalList` | `PDA_SMTKittingAbnormalListDoMethod` | **`SLotNOList`** | 异常明细清单 |

`RefreshGridParameter = 'SLotNOList'` 是结果集绑定到表格的开关（参照 `MBO10000011G` / `MBOM0000019P`）。只配方法名不配它，数据查得出来但表格空白。

三个方法的 `AccessCode` 同为品质专用码。

### 6.3 `MobileObjectParameter` 新增

**按新过程的实际入参定义**（不照抄 `MBO1000000Y5` 的 22 行）：

| 参数名 | 说明 |
|---|---|
| `MOName` | 工单号（输入） |
| `MOId` | 工单 ID |
| `ProductId` / `ProductName` | 产品 |
| `Side` | 面别，下拉 `SMTMountSide_ViewList` |
| `MachineNumber` | 机台号（扫描输入） |
| `MachineModel` | 机型 |
| `Operator` | 操作员 |
| `SMTMountId` / `SMTMountName` | 贴片表（过程回填，不手输） |
| `AbnormalCount` | 本次异常数，客户端据此决定 OK 键是否可点 |
| `SLotNOList` | 异常清单结果集（`IsGrid = 1`） |

### 6.4 `OrDroid_MobileObject` 新增 1 行

| 字段 | 值 |
|---|---|
| `OrDroidPluginId` | `OD0100000005`（与 ABNOR、原套料检查同组） |
| `MobileObjectId` | 6.1 生成的新 ID |
| `MobileObjectSequence` | **`'25'`**（该组现最大 `24`，追加为末位） |

**副作用须知**：`OrDroid_MobileObject` 是 PDA 端与 MES 端共用表，挂到该组后 PDA 上也会出现该按钮。客户已确认接受，用 `AccessCode` 收口到品质账号。

### 6.5 明确不做

- 不新建 `SysPlugIn`，不改 `SysMenu`（ABNOR 的菜单项、顺序、权限一律不动）
- 不改 `MBO1000000Y5`、`MBO10000011G`、`MBO100000020`、`MBO100000053` 的任何一行
- 不改 `PDA_SMTOnLineVerify`
- 不建 `SysObject` 以外的元对象登记（只有两张业务表需要登记）

---

## 7. 报表与推送

### 7.1 MES 报表（查询元对象）

参照实测模板 `MTD1000001SV` / `SMTCheck`（`SysMetadata` + `SysMetadataFieldGroup` + `SysMetadataQuery` + `SysMetadataMethod`，取数过程 `SMTCheckQueryDoMethod`）。

三层报表：

| 层 | 内容 | 取数 |
|---|---|---|
| L1 核对流水 | 班次、机台、工单、面别、确认人、确认时间、结论、异常数、闭环状态 | `PDA_SMTKittingAuditQuery_DoMethod` |
| L2 未闭环 NG | 点过 NG 未点 OK 的清单：机台、站位、异常数、首次 NG 时间、已等待时长 | 同上（`ClosureStatus = 1`） |
| L3 按班汇总 | 每班扫描台数、NG 台数、闭环率、平均等待时长 | 同上（聚合） |

`SysMetadataMethod` 配两个按钮：查询、按班推送取数。

**人名的取法**：表里只存工号（页面参数），**不存姓名，也不关联人员表**。报表的「确认人」列直接显示工号；系统来源的行（`ConfirmOperator = 'SYSTEM'`）显示"系统自动刷新"。

### 7.2 推送

- 触发：按班（07:30 / 18:30 后首次作业时）+ 手动按钮
- 内容：本班 NG 明细汇总、未闭环项、等待超时的机台
- 通道：企业微信群（复用 MES 现有消息推送能力，具体通道在实施阶段按现有同类推送实现对齐）

### 7.3 配置项（`SysParameter`，4 项）

| 参数名 | 默认 | 说明 |
|---|---|---|
| `SMTKittingGateEnabled` | `0` | 门禁总开关。`0` = 完全回到现状 |
| `SMTKittingGateShadowMode` | `1` | 影子模式。`1` = 只记录不拦截 |
| `SMTKittingGateResetTimes` | `07:30,18:30` | 班次重置时点 |
| `SMTKittingGateAccessCode` | 客户指定 | 品质权限码（同时写进 `MobileObject.AccessCode` 与方法 `AccessCode`） |

---

## 8. 灰度与回退

| 阶段 | 内容 | 风险 | 出口条件 |
|---|---|---|---|
| **P0** | 三张表 + `SysObject` 登记；两个上料过程的备份与改造脚本 | 无 | 表建成，过程改动只落脚本不执行 |
| **P1** | `PDA_SMTKittingAudit`（只读比对，不写状态）+ `PDA_SMTKittingAbnormalListDoMethod` | 无 | 在测试库用同一台机与原逐位扫结果逐站比对一致 |
| **P2** | 移动对象 + 3 方法 + 异常清单，挂 `OD0100000005` 末位，**仅 1~2 条线的品质试用** | 低（原对象全程不动） | 品质确认清单与老工具一致；并行 ≥2 周 |
| **P3** | 门禁接入，**影子模式**（只写影子日志不拦截） | 低 | 影子日志跑满 1~2 周，统计误伤面 |
| **P4** | 正式开启拦截（总开关切换） | 中 | 品质响应时限就位，回退演练已做 |

**P3 不可跳过**。直接上拦截的第一天就可能停线。

**回退**（分钟级，零代码动作）：

1. `SysParameter.SMTKittingGateEnabled = '0'` → 门禁全部放行
2. `MobileObject.IsActivity = 0`（或删除 `OrDroid_MobileObject` 那一行）→ 界面按钮消失
3. 三张新表独立，不影响现有业务
4. 两个上料过程若需彻底还原 → 用 `*.rollback.sql` 覆盖回滚

---

## 9. 验收标准

| # | 场景 | 期望 |
|---|---|---|
| 1 | 未纳管机台上料 | 放行，无提示 |
| 2 | NG 后正常站位上料 | 拦截，提示"仅允许处理异常站位" |
| 3 | NG 后异常站位上料 | 放行（修复通道） |
| 4 | 异常清零后点 OK | 成功，状态 = 2 |
| 5 | 异常未清零强行点 OK | 拒绝 |
| 6 | 换料入口（`Input2`）在 NG 期间 | 同样被拦，不能绕过 |
| 7 | 贴片表更换后 | 绿灯自动失效，回到未纳管 |
| 8 | 换工单后 | 状态不继承，新工单未纳管 |
| 9 | 总开关关闭 | 完全回到现状 |
| 10 | 07:30 前扫的 OK，07:31 上料 | 放行（状态已过期） |
| 11 | 07:31 扫的 NG，18:29 上料 | 拦截（仍在当前班次内） |
| 12 | 18:29 扫的 NG，18:31 上料 | 放行（已跨重置点） |
| 13 | 品质某班未扫描 | 该班全机台不受管控，不影响生产 |
| 14 | 点 NG 后无人点 OK，跨过 07:30 | 报表仍能看到那条 NG 行，异常数不变，闭环 = 未闭环 |
| 15 | 点 NG 后又点 OK | NG 行仍在报表里，闭环转"已闭环"，OK 另起一行 |
| 16 | 报表「确认人」列 | 人工显示"工号 姓名"，重置显示"系统自动刷新"，不混淆 |
| 17 | 同一键同班次连点两次 NG | 写两行，不合并，`RoundNo` 递增 |
| 18 | 品质只扫机台号，全程不扫批号 | 一次返回该机台全部站位结论与全部异常清单，与老插件逐位扫结果逐站一致 |
| 19 | 换一台 PDA / 清缓存后重扫同一机台 | 结果与上次完全一致（新对象不依赖会话累积参数） |
| 20 | 同一机台连扫两次 | 结论稳定，不产生重复状态行，不重复写明细 |
| 21 | 存在缺 `MachineNumber`/`Side` 的上料记录 | 该站位归入"记录缺机台/面别"，**不计入异常数、不触发 NG**，并在表头提示数量 |
| 22 | 影子模式开启时命中拦截条件 | 上料正常通过，同时写一条影子日志 |

---

## 10. 风险与已知代价

| # | 风险 | 性质 | 处置 |
|---|---|---|---|
| 1 | NG 期间正常站位换盘/续料被拦 | **客户已确认接受的管理代价** | 影子模式量化影响面；品质响应时限需排班承诺 |
| 2 | 管控覆盖率 = 品质每班到岗率；漏扫班全机台不受管控 | 设计特性 | 写进品质岗位职责 |
| 3 | `MOLotOnRecord` 7.7% 记录缺机台/面别 | 数据质量 | 类型 4 单列不判 NG + 表头提示 |
| 4 | 改两个正式库在线过程 | 技术风险 | 备份 + 影子模式 + 总开关 + 回退脚本 |
| 5 | 贴片表无法按机台定位，扫描侧只能靠产品+面别+机型 | 定位精度 | `MOId` 有值时优先精确匹配；`MachineModel` 100% 填充，可用 |
| 6 | `MobileObjectSequence` 为 `char(2)`，超过 99 需扩列宽 | 容量 | 当前 25，短期不触及 |

---

## 11. 待确认项

| # | 事项 | 找谁 | 是否阻塞 | 默认处理 |
|---|---|---|---|---|
| 1 | `SysParameter` 里新增 4 项配置的读写方式与权限码具体值 | 客户 / IT | 否 | 品质权限码先留占位，联调前填 |
| 2 | MES 端是否按 `MobileObject.AccessCode` 过滤按钮 | IT | 否 | 若不过滤，改为按账号在过程内二次拦截 |
| 3 | `MobileObjectSequence='25'` 是否真排末位、`char(2)` 上限如何处理 | IT | 否 | 不成立则改序号；必要时新开一组 |
| 4 | 企业微信推送群的通道与接收人 | 客户 | 否 | 报表先做，推送按现有同类实现对齐 |

---

## 12. 交付物

```text
tasks/jiban-mes-prod/dev/smt-kitting-release-gate/
├── plan.md                                  本文件
├── README.md                                交付说明与执行顺序
├── ddl/
│   ├── SMTKittingRelease_MTable.sql         业务表 + 序列 + SysObject 登记
│   ├── SMTKittingReleaseItem_MTable.sql     业务表 + 序列 + SysObject 登记
│   └── SMTKittingReleaseLog_MTable.sql      日志表
├── proc/
│   ├── PDA_SMTKittingAudit.sql              扫描比对 / OK / 查询
│   ├── PDA_SMTKittingAbnormalListDoMethod.sql
│   ├── PDA_SMTKittingAuditQuery_DoMethod.sql
│   ├── SMTKittingAuditPush_DoMethod.sql
│   ├── PDA_SMTCheckMLotInput.patch.sql      门禁改造（含 rollback）
│   ├── PDA_SMTCheckMLotInput.rollback.sql   改前备份
│   ├── PDA_SMTCheckMLotInput2.patch.sql
│   └── PDA_SMTCheckMLotInput2.rollback.sql
├── config/
│   ├── MobileObject.insert.sql              移动对象 / 方法 / 参数 / 挂载 4 段
│   ├── SysParameter.insert.sql              4 项配置
│   └── SysMetadata_Report.insert.sql        三层报表元数据
└── test/
    └── 验收用例对照表.md
```

---

## 13. 实施顺序

| 步 | 动作 | 环境 | 产出 |
|---|---|---|---|
| 1 | 建三张表 + 登记元对象 | 测试库先建，正式库按授权执行 | `ddl/*.sql` |
| 2 | 写 4 个新过程，先只读比对 | 测试库 | `proc/*.sql` |
| 3 | 门禁改造（备份 → 改 → dry-run → put → 验证 `OBJECT_DEFINITION`） | 测试库 | `proc/*.patch.sql` + `*.rollback.sql` |
| 4 | 移动对象与挂载配置 | 测试库 | `config/MobileObject.insert.sql` |
| 5 | 单机台全流程联调，与老工具逐站比对 | 测试库 | 验收用例 1~9 |
| 6 | 报表 + 推送 | 测试库 | `config/SysMetadata_Report.insert.sql` |
| 7 | 正式库建表 + 过程 + 配置（需用户授权） | 正式库 | 交付执行记录 |
| 8 | 1~2 条线试用（并行期 ≥2 周） | 正式库 | 试用记录 |
| 9 | 影子模式 1~2 周 | 正式库 | 影子日志统计 |
| 10 | 正式开启拦截 | 正式库 | 拦截统计与复盘 |

工作量粗估（仅供排期参考，不含品质侧流程落地）：数据模型 1.5 人日、新过程 3 人日、门禁改造 2 人日（含影子模式）、界面配置 1.5 人日、报表推送 2.5 人日、测试联调 3 人日，合计约 **13~15 人日**（不含跨环境执行等待与客户侧试用周期）。
