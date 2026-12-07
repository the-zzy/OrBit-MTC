# 套模扫描报「对应S工单 001011284793」与条码工单 1011284792 不一致

- 环境：基板 MES 正式（jiban-mes-prod，172.16.9.111 OrBitXIZC）
- 现象：深圳基板产线 套模扫描（TemplateMatchingScan，工号 1001460，线体 D14）扫条码 `515T2F2DXM14/1011284792-08049` 报错：
  `此套模【DGHG3142F2DX-A-00085】对应S工单【MOD10000KIKB//001011284793】只在料号【303T0001095,303T0001096,KG303T0001095,KG303T0001096】上使用，此工单Bom清单不包含【...】，请检查!`
  现场认为条码工单是 1011284792，报错却指向 1011284793，套模无法扫描。
- 时间点：客户端日志 14:48:21 获取工单 001011284792 成功 → 14:48:48 获取工单 001011284786 成功 → 14:49:06 报错。

## 一、结论（根因）

服务端套模校验过程 `dbo.Txn_TemplateMatchingScanDoMethod` 反查「S 工单」的那条 SQL **不唯一**，在库里能命中两条工单，变量赋值时取了 001011284793，而条码上的 S 工单 001011284792 只是恰好没被取到的那一条。

### 1. 涉及的数据

| 对象 | MOName | MOId | 料号 | 数量 | MOSequence | SOName | ERP状态 | ModifyDate |
|---|---|---|---|---|---|---|---|---|
| 扫到的工单（客户端显示） | 001011284786 | MOD10000KIK4 | 515T2F2DXM14 | 10010 | 20101799730010 | 2010179973 | 已释放 | 2026-12-03 11:23 |
| 条码工单（现场认为正确） | 001011284792 | MOD10000KIKA | 515T2F2DXS14 | 10010 | 20101799730010 | 2010179973 | 技术实现 | 2026-12-06 22:32 |
| 报错指向的工单 | 001011284793 | MOD10000KIKB | 515T2F2DXS14 | 10010 | 20101799730010 | 2010179973 | 已释放 | 2026-11-28 09:59 |

套模 `DGHG3142F2DX-A-00085`（ToolManageId TM0100001UVS，ToolModel `DGHG3142F2DX-A/02`）挂的料号（ToolManageItem）：303T0001095、303T0001096、KG303T0001095、KG303T0001096。

### 2. 过程里的判定链（`Txn_TemplateMatchingScanDoMethod`）

1. 用客户端传来的工单号取 M 工单：工单号 001011284786 → 料号 `515T2F2DXM14`、数量 10010、MOSequence 20101799730010、SOName 2010179973。
2. `RIGHT(@ProductName,4) LIKE '%M%'` 命中（`XM14`），进入「找对应 S 工单」分支；`ProdcutConvert('515T2F2DXM14','S')` = `515T2F2DXS14` → ProductId `PRD10000MGWK`。
3. 反查 S 工单（**问题点**）：

   ```sql
   SELECT @Smoid=MOId,@S_MoName=MOName FROM MO WITH(NOLOCK)
   WHERE MO.ProductId=@SPrdnameId AND MO.MOQtyRequired=@MoQty
     AND MO.MOSequence=@MOSequence AND SoName=@SoName
   ```

   这四个条件在库里同时命中 **001011284792 和 001011284793**（料号/数量/序列/SO 全同，只有 ERP 状态和 ModifyDate 不同）。语句没有 `TOP 1`、没有 `ORDER BY`，两个标量变量按引擎返回顺序被逐行覆盖，最终取到 MOD10000KIKB / 001011284793。

4. 套模料号校验：`NOT EXISTS (SELECT 1 FROM MOItem m JOIN #ToolManageTemp t ON t.ProductId=m.ProductId WHERE m.MOId=@Smoid)`
   - 对 **001011284793**：MOItem 只有 1 行（本体 515T2F2DXS14，LineSequence 0000），**不含 303T0001095 / 303T0001096** → 判定不通过 → 报出 001011284793，即现场看到的现象。
   - 若取到 **001011284792**：MOItem 中确有 303T0001095（MOI1000JK7DW）与 303T0001096（MOI1000JK7DX），校验可过（过程不判 DeleteFlag）。

### 3. 数据侧还存在的问题（需业务确认，不是本次报错的直接原因）

- 001011284792（技术实现）的 147 条 BOM 明细在 2026-12-06 22:32:13 被**整批置为 DeleteFlag='X'**，只剩本体行；`MOItemLog` 无对应记录。
- 001011284793（已释放）本身就只有本体行，没有 303T0001095 等明细。
- 即：两个 S 工单的 BOM 都不完整，区别只是 4792 明细「存在但被标记删除」、4793 明细「根本不存在」。

