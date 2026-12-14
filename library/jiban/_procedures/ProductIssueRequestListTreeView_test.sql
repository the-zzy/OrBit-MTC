-- =============================================
-- Author:		<hualei01>
-- Create date: <07 15 2020  2:28PM>
-- Description:	为ProductIssueMOItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductIssueRequestListTreeView_test]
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
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例

	DECLARE @VendorId CHAR(12) = ''
	DECLARE @ToWorkcenterId CHAR(12) = ''
	DECLARE @ProductIssueId CHAR(12) = ''
	DECLARE @FacotryId CHAR(12) = ''

	-- 定义外协发料采购订单临时表
	IF OBJECT_ID('tempdb..#PO') IS NOT NULL
		DROP TABLE #PO

	CREATE TABLE #PO
	(
		ProductIssueId CHAR(12) ,
		POId CHAR(12) ,
		POItemId CHAR(12) 
	)

	-- 定义外协发料采购订单物料明细临时表
	IF OBJECT_ID('tempdb..#POPickList') IS NOT NULL
		DROP TABLE #POPickList

	CREATE TABLE #POPickList
	(
		POPickListId CHAR(12) ,
		POItemId CHAR(12) ,
		MProductId CHAR(12) ,
		ItemQtyRequired DECIMAL(18,6) ,
		ItemQtyIssued DECIMAL(18,6) ,
		OpeningDeposit DECIMAL(18,6) ,
		SurDeposit DECIMAL(18,6)
	)


	-- 定义外协发料采购订单临时表
	IF OBJECT_ID('tempdb..#ProductIssuePO') IS NOT NULL
		DROP TABLE #ProductIssuePO

	CREATE TABLE #ProductIssuePO
	(
		POId CHAR(12) ,
		POItemId CHAR(12) ,
		ProductId CHAR(12) ,
		POPickListId CHAR(12) ,
		MProductId CHAR(12) ,
		ItemQtyRequired DECIMAL(18,6) ,
		ItemQtyIssued DECIMAL(18,6) ,
		OpeningDeposit DECIMAL(18,6) ,
		SurDeposit DECIMAL(18,6)
	)

	-- 定义结果临时表
	IF OBJECT_ID('tempdb..#Result_Table') IS NOT NULL
		DROP TABLE #Result_Table

	CREATE TABLE #Result_Table
	(
		MProductId CHAR(12) ,
		ItemQtyRequired DECIMAL(18,6) ,  -- 需求数
		WriteDepositQty DECIMAL(18,6) ,		 -- 可冲销数
		IssuedNumQty DECIMAL(18,6) ,		-- 应发数
		RealItemQtyIssued DECIMAL(18,6) ,	-- 实际发料数
		RealDepositQty DECIMAL(18,6) ,		-- 实际冲销数
		SurQty DECIMAL(18,6) ,				-- 剩余数
		DepositQty DECIMAL(18,6),			-- 本次寄存数
		IssuedDepositQty FLOAT				-- 已冲销数
	)

	-- 定义外协发料采购订单临时表
	IF OBJECT_ID('tempdb..#Product_Table') IS NOT NULL
		DROP TABLE #Product_Table

	CREATE TABLE #Product_Table
	(
		ProductId CHAR(12) ,
		RealItemQtyIssued FLOAT ,
		BackQty FLOAT
	)

	SELECT 
		@ToWorkcenterId = ToWorkcenterId ,
		@ProductIssueId = ProductIssueId ,
		@FacotryId =FactoryId
	FROM dbo.ProductIssue(NOLOCK) 
	WHERE ProductIssueId = @I_ParentPKId

	SELECT @VendorId = VendorId FROM dbo.Workcenter(NOLOCK) WHERE WorkcenterId = @ToWorkcenterId

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT
			POName ,
			POItem.ItemSequence ,
			ProductTypeSTD.ProductTypeName ,
			PR.ProductName ,
			P.ProductDescription ,
			LGORT ,
			POItem.ItemQtyRequired ,
			P.WHPerson
		FROM ProductIssueMO           PIM (nolock)
		inner join PO (nolock) on PO.POId = PIM.POId
		inner join POItem (nolock) on POItem.POId = PO.POId
		inner join Product            P (nolock) on P.ProductId = POItem.ProductId
		inner join ProductRoot        PR (nolock) on PR.ProductRootId = P.ProductRootId
		Left join ProductTypeSTD (nolock) on ProductTypeSTD.ProductTypeSTDID = P.ProductTypeSTDID
		Left join ProductIssueMOItem PIMI (nolock) on PIMI.ProductIssueId = PIM.ProductIssueId
													and PIMI.POId = POItem.POId
													and POItem.ProductId = PIMI.ProductId
				where PIM.ProductIssueMOId=@I_PKId 
			return 0
	END
    
	IF @I_ParentPKId <>''
	BEGIN
		-- 根据外协发料单查找采购订单
		INSERT INTO #PO
		(
			ProductIssueId,
			POId,
			POItemId
		)
		SELECT
			ProductIssueMO.ProductIssueId ,
			ProductIssueMO.POId ,
			POItem.POItemId
		FROM ProductIssueMO
		INNER JOIN dbo.POItem ON POItem.POId = ProductIssueMO.POId 
		WHERE ProductIssueMO.ProductIssueId = @ProductIssueId

		-- 查找采购订单外协物料明细数据
		INSERT INTO #POPickList
		(
			POPickListId,
			POItemId,
			MProductId,
			ItemQtyRequired,
			ItemQtyIssued,
			OpeningDeposit,
			SurDeposit
		)
		SELECT
			a.POPickListId ,
			a.POItemId ,
			--POPickList.ProductId ,
			CASE ISNULL(a.EXTWG,'') WHEN 'KG1000'
			THEN (SELECT ProductId FROM dbo.Product WHERE prdname='KG'+B.PRDNAME)
			ELSE a.ProductId END ,
			CASE WHEN ISNULL(a.UpdateFlag,0)=0 THEN 0 else a.ItemQtyRequired end,
			a.ItemQtyIssued ,
			0 ,
			0
		FROM dbo.POPickList a
		INNER JOIN dbo.Product b ON b.ProductId = a.ProductId
		INNER JOIN #PO AS TA ON TA.POItemId = a.POItemId
 
		-- 写入结果临时表
		INSERT INTO #Result_Table
		(
			MProductId,
			ItemQtyRequired
		)
		SELECT 
			MProductId ,
			ISNULL(SUM(ItemQtyRequired),0) AS  ItemQtyRequired 
		FROM #POPickList
		GROUP BY MProductId

 
		-- 获取可冲销数
		UPDATE #Result_Table SET 
			#Result_Table.WriteDepositQty = CASE WHEN ISNULL(TA.DepositBeginQty,0) = 0 THEN TC.Qty ELSE TA.DepositBeginQty end
		FROM #Result_Table
		INNER JOIN (
			SELECT 
				MProductId ,
				MAX(ISNULL(POPickList.DepositBeginQty,0)) AS DepositBeginQty
			FROM #POPickList
			INNER JOIN dbo.POPickList ON POPickList.POPickListId = #POPickList.POPickListId
			GROUP BY MProductId
		) AS TA ON TA.MProductId = #Result_Table.MProductId
		INNER JOIN (
			SELECT
				WW_Deposit.Qty ,
				WW_Deposit.ProductId
			FROM dbo.WW_Deposit
			WHERE VendorId = @VendorId
	
		) AS TC ON TC.ProductId = #Result_Table.MProductId

		-- 获取已冲销数

		CREATE TABLE #TempPrdQty (ProductID CHAR(12),ItemIssuedQty int)
		INSERT INTO #TempPrdQty ( ProductID, ItemIssuedQty )
			SELECT 
				--ProductIssueMOItem.ProductId ,
				CASE ISNULL(B.EXTWG,'') WHEN 'KG1000'
				THEN (SELECT ProductId FROM dbo.Product WHERE prdname='KG'+C.PRDNAME) ELSE ProductIssueMOItem.ProductId END AS ProductId,
				ISNULL(ItemIssuedQty,0) 
			FROM dbo.ProductIssueMOItem  
			INNER JOIN dbo.POPickList B ON B.POItemId = ProductIssueMOItem.POItemId AND B.ProductId = ProductIssueMOItem.ProductId
			INNER JOIN dbo.Product C ON C.ProductId = B.ProductId
			WHERE ProductIssueId = @ProductIssueId 
			AND IsDeposit = 1 


		UPDATE #Result_Table SET
			#Result_Table.IssuedDepositQty = ISNULL(TA.IssuedDepositQty,0)
		FROM #Result_Table
		INNER JOIN (
			SELECT ProductID,SUM(ItemIssuedQty) AS IssuedDepositQty FROM #TempPrdQty
			GROUP BY ProductId
		) AS TA ON TA.ProductId = #Result_Table.MProductId
		


		--		UPDATE #Result_Table SET
		--	#Result_Table.IssuedDepositQty = ISNULL(TA.IssuedDepositQty,0)
		--FROM #Result_Table
		--INNER JOIN (
		--	SELECT 
		--		ProductIssueMOItem.ProductId ,
		--		CASE ISNULL(B.EXTWG,'') WHEN 'KG1000'
		--		THEN (SELECT ProductId FROM dbo.Product WHERE prdname='KG'+C.PRDNAME) ELSE ProductIssueMOItem.ProductId END AS ProductId,
		--		ISNULL(SUM(ItemIssuedQty),0) AS IssuedDepositQty
		--	FROM dbo.ProductIssueMOItem  
		--	INNER JOIN dbo.POPickList B ON B.POItemId = ProductIssueMOItem.POItemId AND B.ProductId = ProductIssueMOItem.ProductId
		--	INNER JOIN dbo.Product C ON C.ProductId = B.ProductId
		--	WHERE ProductIssueId = @ProductIssueId 
		--	AND IsDeposit = 1 
		--	GROUP BY ProductIssueMOItem.ProductId
		--) AS TA ON TA.ProductId = #Result_Table.MProductId
		-- 获取应发数
		UPDATE #Result_Table SET
			#Result_Table.IssuedNumQty = ISNULL(#Result_Table.ItemQtyRequired,0) - IIF( ISNULL(IssuedDepositQty,0) > 0 ,IssuedDepositQty, ISNULL(#Result_Table.WriteDepositQty,0) ) 
		
		-- 获取本次寄存数
		UPDATE #Result_Table SET 
			DepositQty = ISNULL(TA.Qty,0)
		FROM #Result_Table
		INNER JOIN (
			SELECT
				WW_Deposit.Qty ,
				WW_Deposit.ProductId
			FROM dbo.WW_Deposit
			WHERE VendorId = @VendorId
	
		) AS TA ON TA.ProductId = #Result_Table.MProductId


		--更新回不带KG料号
		UPDATE a SET a.MProductId=
		CASE LEFT(b.prdname,2) WHEN 'KG'
		THEN (SELECT ProductId FROM dbo.Product WHERE prdname=RIGHT(b.prdname,LEN(b.prdname)-2)) 
		ELSE MProductId END
		FROM #Result_Table a
		INNER JOIN dbo.Product b ON MProductId=b.ProductId





		-- 查找发料单内物料所有实发数
		INSERT INTO #Product_Table
		(
			ProductId,
			RealItemQtyIssued
		)
		SELECT
			ProductIssueItem.ProductId ,
			ISNULL(SUM(ProductIssueItemLot.Qty),0) AS RealItemQtyIssued
		FROM dbo.ProductIssue
		INNER JOIN dbo.ProductIssueItem ON ProductIssueItem.ProductIssueId = ProductIssue.ProductIssueId
		INNER JOIN dbo.ProductIssueItemLot ON ProductIssueItemLot.ProductIssueItemId = ProductIssueItem.ProductIssueItemId
		WHERE ProductIssue.ProductIssueId = @ProductIssueId
		GROUP BY ProductIssueItem.ProductId

		-- 更新料号临时表中物料退料数
		UPDATE #Product_Table SET
			#Product_Table.BackQty = TA.BackQty
		FROM #Product_Table
		INNER JOIN(
			SELECT
				ProductIssueItem.ProductId ,
				ISNULL(SUM(ProductIssueItem.BackQty),0) AS BackQty
			FROM dbo.ProductIssue
			INNER JOIN dbo.ProductIssueItem ON ProductIssueItem.ProductIssueId = ProductIssue.ProductIssueId
			WHERE ProductIssue.ProductIssueId = @ProductIssueId
			GROUP BY ProductIssueItem.ProductId
		) AS TA ON TA.ProductId = #Product_Table.ProductId

		-- 获取实际发料数
		UPDATE #Result_Table SET
			#Result_Table.RealItemQtyIssued = ISNULL(TA.RealItemQtyIssued,0) - ISNULL(TA.BackQty,0)
		FROM #Result_Table
		INNER JOIN #Product_Table AS TA ON TA.ProductId = #Result_Table.MProductId

		-- 获取实际冲销数
		UPDATE #Result_Table SET
			#Result_Table.RealDepositQty = ISNULL(TA.DepositQty,0)
		FROM #Result_Table
		INNER JOIN(
			SELECT 
				ProductIssueMOItem.ProductId ,
				SUM(ISNULL(ProductIssueMOItem.ItemIssuedQty,0)) AS  DepositQty 
			FROM dbo.ProductIssueMOItem 
			WHERE ProductIssueId = @ProductIssueId
			AND IsDeposit = 1
			GROUP BY ProductIssueMOItem.ProductId
		) AS TA ON TA.ProductId = #Result_Table.MProductId

		-- 获取剩余数
		UPDATE #Result_Table SET #Result_Table.SurQty = ISNULL(#Result_Table.ItemQtyRequired,0) -ISNULL(#Result_Table.RealItemQtyIssued,0)-ISNULL(#Result_Table.RealDepositQty,0)

		-- 获取本次寄存数
		--UPDATE #Result_Table SET DepositQty = ISNULL(#Result_Table.WriteDepositQty,0)+ISNULL(#Result_Table.RealItemQtyIssued,0)-ISNULL(#Result_Table.ItemQtyRequired,0)



		-- 输出
		SELECT	
			ProductTypeSTD.ProductTypeName ,
			dbo.ProductRoot.ProductName ,
			dbo.Product.ProductDescription ,
			Product_LGORT.LGORT AS WarehouseName ,
			MProductId ,
			CONVERT(FLOAT,ISNULL(ItemQtyRequired,0) ) AS ItemQtyRequired,
			CONVERT(FLOAT,ISNULL(TA.WriteDepositQty,0)) AS WriteDepositQty ,
			CONVERT(FLOAT,ISNULL(TA.IssuedNumQty,0)) AS IssuedNumQty,
			CONVERT(FLOAT,ISNULL(TA.RealItemQtyIssued,0)) AS RealItemQtyIssued,
			CONVERT(FLOAT,ISNULL(TA.RealDepositQty,0) ) AS RealDepositQty,
			CONVERT(FLOAT,ISNULL(TA.SurQty,0)) AS SurQty ,
			CONVERT(FLOAT,ISNULL(TA.DepositQty,0)) AS NowDepositQty ,
			dbo.Product.WHPerson
		FROM #Result_Table AS TA
		INNER JOIN dbo.Product ON TA.MProductId = Product.ProductId
		INNER JOIN dbo.ProductTypeSTD ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
		INNER JOIN dbo.ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
		INNER JOIN dbo.Product_LGORT ON Product_LGORT.ProductId = Product.ProductId
		WHERE 
		 dbo.Product_LGORT.FactoryId = @FacotryId
		AND CONVERT(FLOAT,ISNULL(ItemQtyRequired,0) ) >= 0

		RETURN 0

	end

END





