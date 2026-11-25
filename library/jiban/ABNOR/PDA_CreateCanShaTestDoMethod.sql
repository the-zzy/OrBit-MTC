-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.05.27>
-- Description:	<创建掺沙实验>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.PDA_CreateCanShaTestDoMethod @I_Sender NVARCHAR(200) = '',                    --客户端执行按钮
                                                  @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,      --返回的信息,支持多语言
                                                  @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT, --向客户端报告引起冲突的字段
                                                  @I_LanguageId CHAR(1) = '1',                     --客户端传入的语言ID
                                                  @I_PlugInCommand VARCHAR(5) = '',                --插件命令
                                                  @I_OrBitUserId CHAR(12) = '',                    --用户ID
                                                  @I_OrBitUserName NVARCHAR(100) = '',             --用户名
                                                  @I_ResourceId CHAR(12) = '',                     --资源ID(如果资源不在资源清单中，那么它将是空的)
                                                  @I_ResourceName NVARCHAR(100) = '',              --资源名
                                                  @I_PKid CHAR(12) = '',                           --主键
                                                  @I_ParentPKId CHAR(12) = '',                     --父级主键
                                                  @I_Parameter NVARCHAR(MAX) = '',                 --插件参数
                                                                                                   --以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
                                                  @Operator VARCHAR(20),
                                                  @MOId CHAR(12) = '',                             --工单
                                                  @WorkcenterId CHAR(12) = '',
                                                  @LotSN NVARCHAR(50) = '',
                                                  @WeiHao VARCHAR(50) = '',
                                                  @TestItemName NVARCHAR(50) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @CanShaTestId CHAR(12);



    --人员校验
    IF NOT EXISTS (SELECT 1 FROM dbo.PersonInfo WHERE PersonNumber = @Operator)
    BEGIN
        SET @I_ReturnMessage = '工号无效，请检查！';
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;
    IF ISNULL(@MOId, '') = '' AND @WorkcenterId NOT IN ('WKC100000093','WKC1000000AD','WKC1000000AE')
    BEGIN
        SET @I_ReturnMessage = '线体未找到生产工单，请检查！';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
    END;

    --线体校验
    IF NOT EXISTS (SELECT 1 FROM dbo.Workcenter WHERE WorkcenterId = @WorkcenterId)
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:线体有误，请重新选择！';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
    END;


    --创建出库单主表数据
    EXEC [dbo].[SysGetObjectPKId] '', 'CanShaTest', @CanShaTestId OUTPUT;

	--IF NOT EXISTS(SELECT 1 FROM lot WHERE lotsn = @LotSN)
	--BEGIN
    
	--	SET @I_ReturnMessage = 'ServerMessage:批号不存在，请重新扫描！';
 --       SET @I_ExceptionFieldName = 'LotSN';
 --       RETURN -1;

	--END
    

    ----获取编号
    --EXEC [GetQC_FAI_InsName] @NextXJNumber OUTPUT;	

    INSERT INTO dbo.CanShaTest(CanShaTestId, MOId, WorkcenterId, LotSN, TestItemName, WeiHao, TestBeginDate, TestUser, TestEndDate, TestResult, ResultUser)
    VALUES
    (   @CanShaTestId, -- CanShaTestId - char(12)
        ISNULL(@MOId,''),         -- MOId - char(12)
        @WorkcenterId, -- WorkcenterId - char(12)
        @LotSN,        -- LotSN - nvarchar(50)
        @TestItemName, -- TestItemName - nvarchar(50)
        @WeiHao,       -- WeiHao - varchar(50)
        GETDATE(),     -- TestBeginDate - datetime
        @Operator,     -- TestUser - nvarchar(50)
        NULL,          -- TestEndDate - datetime
        '',            -- TestResult - char(10)
        N''            -- ResultUser - nvarchar(50)
        )

	SELECT  '' AS LotSN,'' AS WeiHao,'' AS TestItemName
    SET @I_ReturnMessage = 'ServerMessage:掺沙实验记录成功！';
    SET @I_ExceptionFieldName = 'WorkcenterName';
    RETURN 0;
END;
