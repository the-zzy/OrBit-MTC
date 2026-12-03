/* ============================================================
 * 老化柜负载维保统计 —— 文案 SysText（幂等）
 *
 * ⚠️ 不用 dbo.SysTextSaveModuleValue：它在**同一批次里连续调用会取号撞主键**
 *    （PK_SysText 重复值 STX10000D9BN，实测报错「违反 PRIMARY KEY 约束」）。
 *    改成直接 INSERT + 由 config/gen_config.py 按目标库实时算 ID（{{STX_ID1..8}}）。
 *
 * 只写**本功能自己新增**的 8 条翻译：
 *   元对象名 / 两个按钮 / LoadCode / 换列名后的四个列名
 *
 * ⚠️ 其余列名（AssetNum、DateFrom、DateTo、Descriptionx、RepairCount、
 *    ScrapReason、Operator、PersonName）用的是**全库公共翻译**，本脚本不碰。
 *    原来的 ScrapCount / ReplaceCount / OpType / OpTime 因公共表头是
 *    「空」「替代料」「出/入」「空」，已**换列名**为 MaintScrapCount /
 *    MaintReplaceCount / MaintOpType / MaintOpTime，公共翻译保持原样不动。
 * ============================================================ */

SET NOCOUNT ON;

/* 元对象名 */
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextModule = N'AgingCabinetLoadMaintStats' AND ISNULL(Text1, N'') = N'AgingCabinetLoadMaintStats')
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
        ('STX10000D9CK', N'[Public Text]', N'AgingCabinetLoadMaintStats', N'', N'AgingCabinetLoadMaintStats', N'老化柜负载维保统计', NULL, NULL, NULL, NULL, NULL, NULL, GETDATE(), 0);

/* 两个按钮 */
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextModule = N'MaintSummary' AND ISNULL(Text1, N'') = N'MaintSummary')
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
        ('STX10000D9CL', N'[Public Text]', N'MaintSummary', N'', N'MaintSummary', N'汇总查询', NULL, NULL, NULL, NULL, NULL, NULL, GETDATE(), 0);

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextModule = N'MaintDetail' AND ISNULL(Text1, N'') = N'MaintDetail')
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
        ('STX10000D9CM', N'[Public Text]', N'MaintDetail', N'', N'MaintDetail', N'明细查询', NULL, NULL, NULL, NULL, NULL, NULL, GETDATE(), 0);

/* 本功能新增的查询条件列名 */
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextModule = N'LoadCode' AND ISNULL(Text1, N'') = N'LoadCode')
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
        ('STX10000D9CN', N'[Public Text]', N'LoadCode', N'', N'LoadCode', N'负载编码', NULL, NULL, NULL, NULL, NULL, NULL, GETDATE(), 0);

/* 换列名后的四个列名（自备文案，不动公共翻译） */
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextModule = N'MaintScrapCount' AND ISNULL(Text1, N'') = N'MaintScrapCount')
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
        ('STX10000D9CO', N'[Public Text]', N'MaintScrapCount', N'', N'MaintScrapCount', N'报废次数', N'报废次数', NULL, NULL, NULL, NULL, NULL, GETDATE(), 0);

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextModule = N'MaintReplaceCount' AND ISNULL(Text1, N'') = N'MaintReplaceCount')
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
        ('STX10000D9CP', N'[Public Text]', N'MaintReplaceCount', N'', N'MaintReplaceCount', N'更换次数', N'更换次数', NULL, NULL, NULL, NULL, NULL, GETDATE(), 0);

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextModule = N'MaintOpType' AND ISNULL(Text1, N'') = N'MaintOpType')
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
        ('STX10000D9CQ', N'[Public Text]', N'MaintOpType', N'', N'MaintOpType', N'操作类型（维修/报废/更换）', NULL, NULL, NULL, NULL, NULL, NULL, GETDATE(), 0);

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextModule = N'MaintOpTime' AND ISNULL(Text1, N'') = N'MaintOpTime')
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES
        ('STX10000D9CR', N'[Public Text]', N'MaintOpTime', N'', N'MaintOpTime', N'操作时间', NULL, NULL, NULL, NULL, NULL, NULL, GETDATE(), 0);

/* 回读判据 */
SELECT TextModule, Text1, Text2 FROM dbo.SysText WITH(NOLOCK)
WHERE TextModule IN (N'AgingCabinetLoadMaintStats', N'MaintSummary', N'MaintDetail', N'LoadCode',
                     N'MaintScrapCount', N'MaintReplaceCount', N'MaintOpType', N'MaintOpTime')
ORDER BY TextModule;
