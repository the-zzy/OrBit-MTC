-- =============================================
-- Author:		<LIZH>
-- Create date: <2023.07.28>
-- Update date: <2023.07.28>
-- Description:	<创建巡检单>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE [dbo].[PDA_CreateInspectionRecord]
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
    @Operator NVARCHAR(50) = '' ,
    @FactoryName NVARCHAR(50) = '' ,
    @InspectionType NVARCHAR(50) = '' ,      --巡检类型
    @WorkcenterId CHAR(12) = ''      --线体
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @NextXJNumber VARCHAR(20);
    DECLARE @InspectionRecordId CHAR(12);
   
    DECLARE @TempPKId TABLE ( Seq INT, PKId CHAR(12) );
    DECLARE @Count INT;
    DECLARE @InspectionRecordItem TABLE
        (
          Seq INT IDENTITY ,
          InspectionKey NVARCHAR(50) ,
          InspecttionItem NVARCHAR(50) ,
          InspectionChild NVARCHAR(MAX)
        );
   
    --人员校验
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.PersonInfo
                    WHERE   PersonNumber = @Operator AND IsActivity = 1 )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:工号无效，请检查！';
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;

	--巡检类型校验
    IF ISNULL(@InspectionType, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请输入巡检类型！';
        SET @I_ExceptionFieldName = 'InspectionType';
        RETURN -1;
    END;
	
    IF @InspectionType LIKE '%DIP%' AND @FactoryName = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:DIP请选择工厂！';
        SET @I_ExceptionFieldName = 'InspectionType';
        RETURN -1;
    END;

	--线体校验
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.Workcenter
                    WHERE   WorkcenterId = @WorkcenterId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:线体不存在，请检查！';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
    END;

     				
	--创建出库单主表数据
    EXEC [dbo].[SysGetObjectPKId]
        '' ,
        'InspectionRecord' ,
        @InspectionRecordId OUTPUT;

	--获取编号
    EXEC [GetInspectionName]
        @NextXJNumber OUTPUT;	

    INSERT  INTO dbo.InspectionRecord ( InspectionRecordId, InspectionName, InspectionType, FactoryName, Status,
                                        WorkcenterId, CreateUser )
    VALUES  ( @InspectionRecordId, @NextXJNumber, @InspectionType, IIF(@InspectionType LIKE '%DIP%', @FactoryName, '基板'),
              0, @WorkcenterId, @Operator );				

	--批量创建巡检明细
    INSERT  INTO @InspectionRecordItem ( InspectionKey, InspecttionItem, InspectionChild )
            SELECT  a.ItemName, b.ItemName, c.ItemName
            FROM    dbo.InspectionConfig d
            INNER JOIN dbo.InspectionConfigItem a ON a.ParentId = d.InspectionConfigId
            INNER JOIN dbo.InspectionConfigItem b ON a.InspectionConfigItemId = b.ParentId
            INNER JOIN dbo.InspectionConfigItem c ON b.InspectionConfigItemId = c.ParentId
            WHERE   d.InspectionType = @InspectionType;

    SELECT  @Count = COUNT(1)
    FROM    @InspectionRecordItem;
	
    INSERT  INTO @TempPKId ( Seq, PKId )
            EXEC dbo.SysGetBatchObjectPKId
                @ObjectId = '' ,
                @ObjectName = N'InspectionRecordItem' ,
                @RowCount = @Count;
       
    INSERT  INTO dbo.InspectionRecordItem ( InspectionRecordItemId, InspectionRecordId, InspectionKey, InspecttionItem,
                                            InspectionChild, InspectionResult, Remark, CreateUser )
            SELECT  b.PKId, @InspectionRecordId, a.InspectionKey, a.InspecttionItem, a.InspectionChild,
                    IIF(@InspectionType = 'SMT', '', 'PASS'), '', @Operator
            FROM    @InspectionRecordItem a
            INNER JOIN @TempPKId b ON a.Seq = b.Seq; 


    SELECT  @NextXJNumber AS InspectionName;
    SET @I_ReturnMessage = 'ServerMessage:巡检单创建成功，单号为：' + @NextXJNumber;
    RETURN 0;  
	   
END;


