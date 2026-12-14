
/* ============================================================================
   第 1 步：改造过程定义（ALTER）
   版本标注：[V6] = 本过程第 6 次定制（V3/V4/V5 为历史定制，见过程内注释）
   ============================================================================ */
CREATE PROCEDURE [dbo].[OverdueMaterialRecheckBatchTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- OrBit-MetaObject engine 生成，V5 定制：
	--   检验状态中文化 + 按检验结果着字体色 + 新增 MESID + 隐藏 8 个技术字段
	-- V6 定制（2026-11-17）：
	--   增加「物料类别」列，取值 dbo.ProductTypeSTD.ProductTypeName
	--   （料号 → Product.ProductTypeSTDID → ProductTypeSTD），不改表、不改元数据
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	/*----------------------------------------------------------
	  颜色码配置（沿用 V3/V4：只给 Y，不给 X —— 只改字体色，不改底色）
	    正绿 YDZ / 深绿 YEZ / 浅绿 YFZ
	    正红 Y4Z / 暗红 Y5Z / 浅红 Y6Z
	    去加粗：删掉末尾的 Z
	    想连底色一起给：在 Y 前面加 Xn，如 XDY1Z = 正绿底白字
	----------------------------------------------------------*/
	DECLARE @cPass  VARCHAR(20) = '[RowColor:YDZ]';  -- 合格：正绿字 + 加粗
	DECLARE @cFail  VARCHAR(20) = '[RowColor:Y4Z]';  -- 不合格：正红字 + 加粗
	DECLARE @cOther VARCHAR(20) = NULL;              -- 其他：不着色（保持原样）

	/*----------------------------------------------------------
	  台账按批次归集：只算「非合格行数」，用于绿/红判定
	----------------------------------------------------------*/
	IF OBJECT_ID(N'tempdb..#RchkColor') IS NOT NULL DROP TABLE #RchkColor;

	SELECT RTRIM(l.OverdueMaterialRecheckBatchID)                        AS BatchId,
	       SUM(CASE WHEN ISNULL(l.IsPass, 0) = 1 THEN 0 ELSE 1 END)      AS NotPassRows
	INTO   #RchkColor
	FROM   dbo.OverdueRecheckExtendLog l WITH (NOLOCK)
	WHERE  ISNULL(l.OverdueMaterialRecheckBatchID, '') <> ''
	GROUP  BY RTRIM(l.OverdueMaterialRecheckBatchID);

	/*----------------------------------------------------------
	  单行刷新：SaveData 之后回刷当前行
	  ⚠️ 列清单必须与下面列表分支**完全一致**（18 列，顺序也一致）
	     [V6] 17 → 18：MaterialDesc 后新增「物料类别」
	----------------------------------------------------------*/
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     b.OverdueMaterialRecheckBatchID,
			           b.BatchNo,
			           b.ProductId,
			           b.MaterialCode,
			           b.MaterialDesc,
			           -- [V6] 物料类别：A类/B类/C类…（取 ProductTypeSTD 名称）
			           --      取不到给空串，不造「未分类」文案
			           ISNULL(pt.ProductTypeName, N'') AS N'物料类别',
			           b.VendorId,
			           b.VendorAbbr,
			           b.ProductionDateCode,
			           b.RuleID,
			           -- [V4] 检验状态中文化：0 待检 / 1 已报检 / 2 检验完成
			           CASE b.InspectStatus WHEN N'0' THEN N'待检'
			                                WHEN N'1' THEN N'已报检'
			                                WHEN N'2' THEN N'检验完成'
			                                ELSE ISNULL(b.InspectStatus, N'') END AS InspectStatus,
			           b.Vendordeliveryresid,
			           b.CreateDate,
			           b.CreateUserId,
			           b.ProcessDate,
			           b.Remark,
			           -- [V5] 报检单明细ID：批次主表的报检单 → 明细表取一条
			           di.MESID AS '报告单编号',
			           CASE WHEN b.InspectStatus = N'2' AND c.BatchId IS NOT NULL
			                THEN CASE WHEN c.NotPassRows > 0 THEN @cFail   -- 红字：检验完成 · 不合格
			                          ELSE                        @cPass   -- 绿字：检验完成 · 合格
			                     END
			                ELSE @cOther                               -- 其他：不着色
			           END AS ColorControlId
			FROM        dbo.OverdueMaterialRecheckBatch b WITH (NOLOCK)
			-- [V6] 料号 → 物料类别基础表；两表都是主键等值 JOIN，478 行级无性能影响
			LEFT JOIN   dbo.Product p WITH (NOLOCK)
			         ON p.ProductId = b.ProductId
			LEFT JOIN   dbo.ProductTypeSTD pt WITH (NOLOCK)
			         ON pt.ProductTypeSTDID = p.ProductTypeSTDID
			LEFT JOIN   #RchkColor c ON c.BatchId = RTRIM(b.OverdueMaterialRecheckBatchID)
			OUTER APPLY (
			            SELECT TOP (1) d.Vendordeliveryresitemid AS MESID
			            FROM   dbo.VendorDeliveryResItem d WITH (NOLOCK)
			            WHERE  d.Vendordeliveryresid = b.Vendordeliveryresid
			            ORDER  BY d.Vendordeliveryresitemid
			) di
			WHERE       b.OverdueMaterialRecheckBatchId = @I_PKId
			return 0
	end

	/*----------------------------------------------------------
	  列表：全量返回 + 着色列 + MESID + [V6] 物料类别
	  InspectStatus 非 '2'（未检验完成）→ ColorControlId 为 NULL，前台不着色
	  [V5] 已移除：WeekCode / MaterialCodePrefix / StorageFinalWeeks /
	       MinRemainingWeeks / LotCount / TotalQty / IsQMS / Qmspost
	       这 8 列不返回，界面即不展示；表字段与元数据一律未改。
	  [V6] 新增：物料类别（列名即列头，与「报告单编号」同一做法）
	----------------------------------------------------------*/
	SELECT     b.OverdueMaterialRecheckBatchID,
	           b.BatchNo,
	           b.ProductId,
	           b.MaterialCode,
	           b.MaterialDesc,
	           -- [V6] 物料类别：A类/B类/C类…（取 ProductTypeSTD 名称）
	           ISNULL(pt.ProductTypeName, N'') AS N'物料类别',
	           b.VendorId,
	           b.VendorAbbr,
	           b.ProductionDateCode,
	           b.RuleID,
	           -- [V4] 检验状态中文化：0 待检 / 1 已报检 / 2 检验完成
	           --      列名仍是 InspectStatus，前台靠它映射中文标题「检验状态」
	           --      其它值（8/9/脏值）原样返回，不硬造文案
	           CASE b.InspectStatus WHEN N'0' THEN N'待检'
	                                WHEN N'1' THEN N'已报检'
	                                WHEN N'2' THEN N'检验完成'
	                                ELSE ISNULL(b.InspectStatus, N'') END AS InspectStatus,
	           b.Vendordeliveryresid,
	           b.CreateDate,
	           b.CreateUserId,
	           b.ProcessDate,
	           b.Remark,
	           -- [V5] 报检单明细ID（新增列 MESID）
	           di.MESID AS '报告单编号',
	           CASE WHEN b.InspectStatus = N'2' AND c.BatchId IS NOT NULL
	                THEN CASE WHEN c.NotPassRows > 0 THEN @cFail   -- 红字：检验完成 · 不合格
	                          ELSE                        @cPass   -- 绿字：检验完成 · 合格
	                     END
	                ELSE @cOther                               -- 其他：不着色
	           END AS ColorControlId
	FROM       dbo.OverdueMaterialRecheckBatch b WITH (NOLOCK)
	-- [V6] 料号 → 物料类别基础表
	LEFT JOIN  dbo.Product p WITH (NOLOCK)
	        ON p.ProductId = b.ProductId
	LEFT JOIN  dbo.ProductTypeSTD pt WITH (NOLOCK)
	        ON pt.ProductTypeSTDID = p.ProductTypeSTDID
	LEFT JOIN  #RchkColor c ON c.BatchId = RTRIM(b.OverdueMaterialRecheckBatchID)
	OUTER APPLY (
	           SELECT TOP (1) d.Vendordeliveryresitemid AS MESID
	           FROM   dbo.VendorDeliveryResItem d WITH (NOLOCK)
	           WHERE  d.Vendordeliveryresid = b.Vendordeliveryresid
	           ORDER  BY d.Vendordeliveryresitemid
	) di

	RETURN 0
END
