# 锡膏设备网关 API 过程评审（API_GetSolderData / API_UploadSolderData）

- 库：jiban-mes-prod（基板正式，172.16.9.111 / OrBitXIZC）
- 对象：`dbo.API_GetSolderData`、`dbo.API_UploadSolderData`
- 定位：设备调用网关 → 编排（ESB/BP+WG）→ 调本存储过程，对接锡膏设备
- 源码快照：`library/jiban/_procedures/API_GetSolderData.sql`、`library/jiban/_procedures/API_UploadSolderData.sql`
- 库内 modify_date：Get = 2026-12-10 11:00；Upload = 2026-10-12 18:01
- 横向对照：`var/procs/jiban-mes-prod/API_GetVendorDeliveryItem.sql`、`API_UploadPanelBindingData.sql`（同族写法）

---

## 一、结论

| 问题 | 严重度 | 位置 |
|---|---|---|
| Upload 是空壳：只往 xml_tmp 落报文就返回「上传成功」，没有任何业务落库 | 阻断 | `API_UploadSolderData.sql:34` |
| Get 存在性校验查 A 表、取数查 B 表，口径不一致，会返回「成功 + 空结果集」 | 阻断 | `API_GetSolderData.sql:42-53` |
| 错误码缺失：只有中文字面量，注释承诺「支持多语言」但无语言参数、无错误码，设备端只能匹配字符串 | 高 | 两个过程全部 `@I_ReturnMessage` |
| `@LotSN NVARCHAR(50)` 与列 `nvarchar(100)` 宽度不一致，长条码被截断 | 高 | `API_GetSolderData.sql:17` |
| xml_tmp 是超大表，两个过程每次调用都 INSERT 一行，且只有 ID 聚簇索引 | 高 | `API_GetSolderData.sql:25`、`API_UploadSolderData.sql:23` |
| READ UNCOMMITTED 读库存 → 脏读，刚入库未提交的条码会被误判「不存在」 | 中 | `API_GetSolderData.sql:13` |
| Upload 无幂等、无字段解析，设备重传无法识别重复 | 中 | `API_UploadSolderData.sql:34` |
| Get 未做多行处理，LotSN 可能对应多个 ProductId，返回多行而网关通常取首行 | 中 | `API_GetSolderData.sql:50-53` |
| 无接口注册项：SysParameter 里搜不到对应网关配置 | 中 | — |
| CATCH 把 ERROR_MESSAGE 原样回吐给外部设备 | 中 | 两个过程 CATCH 段 |
| 末尾多余 `RETURN 0`（CATCH 后不可达） | 低 | 两个过程末行 |

---

## 二、逐条说明

### 1. Upload 没有落库（阻断）

```sql
INSERT INTO dbo.xml_tmp ( xmlcol, TriggerProcedure, CreateDate ) VALUES ( @InputParParameter, ... );
...
SET @I_ReturnMessage = 'ServerMessage:数据上传成功！';
RETURN 0;
```

上传的锡膏数据（条码、批次、有效期、用量、回温记录等）只进了报文暂存表，业务表没有任何写入。对比同族 `API_UploadPanelBindingData`：它解析 `$.UnitList` 并写入 `dbo.DataChainAssembly`。Upload 目前是「先按模板复制，未实现业务」。

### 2. Get 的校验表与取数表不一致（阻断）

```sql
IF NOT EXISTS ( SELECT 1 FROM dbo.WW_RMInventory WHERE LotSN = @LotSN )  -- 校验表
...
SELECT a.LotSN, b.prdname, a.ProductionDateCode, a.ProductionLotNO
FROM dbo.VendorDeliveryItemLot a INNER JOIN dbo.Product b ...            -- 取数表
```

- 校验过 → 取数表查不到 → 返回码 0、提示「锡膏信息获取成功！」，但结果集为空。设备端拿到「成功」却拿不到锡膏信息，最难排查的一类问题。
- 校验不过 → 但条码其实在 VendorDeliveryItemLot 里（库存已出库/未入库存），直接判「不存在」。

已核：两表均有 `IX_..._LotSN` 非聚簇索引，LotSN 走索引 seek。抽样 `X26…` 系列 LotSN 在两表同时存在（`WW_RMInventory.LotQty` 有值），所以「同时存在」是常态，但代码仍允许只在一侧存在。

### 3. 错误码 / 多语言（高）

两个过程只用中文字面量：

```
'ServerMessage:参数[InputRequest]不能为空！'
'ServerMessage:参数[LotSN]不能为空！'
'ServerMessage:锡膏条码['+@LotSN+']在系统中不存在！'
```

注释写着「返回的信息,支持多语言」，但过程没有语言入参、没有错误码字段。设备端（锡膏设备固件/上位机）要分支处理只能整串匹配中文，改一个字就失效。同族 `API_GetVendorDeliveryItem` 也是同样问题，属于家族级缺陷，建议一起整改。

### 4. LotSN 宽度截断（高）

