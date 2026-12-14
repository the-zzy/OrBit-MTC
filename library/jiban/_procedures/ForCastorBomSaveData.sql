
-- =============================================
-- Author:		<YF1002>
-- Create date: <11 19 2020  2:44PM>
-- Description:	为ForCastorBom创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ForCastorBomSaveData]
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
@PlanDayQty  DECIMAL(18,2)=0,
@ModelName VARCHAR(50)='',
@ProductName  nvarchar(50)='',
@DonQty  decimal(18,2)=0,	 
@StartDate  datetime=null,
@Productid  nchar(12)='',
@BomQty  decimal(18,2)=0,	 
@Capacity  decimal(18,2)=0,	 
@PlandDays  int=0,
@PrdType   VARCHAR(1)='',
@ForCastorItemID  nchar(12)='',
@CreateUserid  nvarchar(12)='',
@ForcastQty  decimal(18,2)=0,
@Machinemodel VARCHAR(20)='',
@ProductDescription NVARCHAR(200)=''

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
	DECLARE @ForCastorItemCalid VARCHAR(12)=''
	DECLARE @ForCastorBomid VARCHAR(12)=''
	DECLARE @ForCastorid VARCHAR(12)=''
	DECLARE @AssWorkHour INT =0
	DECLARE @DipWorkHour INT =0
	DECLARE @SmtWorkHour INT =0
	DECLARE @lines DECIMAL(5,0) = 0
	DECLARE @DayCapacity DECIMAL(18,2) = 0
	DECLARE @PStartDate DATETIME
	DECLARE @k INT = 0
	DECLARE @forcastqty2  DECIMAL(18,2)=0
	DECLARE @YYmm VARCHAR(6)=''
	DECLARE @FromDate DATETIME
	DECLARE @EndDate DATETIME
	
	SET @forcastqty2 = @ForcastQty

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='ForCastorBom'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END
    
   CREATE TABLE #ProductPost(Productid VARCHAR(12),donqty DECIMAL(18,2))		
   CREATE INDEX IdxProdcutPost ON #ProductPost(Productid)
   CREATE  TABLE #tempid  (id INT,itemid VARCHAR(12))

  

	--各种规则检查段开始
	--判断是否有命名冲突
	IF ISNULL(@Capacity,0)=0
	BEGIN
	   SET @I_ReturnMessage='料号：'+RTRIM(@ProductName) + '没有定义产能'
		return -1
	end 
	IF ISNULL(@PlanDayQty,0) <=0
	BEGIN
         SET @I_ReturnMessage='请输入每天计划数量'
		return -1
	END
    IF @StartDate IS NULL OR @StartDate <= GETDATE() -1
	BEGIN
       SET @I_ReturnMessage='请输入开始日期，并且必须大于今天的日期'
		return -1
	END
	-- 统计当月已完成的数量
	SELECT @ForCastorItemID = ForCastorItemID FROM ForCastorBom WHERE ForCastorBomid = @I_PKId	
	   SELECT @yymm = b.CYYMM FROM dbo.ForCastoritem a
	   inner JOIN dbo.ForCastor b ON b.ForCastorid = a.ForCastorId
	    WHERE ForCastoritemid = @I_ParentPKId
	   PRINT @yymm
	   SET @FromDate = LEFT(@yymm,4)+ '-'+RIGHT(@yymm,2)  + '-01 00:00:00.000'
	   SET @EndDate = DATEADD(MONTH,1,@FromDate)	  

     INSERT INTO #ProductPost ( Productid, donqty )
	    SELECT b.ProductId,sum(a.TCQTY) donqty  FROM dbo.SAP_WORK a
		        INNER JOIN mo b ON b.moname = a.AUFNR 
				INNER JOIN dbo.ForCastorBom c ON c.Productid = b.ProductId
			    WHERE a.CreateDate >= @FromDate AND a.CreateDate < @EndDate AND c.ForCastorItemID = @ForCastorItemID GROUP BY b.ProductId
    UPDATE a SET a.donqty = b.donqty  FROM ForCastorBom a
	    INNER JOIN #ProductPost b ON b.Productid = a.Productid 
		WHERE a.ForCastorItemID = @ForCastorItemID

      DELETE FROM dbo.ForCastorItemCal WHERE ForCastorItemID = @ForCastorItemID
      SELECT @SmtWorkHour = b.SmtWorkHour,@DipWorkHour = b.DipWorkHour,@AssWorkHour = b.AssyWorkHour FROM dbo.ForCastoritem a
		     INNER JOIN dbo.ForCastor b ON b.ForCastorid = a.ForCastorId
		    WHERE ForCastorItemid = @ForCastoritemid
     IF EXISTS(SELECT TOP 1 1 FROM dbo.ForCastorBom  WHERE ForCastorItemID = @ForCastorItemID AND ForcastQty > ISNULL(DonQty,0) AND ISNULL(Capacity,0) = 0)
	 BEGIN
	    SET @I_ReturnMessage = '料号：['
	    SELECT @I_ReturnMessage = RTRIM(@I_ReturnMessage) + RTRIM(productname)+'/' FROM dbo.ForCastorBom 
		WHERE ForCastorItemID = @ForCastorItemID AND ForcastQty > ISNULL(DonQty,0) AND ISNULL(Capacity,0) = 0
	    SET @I_ReturnMessage='ServerMessage:'+ @I_ReturnMessage + '] 没有定义节拍和产能'
		return -1	 
	 end 

		   
		   DECLARE mycosor CURSOR FOR 
           SELECT ForCastorBomid,Productid,ForcastQty, Capacity,DonQty,ProductName,PrdType   FROM dbo.ForCastorBom 
		   WHERE ForCastorItemID = @ForCastorItemID  -- AND ForcastQty > ISNULL(DonQty,0)
		   OPEN mycosor
		   while @@fetch_status=0 
           BEGIN
              FETCH next from mycosor INTO @ForCastorBomid, @Productid,@ForcastQty,@Capacity,@DonQty,@ProductName,@PrdType 
		      IF @PrdType ='M'
			     SET @PStartDate = @StartDate + 1
			  ELSE
                 SET @PStartDate = @StartDate
			  SET @DayCapacity = CASE @PrdType  WHEN 'S' THEN @SmtWorkHour * @Capacity ELSE @DipWorkHour *  @Capacity END 
			  
			  SET @ForcastQty = @ForcastQty - ISNULL(@DonQty,0)
			  
			  SET @PlandDays = FLOOR(@ForcastQty*1.0 / @PlanDayQty)
			  SET @lines = 0
			  SET @lines = CEILING(@PlanDayQty / @DayCapacity)

			    
			--  PRINT CONVERT(CHAR, CEILING(@PlanDayQty / @DayCapacity)) + '/'+ CONVERT(CHAR,@PlanDayQty)+'/'+CONVERT(CHAR,@ForcastQty)+'/'+ CONVERT(CHAR,@DayCapacity)

			 -- UPDATE a SET  a.PlandLine = @lines,a.PlanDayQty = @PlanDayQty,@ForCastorItemid= a.ForCastorItemID FROM dbo.ForCastorBom a WHERE a.ForCastorBomid = @ForCastorBomid
			  SET @k = 0
			  PRINT CONVERT(CHAR,@ForcastQty)
			  WHILE @ForcastQty > 0 AND ISNULL(@DayCapacity,0) > 0 
			  BEGIN
			        EXEC SysGetObjectPKId   '' , 'ForCastorItemCal' , @ForCastorItemCalid OUTPUT;
                    INSERT INTO dbo.ForCastorItemCal ( ForCastorItemCalId, ForCastorbomid,ForCastorItemid, PlanQty, PlanDate, Remark, CreateDate,Productname )
                    VALUES(@ForCastorItemCalid,@I_PKId,@ForCastorItemid,CASE WHEN @ForcastQty >=@DayCapacity*@lines THEN @DayCapacity*@lines ELSE @ForcastQty END,
					       CONVERT(CHAR,@PStartDate + @k,23),RTRIM(CONVERT(CHAR,@lines)) + '条' + RTRIM(@Machinemodel) +'每天产能为：'+ RTRIM(CONVERT(char,@DayCapacity)) + '【'+ '生产线'+'】',GETDATE(),@ProductName ) 
				  SET @k = @k + 1
				   SET @ForcastQty = @ForcastQty - CASE WHEN @ForcastQty >=@DayCapacity * @lines THEN @DayCapacity * @lines ELSE @ForcastQty END 
			    END
			  END
      CLOSE mycosor
	  DEALLOCATE mycosor
	  IF @PlandDays > @k
		    SET @PlandDays = @k

        IF ISNULL(@PlandDays,0)=0
	    BEGIN
	       SET @PlandDays = 1
      	end 


       IF not exists(SELECT ForCastorBomId FROM ForCastorBom WHERE ForCastorBomid=@I_PKId)
		begin
		Insert into ForCastorBom(
				 PlanDayQty,
				 ProductName,
				 DonQty,
				 StartDate,
				 Productid,
				 BomQty,
				 ForCastorBomid,
				 Capacity,
				 PlandDays,
				 ForCastorItemID,
				 CreateUserid,
				 ForcastQty
      )Values(
				 @PlanDayQty,
				 @ProductName,
				 @DonQty,
				 @StartDate,
				 @Productid,
				 @BomQty,
				 @ForCastorItemID,
				 @Capacity,
				 @PlandDays,
				 @ForCastorItemID,
				 @CreateUserid,
				 @forcastqty2)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@ForCastorItemID,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@ForCastorItemID,@FieldsValueOld output

				Update ForCastorBom set 
			    PlanDayQty=@PlanDayQty,
			    ProductName=@ProductName,
			    DonQty=@DonQty,
			    StartDate=@StartDate,
			    Productid=@Productid,
			    BomQty=@BomQty,
			    Capacity=@Capacity,
			    PlandDays=@PlandDays,
			    ForCastorItemID=@ForCastorItemID,
			    CreateUserid=@CreateUserid,
			    ForcastQty=@ForcastQty2 WHERE ForCastorBomId=@I_PKId

			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@ForCastorItemID,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	end
        --- 重新生成排期
		
	


		 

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

--TRUNCATE TABLE dbo.ForCastorItemCal
