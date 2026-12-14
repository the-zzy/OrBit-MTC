
-- =============================================
-- Author:		<yf1002>
-- Create date: <10 27 2020 10:21PM>
-- Description:	为ForCastorItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ForCastorItemSaveData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_IsNewRow bit = 0 output,				--向客户端报告是否是新行
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
--ForCastorItemid,ForCastorId,ModelName,productid,Productname,  BascieQty,ForCastorId,
--ForcastQty, CreateUserid,StartDate,ProductDescription
@ForCastorItemid  VARCHAR(12)='',
@ForCastorId    VARCHAR(12)='',
@CreateUserid  nchar(12)='',
@BascieQty  decimal(18,0)=0,	 
@productid  varchar(12)='',
@Productname NVARCHAR(30)='',
@ProductDescription NVARCHAR(200)='',
@ForcastQty  decimal(18,0)=0,	 
@StartDate  datetime=null,
@ModelName  nvarchar(50)=''


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)
	DECLARE @FromDate DATETIME
	DECLARE @EndDate DATETIME
	DECLARE @yymm VARCHAR(6)=''
    DECLARE @Pldate DATETIME=null
	DECLARE @i INT = 0


	create TABLE #BomTree(id INT IDENTITY(1,1),ParentItem VARCHAR(50),Productname NVARCHAR(50),
	    bomqty DECIMAL(10,2),ForcastQty DECIMAL(18,2),Productid VARCHAR(12),
		Donqty DECIMAL(18,2),Capacity DECIMAL(18,2),MachinModel VARCHAR(30))
			  
   CREATE TABLE #ProductPost(Productid VARCHAR(12),donqty DECIMAL(18,2))		
   CREATE INDEX IdxProdcutPost ON #ProductPost(Productid)
   CREATE  TABLE #tempid  (id INT,itemid VARCHAR(12))

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='ForCastorItem'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END

	 SELECT @yymm = CYYMM FROM dbo.ForCastor WHERE ForCastorid = @I_ParentPKId
	 PRINT  LEFT(@yymm,4)+ '-'+RIGHT(@yymm,2)  + '-01 00:00:00.000'

	 SET @FromDate = LEFT(@yymm,4)+ '-'+RIGHT(@yymm,2)  + '-01 00:00:00.000'
	 SET @EndDate = DATEADD(MONTH,1,@FromDate)	  

	 --PRINT 'ccc'

	--各种规则检查段开始
	--判断是否有命名冲突

	 SELECT @productid = ProductId,@ProductDescription= ProductDescription FROM product WHERE prdname = @Productname
    IF ISNULL(@productid,'') =''
	BEGIN
      SET @I_ReturnMessage ='Servermessage:没有找到对应的产品料号！'
	  RETURN -1
	end


    if not exists(SELECT ForCastorItemId FROM ForCastorItem WHERE ForCastorItemId=@I_PKId)
		begin
		Insert into ForCastorItem(
				 CreateUserid,
				 BascieQty,
				 ForCastorId,
				 ForcastQty,
				 ForCastorItemid,
				 StartDate,
				 ModelName,productid,productname,ProductDescription
      )Values(
				 @CreateUserid,
				 @BascieQty,
				 @I_ParentPKId,
				 @ForcastQty,
				 @I_PKId,
				 @StartDate,
				 @ModelName,@productid,@Productname,@ProductDescription)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update ForCastorItem set 
			    CreateUserid=@CreateUserid,
			    BascieQty=@BascieQty,
			    ForcastQty=@ForcastQty,ProductDescription=@ProductDescription,
			    StartDate=@StartDate,productid=@productid,productname=@Productname,
			    ModelName=@ModelName WHERE ForCastorItemId=@I_PKId

			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		END
        --展开计划单
		DELETE FROM dbo.ForCastorBom WHERE ForCastorItemID = @I_PKId

		INSERT INTO #BOMTree ( ParentItem,Productname, bomqty )
	     EXEC dbo.GetBomTreeDoMethod 
	     @Productname =@Productname

		  UPDATE a SET a.productid = b.DefaultProductId,a.ForcastQty = @ForcastQty * a.bomqty  FROM #BomTree a
		      INNER JOIN productroot b ON b.ProductName = a.Productname

		 INSERT INTO #ProductPost ( Productid, donqty )
	    SELECT b.ProductId,sum(a.TCQTY) donqty  FROM dbo.SAP_WORK a
		        INNER JOIN mo b ON b.moname = a.AUFNR 
				INNER JOIN #BomTree c ON c.Productid = b.ProductId
			    WHERE a.CreateDate >= @FromDate AND a.CreateDate < @EndDate GROUP BY b.ProductId
	    UPDATE a SET a.donqty = b.donqty FROM #BomTree a
		    INNER JOIN #ProductPost b ON b.Productid = a.Productid
		
        UPDATE a SET a.Capacity = b.StandardCapacity,a.MachinModel = b.WorkCenterModel 	 
		   FROM  #BomTree  a
		      INNER JOIN dbo.SMTCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0 AND LEFT(a.Productname,3) ='515' AND b.WorkCenterModel LIKE 'X4I%' 
		  UPDATE a SET a.Capacity = b.StandardCapacity,a.MachinModel = b.WorkCenterModel 	   	 
		   FROM  #BomTree  a
		      INNER JOIN dbo.SMTCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0 AND LEFT(a.Productname,3) IN('514','511') AND b.WorkCenterModel LIKE 'D4I%' 
		UPDATE a SET a.Capacity =    b.WifiCapacity,a.MachinModel = 'DIP' 	   	 
		   FROM  #BomTree  a
		      INNER JOIN dbo.DIPCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0
		  
	  UPDATE a SET  a.Capacity =  b.Capacity,a.MachinModel='DIP'  	 
		   FROM  #BomTree  a
		      INNER JOIN dbo.ProductCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0 

	 --检查没有定文件名线体的
	    UPDATE #BomTree SET MachinModel = 'X4I+X2I' WHERE LEFT(Productname,3) ='515' AND LEFT(RIGHT(Productname,3),1) ='S' AND ISNULL(MachinModel,'') =''
		 UPDATE #BomTree SET MachinModel = 'D4I+D1I' WHERE LEFT(RIGHT(Productname,3),1) ='S' AND ISNULL(MachinModel,'') =''





	   SELECT @i = MAX(id) FROM #BomTree
       INSERT INTO #tempid ( id, itemid )
            EXEC dbo.SysGetObjectPKIdBatch @ObjectId='', -- char(12)
                @ObjectName=N'ForCastorBom', -- nvarchar(100)
                @RowCount=@i -- int
         INSERT INTO dbo.ForCastorBom ( ForCastorBomid, ForCastorItemID, Productid, BomQty, Capacity, ProductName, StartDate,
                                        PlandDays, PlanDayQty, CreateDate, CreateUserid,forcastqty,donqty,PrdType,dbo.MachineModel )
             SELECT a.itemid,@I_PKId,b.Productid,b.bomqty,b.Capacity,b.Productname,@startDate,0,0,GETDATE(),
			 @I_OrBitUserId,b.ForcastQty,b.Donqty,  LEFT(RIGHT(b.Productname,3),1),b.MachinModel  FROM #tempid a
			     INNER JOIN #BomTree b ON b.id = a.id




    	--最后将所做的修改入修改历史中
		if @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0

END


