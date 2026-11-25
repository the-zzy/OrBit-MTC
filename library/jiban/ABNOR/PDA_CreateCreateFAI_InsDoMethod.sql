-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.05.21>
-- Description:	<创建首件检验单>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.PDA_CreateCreateFAI_InsDoMethod
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @Operator VARCHAR(20),
    @MOName VARCHAR(50) = '' ,      --工单
    @WorkcenterId CHAR(12) = '',
    @LotSN VARCHAR(50) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	DECLARE @NextXJNumber VARCHAR(20);
    DECLARE @QC_FAI_InsId CHAR(12);
   	DECLARE @MOId CHAR(12);
   
    DECLARE @TempPKId TABLE ( Seq INT, PKId CHAR(12) );
    DECLARE @Count INT;
    DECLARE @FAIInspectionItem TABLE
    (
    	Seq INT IDENTITY,
    	ItemName NVARCHAR(50),
		IssuingDivision NVARCHAR(50), 
		InformationSource NVARCHAR(50)
    )
    
    IF LEN(@MOName) = 10
    	SET @MOName = '00' + @MOName;
    
    SELECT @MOId = MOId FROM MO WHERE MOName = @MOName;
   
    --人员校验
    IF NOT EXISTS (
    	SELECT 1 FROM dbo.PersonInfo WHERE PersonNumber = @Operator
    )
    BEGIN
    	SET @I_ReturnMessage = '工号无效，请检查！';
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;
   
	IF ISNULL(@MOId, '') = ''
    BEGIN
        SET @I_ReturnMessage = '工单不存在，请检查！';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
    END;
   
   --线体校验
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.Workcenter
                    WHERE   WorkcenterId = @WorkcenterId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:线体有误，请重新选择！';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
    END;

     				
	--创建出库单主表数据
	EXEC [dbo].[SysGetObjectPKId] '' , 'QC_FAI_Ins' , @QC_FAI_InsId OUTPUT;

	--获取编号
	EXEC [GetQC_FAI_InsName] @NextXJNumber OUTPUT;	

	INSERT  INTO dbo.QC_FAI_Ins(QC_FAI_InsId, InsName, InsStates, InsDes, MOId, WorkcenterId, LotSN, InsResult, InsDate, Inspector, CreateUserId, CreateDate)
	VALUES
	(   @QC_FAI_InsId,        -- QC_FAI_InsId - char(12)
	    @NextXJNumber,       -- InsName - nvarchar(50)
	    '0',        -- InsStates - varchar(20)
	    N'',       -- InsDes - nvarchar(80)
	    @MOId,        -- MOId - char(12)
	    @WorkcenterId,        -- WorkcenterId - char(12)
	    '',       -- LotSN - nvarchar(50)
	    '',        -- InsResult - char(2)
	    GETDATE(), -- InsDate - datetime
	    @Operator,       -- Inspector - nvarchar(50)
	    @I_OrBitUserId,        -- CreateUserId - char(12)
	    GETDATE()  -- CreateDate - datetime
	    )			

	--批量创建巡检明细
	INSERT INTO @FAIInspectionItem(ItemName, IssuingDivision, InformationSource)
	SELECT
		ItemName,IssuingDivision,InformationSource
	FROM dbo.FAIInspectionItem

	SELECT @Count = COUNT(1) FROM @FAIInspectionItem;
	
	INSERT  INTO @TempPKId ( Seq, PKId )
    EXEC dbo.SysGetBatchObjectPKId
        @ObjectId = '' ,
        @ObjectName = N'QC_FAI_InsItem' ,
        @RowCount = @Count;
       
    INSERT INTO dbo.QC_FAI_InsItem(QC_FAI_InsItemId, QC_FAI_InsId, InspectionItemName, IssuingDivision, InformationSource, CheckResult, ReMark, CreateDate)
    
	SELECT b.PKId, @QC_FAI_InsId, a.ItemName, a.IssuingDivision, a.InformationSource,'','',GETDATE()
	FROM @FAIInspectionItem a
	INNER JOIN @TempPKId b ON a.Seq = b.Seq 


	SELECT @NextXJNumber AS QC_FAI_InsName;
	SET @I_ReturnMessage = 'ServerMessage:首件检验单创建成功，单号为：' + @NextXJNumber;
	RETURN 0;     
END;
