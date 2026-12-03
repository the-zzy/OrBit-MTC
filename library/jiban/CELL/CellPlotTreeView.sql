CREATE PROCEDURE [dbo].[CellPlotTreeView]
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
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView


			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.CellPlot INNER JOIN
			--			dbo.WorkflowStep ON dbo.CellPlot.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.CellPlot.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.CellPlot INNER JOIN
			--			  dbo.WorkflowStep ON dbo.CellPlot.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.CellPlot.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			--SELECT     *
			--FROM        CellPlot

			DECLARE @CELLID CHAR(12)

			SELECT @CELLID=CellId FROM  dbo.Cell_Product WHERE Cell_ProductId= @I_ParentPKId
			PRINT @I_ParentPKId
			PRINT @CELLID

		
			DECLARE @TMPProduct TABLE
			(
				productid CHAR(12)
			)

			INSERT INTO @TMPProduct
			(
			    productid
			)
			SELECT ProductId FROM dbo.Cell_Product WHERE CellId= @CELLID


	--	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	--begin
	--		SELECT     *
	--		FROM        CellPlot
	--		where CellPlotId=@I_PKId 
	--		return 0
	--end

			--DECLARE @tmplot TABLE
			--(
			--	id INT IDENTITY(1,1)
			--	,cellitemid CHAR(12),
			--	lotsn NVARCHAR(50),
			--	storagedate DATETIME,
			--	operator NVARCHAR(20)
			--)

			--DECLARE @tmpPk TABLE
			--(
			--seq INT ,
			--pkid CHAR(12)
			--	)

			--INSERT INTO @tmplot
			--(
			--    cellitemid,
			--    lotsn,
			--    storagedate,
			--    operator
			--)

			DECLARE @TMPLOT TABLE
			(
				LOTSN NVARCHAR(50),
				LOTQY DECIMAL(18,4),
				VENDORABBR NVARCHAR(20),
				PRDNAME NVARCHAR(50),
				ProductionDateCode NVARCHAR(20),
				CREATEDATE NVARCHAR(50),
				OPERATOR NVARCHAR(20)
			)
			INSERT INTO @TMPLOT
			(
			    LOTSN,
			    LOTQY,
			    VENDORABBR,
			    PRDNAME,
			    ProductionDateCode,
			    CREATEDATE,
			    OPERATOR
			)
			SELECT  a.LotSN, b.LotQty,E.VendorAbbr,D.prdname,b.ProductionDateCode, 
			CONVERT (VARCHAR(20), MAX(a.CreateDate),127) 
			AS '存储时间',MAX(a.Operator) AS '操作员工号'
			FROM @TMPProduct c 
			INNER JOIN dbo.WW_RMInventory b WITH(NOLOCK) ON b.ProductId = c.productid
			INNER JOIN MLotSplitRecord a WITH(NOLOCK)ON b.LOTSN = a.LOTSN
		
			INNER JOIN PRODUCT D ON D.ProductId = b.ProductId
			INNER JOIN dbo.Vendor E ON E.VendorId = b.VendorId
			WHERE b.IsIssueToPickingList =0 AND b.IsCancel =0  AND A.LOTSN IS NOT NULL
			GROUP BY  a.LotSN, b.LotQty,E.VendorAbbr,D.prdname,b.ProductionDateCode
	
		
			INSERT INTO @TMPLOT
			(
			    LOTSN,
			    LOTQY,
			    VENDORABBR,
			    PRDNAME,
			    ProductionDateCode,
			    CREATEDATE,
			    OPERATOR
			)
		    SELECT  a.SplitLotSN,b.LotQty, E.VendorAbbr,D.prdname,b.ProductionDateCode,CONVERT (VARCHAR(20),  MAX(a.CreateDate),127)   AS '存储时间',MAX(a.Operator) AS '操作员工号'
			FROM @TMPProduct c
			INNER JOIN dbo.WW_RMInventory b  WITH(NOLOCK) ON c.productid = b.ProductId
			INNER JOIN MLotSplitRecord a  WITH(NOLOCK) ON b.LOTSN = a.SplitLotSN  
		

			INNER JOIN PRODUCT D ON D.ProductId = b.ProductId
			INNER JOIN dbo.Vendor E ON E.VendorId = b.VendorId
			LEFT JOIN @TMPLOT T ON T.LOTSN=A.SplitLotSN 
			WHERE b.IsIssueToPickingList =0 AND b.IsCancel =0 AND  A.SplitLotSN IS NOT NULL  AND T.LOTSN IS NULL 
			GROUP BY a.SplitLotSN,E.VendorAbbr,D.prdname,b.ProductionDateCode,B.LotQty

	SELECT * FROM @TMPLOT WHERE LOTQY >0
			--DECLARE @row INT =0

			--SELECT @row=COUNT(1) FROM @tmplot

			
			--INSERT INTO @tmpPk
			--EXEC dbo.SysGetObjectPKIdBatch @ObjectId = '',    -- char(12)
			--                               @ObjectName = N'CellPlot', -- nvarchar(100)
			--                               @RowCount = @row     -- int
			

			--TRUNCATE TABLE dbo.CellPlot

			--INSERT INTO dbo.CellPlot
			--(
			--    CellPlotID,
			--    CellItemId,
			--    LotSN,
			--    CreateDate
			--	,operator 
			--)
			--SELECT b.pkid,a.cellitemid,a.lotsn,a.storagedate,a.operator
			--FROM @tmplot a INNER JOIN @tmpPk b ON b.seq=a.id
			
			--SELECT * FROM CellPlot WHERE CellItemId = @I_ParentPKId

			return 0
END