### 4. 为什么现场看到的报错工单是「服务器猜的」而不是「条码上的」

客户端日志先取到 001011284792、再取到 001011284786（001011284786 的 BOM 第 0015 行就是 515T2F2DXS14，说明客户端是按「S 工单 → 反查含它的 M 工单」的方式展示界面）。但服务端过程不用客户端算出的 S 工单，而是从 M 工单重新反查一遍，两边口径不一致，界面显示工单与报错工单因此对不上。

## 二、修复方向（2026-12-07 已按方案 C 发布）

优先级从高到低：

1. **让 S 工单反查唯一**（治本，改过程）。可选口径：
   - a) 直接用客户端/条码带来的 S 工单，不再反查；
   - b) 反查加 `TOP 1` + 明确排序（如优先「BOM 中含该套模料号」「数量相同」「MOId 最小/与扫码流水绑定」）；
   - c) 反查条件加上能区分两条工单的业务字段（如 ERP 状态或工单对应料号行），并在命中多条时直接报错而不是随机取一条。
2. **修数据**：确认在产的 S 工单到底是 001011284792 还是 001011284793；若在产是 4792，需要把 2026-12-06 被置 `DeleteFlag='X'` 的 147 条 BOM 明细恢复，并补齐 4793 的明细（或反之）。
3. **改报错文案**：把「服务器反查出来的 S 工单」与「当前扫码工单」都带上，避免现场误解成系统认错工单。

### 已发布的最小改动（方案 C）

在反查 SQL 上加工厂条件，与 `dbo.SMMOConvert` 的配对口径一致：

```sql
-- 主查（原 4 条件）与退路分支都追加
AND MO.FactoryId = @FactoryId     -- @FactoryId 取自 M 工单
```

- 效果：001011284786（FAC10000001A）只命中同厂 001011284792，跨厂的 001011284793 不再参与。
- 未动：退路分支「无数量条件 + 无 ORDER BY 的 TOP 1」这一既有设计缺陷；同厂多候选的情况仍可由业务规则另行唯一化。
- 交付与回滚：`tasks/jiban-mes-prod/dev/template-matching-scan-s-order-lookup/`（含 STATUS.md）。

## 三、待确认 / 未完成

- [ ] 客户端 TemplateMatchingScan 插件/服务端取工单的具体实现未读（仓库内未定位到源码），因此「客户端拿到 001011284792 后是否已把它传给套模过程」未核实。
- [ ] 001011284792 的 BOM 明细为何在 2026-12-06 22:32 被整批标删未查清（MOItemLog 无记录；MOItemChangeLog 里只有该工单的领料记录，未见 BOM 变更）。
- [ ] 4792 / 4793 哪一个是在产 S 工单，需现场或计划确认（4792 技术实现、4793 已释放；同料号同数量同 SO 并存本身就是异常数据）。
- [x] 过程修改已在测试库部署、回滚演练，并于 2026-12-07 发布到正式库（见交付目录 STATUS.md）。
- [ ] 同厂多候选（退路 TOP 1 无排序）仍需业务规则唯一化，另立变更。
- [ ] 8 个 M 工单由「成功」变为「报缺单」需业务确认（其 S 工单补齐或声明免扫）。

## 四、可复现的核对 SQL（只读，已在正式库跑过）

```sql
-- 1) 复现「不唯一」：同一组条件命中两条 S 工单
SELECT MOId, MOName, MOERPStatus, MOQtyRequired, MOSequence, SOName, ModifyDate
FROM dbo.MO WITH(NOLOCK)
WHERE ProductId='PRD10000MGWK' AND MOQtyRequired=10010
  AND MOSequence='20101799730010' AND SOName='2010179973';

-- 2) 两个候选工单的 BOM 明细行数对比（001011284792 明细在但 DeleteFlag='X'；001011284793 只有本体）
SELECT m.MOName, i.MOItemId, i.LineSequence, p.prdname, i.DeleteFlag, i.ModifyDate
FROM dbo.MOItem i
JOIN dbo.MO m ON m.MOId=i.MOId
LEFT JOIN dbo.Product p ON p.ProductId=i.ProductId
WHERE i.MOId IN ('MOD10000KIKA','MOD10000KIKB')
ORDER BY m.MOName, i.LineSequence;

-- 3) 套模挂的料号
SELECT t.ToolNumber, t.ToolModel, p.prdname
FROM dbo.ToolManage t
LEFT JOIN dbo.ToolManageItem i ON i.ToolManageID=t.ToolManageId
LEFT JOIN dbo.Product p ON p.ProductId=i.Productid
WHERE t.ToolManageId='TM0100001UVS';
```