- 变量：`DECLARE @LotSN NVARCHAR(50)`
- 库列：`VendorDeliveryItemLot.LotSN` / `WW_RMInventory.LotSN` 均为 `nvarchar(100)`

超过 50 字符的条码在赋值时被截断，随后按截断值做索引 seek → 可能命中错误记录，或误判「不存在」。锡膏条码若带厂商长前缀或含附加段（有效期/罐号拼接）很容易超 50。

### 5. xml_tmp 写入压力（高）

- 表规模：hook 判定为 P1 大表（320 万行 / 10 GB）；我按 `sys.partitions` 口径算到约 960 万行、累计分配 80 GB（两种口径都指向「超大表」）。
- 结构：`ID int IDENTITY` 聚簇主键，`xmlcol nvarchar(max)`，**没有 CreateDate / TriggerProcedure 索引**。
- 两个过程每次调用无条件 INSERT 一行，存整份 JSON 报文（LOB）。
- 后果：
  - 并发设备调用会持续顶高这张表的写入量与 LOB 空间；
  - 想按时间清理只能全表扫（无时间索引），运维成本高；
  - 报文留存没有保留策略，属于长期膨胀。

建议：加 `CreateDate` 非聚簇索引 + 定时归档/清理；或报文日志与业务落库解耦，单独建窄表。

### 6. READ UNCOMMITTED 脏读（中）

`SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED` + 读 `WW_RMInventory`。锡膏刚收货入库尚未提交时，设备查询会被判「锡膏条码不存在」。设备侧是实时交互，撞上概率不低。建议改成 READ COMMITTED（默认）并给单条查询。

### 7. Upload 幂等与字段解析（中）

无任何 JSON 字段解析，也没有唯一键/时间窗判重。设备断线重传同一份报文，将来补落库时必然出现重复记录。建议一开始就定幂等键（设备流水号 / 条码 + 时间戳），并在过程内做存在性判断。

### 8. Get 多行（中）

`VendorDeliveryItemLot` 同一 LotSN 理论上可对应多行（不同 ProductId）。当前 `INNER JOIN Product` 还会因 Product 缺失丢行。返回值应显式限定（TOP 1 + ORDER BY，或明确返回多行并给排序）。

### 9. 接口注册缺失（中）

`SysParameter` 中搜 `Solder` 只命中 `[MOBILETXN:SolderPutUpLinePda]`（一个 PDA 事务页），没有这两个 API 的网关/编排注册项。也就是说**过程本身在库里，但网关侧未挂载**——设备打通还差编排配置这一步。

### 10. CATCH 回吐内部错误（中）

```sql
SET @I_ReturnMessage = 'ServerMessage:过程执行失败，失败原因[' + ERROR_MESSAGE() + ']！';
```

把 SQL 内部错误（含表名、列名、可能含数据片段）直接返回给外部设备。应对外只回错误码 + 泛化文案，详细原因写内部日志。

### 11. 末尾多余 RETURN（低）

两个过程 `END CATCH;` 之后还有一句 `RETURN 0;`，不可达，无害但会误导维护者以为 CATCH 之后还会走成功路径。

---

## 三、同族对照结论

同族写法（`API_GetVendorDeliveryItem` / `API_UploadPanelBindingData` / `API_VendorUploadSNInfo`）共性：

1. 统一用 `@I_ReturnMessage OUTPUT` + `@InputParParameter NVARCHAR(MAX)` 两个参数 → 编排侧契约一致，这点是好的；
2. 统一「参数空 → INSERT xml_tmp → ISJSON → 解析 → 校验 → 返回」，模板化程度高；
3. 共同缺陷：无错误码、无多语言、CATCH 回吐内部信息、xml_tmp 无索引无清理、`API_GetVendorDeliveryItem` 连 TRY/CATCH 都没有。

要改建议成族改，别只改锡膏这两个。

---

## 四、待确认 / 未完成

- [ ] 锡膏设备侧实际需要的字段清单与业务落库目标表（Upload 该写哪张表：锡膏使用记录？标签打印？回温/效期台账？）——需求方未给。
- [ ] 上传报文的 JSON Schema（现有代码一个字段都没解析）。
- [ ] 网关侧（BP+WG / ESB 编排）的注册与透传配置：库内找不到对应注册项，需确认是否在别的库或平台侧维护。
- [ ] xml_tmp 的保留策略与清理作业归属（本库 msdb 作业未查到引用 xml_tmp 的清理任务，跨库作业不可查）。
- [ ] `VendorDeliveryItemLot` 与 `WW_RMInventory` 在锡膏口径上是否本应一致（校验表与取数表到底该用哪一张，需业务确认）。
- [ ] 锡膏条码实际长度分布（确认是否真有超过 50 字符的条码）。
- [ ] 错误码字典：是否随本次一起定义（建议 `SOLDER_01/02/03...` + 中英文案）。
- [ ] 是否连同同族 API 一起整改（范围确认）。
