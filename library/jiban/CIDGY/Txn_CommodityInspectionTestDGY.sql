
-- =============================================
-- Author:		<yinhai>
-- Create date: <2020.04.02>
-- Update data: <>
-- Description:	商检打高压测试
-- =============================================
CREATE PROCEDURE [dbo].[Txn_CommodityInspectionTestDGY]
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
    @I_Parameter NVARCHAR(100) = '' ,       --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @SerialNumber NVARCHAR(50) = '' ,
    @TSerialNumber NVARCHAR(50) = '' ,
    @Inspector NVARCHAR(50) = '' ,
    @TestCase NVARCHAR(500) = '' ,
    @ObligateOptions7 NVARCHAR(100) = '' ,
    @ObligateOptions8 NVARCHAR(100) = '' ,
    @ObligateOptions9 NVARCHAR(100) = '' ,
    @TestCount INT = 0 ,
    @FromDate DATETIME = NULL ,
    @EndDate DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    DECLARE @CommodityInspectionName NVARCHAR(100);
    DECLARE @Models NVARCHAR(100);
    DECLARE @ActualBadnessReason NVARCHAR(100);
    DECLARE @ReplaceParts NVARCHAR(100);
    DECLARE @TTestCase NVARCHAR(500);
    DECLARE @TObligateOptions1 NVARCHAR(100);
    DECLARE @TObligateOptions2 NVARCHAR(100);
    DECLARE @TObligateOptions3 NVARCHAR(100);

    DECLARE @CommodityInspectionWIPId CHAR(12)= '';
    DECLARE @CommodityInspectionLogId CHAR(12) = '';
    DECLARE @CommodityInspectionItemId CHAR(12) = '';
    DECLARE @CommodityInspectionTestId CHAR(12) = '';
    DECLARE @Type NVARCHAR(50) = '';
    DECLARE @batchnum VARCHAR(50)= '';

    IF ISNULL(@I_Sender, '') = 'MyButton'
    BEGIN
        IF ISNULL(@Inspector, '') = ''
        BEGIN
            SELECT  'NGFace.png' AS ScanResult;
            SET @I_ExceptionFieldName = 'Serviceman';
            SET @I_ReturnMessage = 'ServerMessage:检验员为空，请扫描！';
            RETURN -1;

        END;

        IF NOT EXISTS ( SELECT  1
                        FROM    EMR_PersonInfo WITH ( NOLOCK )
                        INNER JOIN PersonInfo WITH ( NOLOCK ) ON PersonInfo.PersonInfoId = EMR_PersonInfo.PersonInfoId
                        WHERE   PersonInfo.PersonNumber = @Inspector AND PersonInfo.IsActivity = 1 )
        BEGIN
            SELECT  '' AS Inspector, 'NGFace.png' AS ScanResultt;
            SET @I_ExceptionFieldName = 'Inspector';
            SET @I_ReturnMessage = 'ServerMessage:非EMR员工或已离职,不允许操作';
            RETURN -1;
        END;
        IF NOT EXISTS ( SELECT  1
                        FROM    CommodityInspectionTest WITH ( NOLOCK )
                        WHERE   SerialNumber = @SerialNumber AND IsCancel = 0 AND TestCase = 'OK' AND TestItem = '白平衡' )
        BEGIN
				   
            SELECT  '' AS CommodityInspectionName, '' AS Models, '' AS TSerialNumber, '' AS ActualBadnessReason,
                    '' AS ReplaceParts, '' AS TestCase, '' AS ObligateOptions1, '' AS ObligateOptions2,
                    '' AS ObligateOptions3, '' AS SerialNumber, '' AS TSerialNumber, 'NGFace.png' AS ScanResult,
                    'left.png' AS WarnImage, 0 AS TestCount;
            SET @I_ExceptionFieldName = 'SerialNumber';
            SET @I_ReturnMessage = 'ServerMessage:扫描的整机条码没有白平衡测试或者无效！';
            RETURN -1;
        END;
        ELSE
        BEGIN
            SELECT  @CommodityInspectionName = CommodityInspectionRepair.CommodityInspectionName,
                    @Models = CommodityInspectionRepair.Models,
                    @ActualBadnessReason = CommodityInspectionRepair.ActualBadnessReason,
                    @ReplaceParts = CommodityInspectionRepair.ReplaceParts,
                    @TTestCase = CommodityInspectionTest.TestCase,
                    @TObligateOptions1 = CommodityInspectionTest.ObligateOptions1,
                    @TObligateOptions2 = CommodityInspectionTest.ObligateOptions2,
                    @TObligateOptions3 = CommodityInspectionTest.ObligateOptions3,
                    @TestCount = ISNULL(CommodityInspectionLog.TestCount, 0),
                    @batchnum = CommodityInspectionItem.BatchNumber
            FROM    CommodityInspectionRepair WITH ( NOLOCK )
            LEFT JOIN CommodityInspectionTest WITH ( NOLOCK ) ON CommodityInspectionRepair.SerialNumber = CommodityInspectionTest.SerialNumber AND CommodityInspectionTest.IsCancel = 0 AND CommodityInspectionTest.TestItem = '白平衡'
            LEFT JOIN CommodityInspectionItem WITH ( NOLOCK ) ON CommodityInspectionItem.SerialNumber = CommodityInspectionRepair.SerialNumber
            LEFT JOIN CommodityInspectionLog WITH ( NOLOCK ) ON CommodityInspectionLog.CommodityInspectionItemId = CommodityInspectionItem.CommodityInspectionItemId AND CommodityInspectionLog.isNew = 1 AND CommodityInspectionLog.LogType = 1
            WHERE   CommodityInspectionRepair.SerialNumber = @SerialNumber AND CommodityInspectionRepair.IsCancel = 0;
					 
            SELECT  @CommodityInspectionName AS CommodityInspectionName, @Models AS Models,
                    @SerialNumber AS TSerialNumber, @ActualBadnessReason AS ActualBadnessReason,
                    @ReplaceParts AS ReplaceParts, @TTestCase AS TestCase, @TObligateOptions1 AS ObligateOptions1,
                    @TObligateOptions2 AS ObligateOptions2, @batchnum AS ObligateOptions7,
                    @TObligateOptions3 AS ObligateOptions3, '' AS SerialNumber, 'down.png' AS WarnImage,
                    'SmilingFace.png' AS ScanResult, @TestCount + 1 AS TestCount;
            SET @I_ExceptionFieldName = 'TestCase';
            RETURN 0;
        END;
    END;
	--提交
    IF ISNULL(@I_Sender, '') = 'Submit'
    BEGIN
        IF ISNULL(@Inspector, '') = ''
        BEGIN
            SELECT  'NGFace.png' AS ScanResult;
            SET @I_ExceptionFieldName = 'Serviceman';
            SET @I_ReturnMessage = 'ServerMessage:检验员为空，请扫描！';
            RETURN -1;

        END;

        IF NOT EXISTS ( SELECT  1
                        FROM    EMR_PersonInfo WITH ( NOLOCK )
                        INNER JOIN PersonInfo WITH ( NOLOCK ) ON PersonInfo.PersonInfoId = EMR_PersonInfo.PersonInfoId
                        WHERE   PersonInfo.PersonNumber = @Inspector AND PersonInfo.IsActivity = 1 )
        BEGIN
            SELECT  '' AS Inspector, 'NGFace.png' AS ScanResultt;
            SET @I_ExceptionFieldName = 'Inspector';
            SET @I_ReturnMessage = 'ServerMessage:非EMR员工或已离职,不允许操作';
            RETURN -1;
        END;

        IF ISNULL(@TSerialNumber, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请扫描整机条码！';
            SELECT  'NGFace.png' AS ScanResult, 'down.png' AS WarnImage;
            SET @I_ExceptionFieldName = 'SerialNumber';
            RETURN -1;
        END;
        IF ISNULL(@TestCase, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请输入测试情况！';
            SELECT  'NGFace.png' AS ScanResult, 'down.png' AS WarnImage;
            SET @I_ExceptionFieldName = 'TestCase';
            RETURN -1;
        END;
        IF ISNULL(@TestCase, '') NOT IN ( 'OK', 'NG' )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:测试情况请输入OK或者NG！';
            SELECT  'NGFace.png' AS ScanResult, 'down.png' AS WarnImage;
            SET @I_ExceptionFieldName = 'TestCase';
            RETURN -1;
        END;

	     --获取基本信息
        SELECT  @CommodityInspectionItemId = CommodityInspectionItem.CommodityInspectionItemId,
                @CommodityInspectionName = CommodityInspectionRepair.CommodityInspectionName,
                @Models = CommodityInspectionRepair.Models,
                @ActualBadnessReason = CommodityInspectionRepair.ActualBadnessReason,
                @ReplaceParts = CommodityInspectionRepair.ReplaceParts, @TTestCase = CommodityInspectionTest.TestCase,
                @TObligateOptions1 = CommodityInspectionTest.ObligateOptions1,
                @TObligateOptions2 = CommodityInspectionTest.ObligateOptions2,
                @TObligateOptions3 = CommodityInspectionTest.ObligateOptions3
			   -- ,
			   --@TestCount=isnull(CommodityInspectionLog.TestCount,0)
        FROM    CommodityInspectionRepair WITH ( NOLOCK )
        LEFT JOIN CommodityInspectionTest WITH ( NOLOCK ) ON CommodityInspectionRepair.SerialNumber = CommodityInspectionTest.SerialNumber AND CommodityInspectionTest.IsCancel = 0 AND CommodityInspectionTest.TestItem = '白平衡' AND TestCase = 'OK'
        LEFT JOIN CommodityInspectionItem WITH ( NOLOCK ) ON CommodityInspectionItem.SerialNumber = CommodityInspectionRepair.SerialNumber
        LEFT JOIN CommodityInspectionLog WITH ( NOLOCK ) ON CommodityInspectionLog.CommodityInspectionItemId = CommodityInspectionItem.CommodityInspectionItemId AND CommodityInspectionLog.isNew = 1 AND CommodityInspectionLog.LogType = 1
        WHERE   CommodityInspectionRepair.SerialNumber = @TSerialNumber AND CommodityInspectionRepair.IsCancel = 0;
		
        SELECT  @CommodityInspectionTestId = ISNULL(CommodityInspectionTestId, '')
        FROM    CommodityInspectionTest WITH ( NOLOCK )
        WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 AND TestItem = '打高压' AND TestCase = 'OK';
        IF ISNULL(@CommodityInspectionTestId, '') <> ''
        BEGIN
            SELECT  @TestCount = MAX(ISNULL(TestCount, 0))
            FROM    dbo.CommodityInspectionTest WITH ( NOLOCK )
            WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 AND TestItem = '打高压';
            SET @TestCount = @TestCount + 1;
            UPDATE  CommodityInspectionTest
            SET     TestDate = CONVERT(VARCHAR(100), GETDATE(), 111), TestCase = @TestCase,
                    ObligateOptions1 = @ObligateOptions7, ObligateOptions2 = @ObligateOptions8,
                    ObligateOptions3 = @ObligateOptions9, TestCount = @TestCount
            WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 AND TestItem = '打高压' AND TestCase = 'OK';


			 --插入工序状态
            IF NOT EXISTS ( SELECT  1
                            FROM    CommodityInspectionWIP WITH ( NOLOCK )
                            WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 )
            BEGIN
                EXEC [dbo].[SysGetObjectPKId]
                    @ObjectName = 'CommodityInspectionWIP' ,
                    @PKID = @CommodityInspectionWIPId OUTPUT;
                INSERT  INTO CommodityInspectionWIP ( CommodityInspectionWIPId, Process, CommodityInspectionName, Models,
                                                      SerialNumber, ResourceId, UserId )
                VALUES  ( @CommodityInspectionWIPId, '测试', @CommodityInspectionName, @Models, @TSerialNumber,
                          @I_ResourceId, @I_OrBitUserId );

            END;
            ELSE
            BEGIN
                UPDATE  CommodityInspectionWIP
                SET     Process = '测试', ResourceId = @I_ResourceId, UserId = @I_OrBitUserId
                WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0;  

            END;

			 ---写入记录档
            UPDATE  CommodityInspectionLog
            SET     isNew = 0
            WHERE   CommodityInspectionItemId = @CommodityInspectionItemId AND isNew = 1 AND LogType = 1;
            EXEC [dbo].[SysGetObjectPKId]
                @ObjectName = 'CommodityInspectionLog' ,
                @PKID = @CommodityInspectionLogId OUTPUT;	
            INSERT  INTO CommodityInspectionLog ( CommodityInspectionLogId, CommodityInspectionItemId, LogType, SourceId,
                                                  Inspector, ActualBadnessReason, ReplaceParts, TestCase, TestCount,
                                                  CreateUser, CreateDate )
            VALUES  ( @CommodityInspectionLogId, @CommodityInspectionItemId, 1, @CommodityInspectionTestId, @Inspector,
                      @ActualBadnessReason, @ReplaceParts, @TestCase, @TestCount, @I_OrBitUserId, GETDATE() );
			
			
            SET @I_ReturnMessage = 'ServerMessage:整机条码：' + @SerialNumber + '提交成功！';
            SELECT  '' AS CommodityInspectionName, '' AS Models, '' AS TSerialNumber, '' AS ActualBadnessReason,
                    '' AS ReplaceParts, '' AS TestCase, '' AS ObligateOptions1, '' AS ObligateOptions2,
                    '' AS ObligateOptions3, '' AS SerialNumber, '' AS TSerialNumber, 'left.png' AS WarnImage,
                    'SmilingFace.png' AS ScanResult, 0 AS TestCount;
            SET @I_ExceptionFieldName = 'SerialNumber';
            RETURN 0;
        END;
        ELSE
        BEGIN
            SELECT  @TestCount = MAX(ISNULL(TestCount, 0)) + 1
            FROM    dbo.CommodityInspectionTest
            WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 AND TestItem = '打高压';
		       --申请主PK
            EXEC [dbo].[SysGetObjectPKId]
                @ObjectName = 'CommodityInspectionTest' ,
                @PKID = @CommodityInspectionTestId OUTPUT;	
            INSERT  INTO CommodityInspectionTest ( CommodityInspectionTestId, TestDate, CommodityInspectionName, Models,
                                                   SerialNumber, ActualBadnessReason, ReplaceParts, Inspector, TestCase,
                                                   ObligateOptions1, ObligateOptions2, ObligateOptions3, ResourceId,
                                                   UserId, TestCount, TestItem )
            VALUES  ( @CommodityInspectionTestId, CONVERT(VARCHAR(100), GETDATE(), 111), @CommodityInspectionName,
                      @Models, @TSerialNumber, @ActualBadnessReason, @ReplaceParts, @Inspector, @TestCase,
                      @ObligateOptions7, @ObligateOptions8, @ObligateOptions9, @I_ResourceId, @I_OrBitUserId, @TestCount,
                      '打高压' );

            IF @TestCase = 'OK'
            BEGIN
			
				 --插入工序状态
                IF NOT EXISTS ( SELECT  1
                                FROM    CommodityInspectionWIP WITH ( NOLOCK )
                                WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 )
                BEGIN
                    EXEC [dbo].[SysGetObjectPKId]
                        @ObjectName = 'CommodityInspectionWIP' ,
                        @PKID = @CommodityInspectionWIPId OUTPUT;
                    INSERT  INTO CommodityInspectionWIP ( CommodityInspectionWIPId, Process, CommodityInspectionName,
                                                          Models, SerialNumber, ResourceId, UserId )
                    VALUES  ( @CommodityInspectionWIPId, '测试', @CommodityInspectionName, @Models, @TSerialNumber,
                              @I_ResourceId, @I_OrBitUserId );
					
                END;
                ELSE
                BEGIN
                    UPDATE  CommodityInspectionWIP
                    SET     Process = '测试', ResourceId = @I_ResourceId, UserId = @I_OrBitUserId
                    WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0;  
				  
                END;
            END;

			 ---写入记录档
            UPDATE  CommodityInspectionLog
            SET     isNew = 0
            WHERE   CommodityInspectionItemId = @CommodityInspectionItemId AND isNew = 1 AND LogType = 1;
            SELECT  @CommodityInspectionItemId = CommodityInspectionItemId
            FROM    CommodityInspectionItem WITH ( NOLOCK )
            WHERE   SerialNumber = @TSerialNumber;
            EXEC [dbo].[SysGetObjectPKId]
                @ObjectName = 'CommodityInspectionLog' ,
                @PKID = @CommodityInspectionLogId OUTPUT;	
            INSERT  INTO CommodityInspectionLog ( CommodityInspectionLogId, CommodityInspectionItemId, LogType, SourceId,
                                                  Inspector, ActualBadnessReason, ReplaceParts, TestCase, TestCount,
                                                  CreateUser, CreateDate )
            VALUES  ( @CommodityInspectionLogId, @CommodityInspectionItemId, 1, @CommodityInspectionTestId, @Inspector,
                      @ActualBadnessReason, @ReplaceParts, @TestCase, @TestCount, @I_OrBitUserId, GETDATE() );


            SELECT  '' AS CommodityInspectionName, '' AS Models, '' AS TSerialNumber, '' AS ActualBadnessReason,
                    '' AS ReplaceParts, '' AS TestCase, '' AS ObligateOptions1, '' AS ObligateOptions2,
                    '' AS ObligateOptions3, '' AS SerialNumber, '' AS TSerialNumber, 'left.png' AS WarnImage,
                    'SmilingFace.png' AS ScanResult, 0 AS TestCount;
            SET @I_ExceptionFieldName = 'SerialNumber';
            SET @I_ReturnMessage = 'ServerMessage:整机条码：' + @SerialNumber + '提交成功！';
            RETURN 0;
		     
        END;


    END;
	--撤销
    IF ISNULL(@I_Sender, '') = 'Revoke'
    BEGIN
	   
        IF EXISTS ( SELECT  1
                    FROM    CommodityInspectionTest WITH ( NOLOCK )
                    WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 AND TestItem = '打高压' )
        BEGIN
		      
            SELECT TOP 1
                    @CommodityInspectionItemId = ISNULL(CommodityInspectionItemId, '')
            FROM    CommodityInspectionItem WITH ( NOLOCK )
            WHERE   SerialNumber = @TSerialNumber;
			  ---删除最后一笔记录
            SELECT  @CommodityInspectionLogId = ISNULL(CommodityInspectionLogId, '')
            FROM    CommodityInspectionLog A WITH ( NOLOCK )
            WHERE   CreateDate = (
                                   SELECT   MAX(CreateDate)
                                   FROM     CommodityInspectionLog B
                                   WHERE    A.CommodityInspectionItemId = B.CommodityInspectionItemId AND B.CommodityInspectionItemId = @CommodityInspectionItemId
                                 );
            IF ISNULL(@CommodityInspectionLogId, '') <> ''
                DELETE  CommodityInspectionLog
                WHERE   CommodityInspectionLogId = @CommodityInspectionLogId;

            UPDATE  CommodityInspectionTest
            SET     IsCancel = 1
            WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 AND TestItem = '打高压';

            SET @I_ReturnMessage = 'ServerMessage:整机条码：' + @TSerialNumber + '撤销成功！';
            SELECT  '' AS CommodityInspectionName, '' AS Models, '' AS TSerialNumber, '' AS ActualBadnessReason,
                    '' AS ReplaceParts, '' AS TestCase, '' AS ObligateOptions1, '' AS ObligateOptions2,
                    '' AS ObligateOptions3, '' AS SerialNumber, '' AS TSerialNumber, 'left.png' AS WarnImage,
                    'SmilingFace.png' AS ScanResult, 0 AS TestCount;
            SET @I_ExceptionFieldName = 'SerialNumber';
            RETURN 0;
        END;
        ELSE
        BEGIN
            SELECT  '' AS CommodityInspectionName, '' AS Models, '' AS TSerialNumber, '' AS ActualBadnessReason,
                    '' AS ReplaceParts, '' AS TestCase, '' AS ObligateOptions1, '' AS ObligateOptions2,
                    '' AS ObligateOptions3, '' AS SerialNumber, '' AS TSerialNumber, 'left.png' AS WarnImage,
                    'SmilingFace.png' AS ScanResult, 0 AS TestCount;
            SET @I_ExceptionFieldName = 'SerialNumber';
			 
            SET @I_ReturnMessage = 'ServerMessage:请扫描整机条码！';
            RETURN -1;
        END;
	
	    --插入工序状态
        IF NOT EXISTS ( SELECT  1
                        FROM    CommodityInspectionWIP WITH ( NOLOCK )
                        WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0 )
        BEGIN
            EXEC [dbo].[SysGetObjectPKId]
                @ObjectName = 'CommodityInspectionWIP' ,
                @PKID = @CommodityInspectionWIPId OUTPUT;
            INSERT  INTO CommodityInspectionWIP ( CommodityInspectionWIPId, Process, CommodityInspectionName, Models,
                                                  SerialNumber, ResourceId, UserId )
            VALUES  ( @CommodityInspectionWIPId, '白平衡', @CommodityInspectionName, @Models, @TSerialNumber, @I_ResourceId,
                      @I_OrBitUserId );

        END;
        ELSE
        BEGIN
            UPDATE  CommodityInspectionWIP
            SET     Process = '白平衡', ResourceId = @I_ResourceId, UserId = @I_OrBitUserId
            WHERE   SerialNumber = @TSerialNumber AND IsCancel = 0;  

        END;

    END;
    IF ISNULL(@I_Sender, '') = 'ExportData'
    BEGIN   
        IF @FromDate IS NULL OR @EndDate IS NULL
        BEGIN
            SET @I_ExceptionFieldName = 'Fromdate';
            SET @I_ReturnMessage = 'ServerMessage:请输入开始与结束日期！';
            RETURN -1;
        END;
        SELECT DISTINCT
					--CONVERT(varchar(100), createdate, 111) AS createdate
                TestDate, [CommodityInspectionName], [Models], [SerialNumber], [TestCount], [ActualBadnessReason],
                [ReplaceParts], [TestCase], [Inspector], [ObligateOptions1] ObligateOptions7,
                [ObligateOptions2] ObligateOptions8, [ObligateOptions3] ObligateOptions9
        FROM    CommodityInspectionTest WITH ( NOLOCK )
        WHERE   IsCancel = 0 AND TestItem = '打高压' AND CONVERT(CHAR, CreateDate, 23) >= CONVERT(CHAR, @FromDate, 23) AND CONVERT(CHAR, CreateDate, 23) <= CONVERT(CHAR, @EndDate, 23)
        ORDER BY TestDate DESC;
        SELECT  '' AS CommodityInspectionName, '' AS Models, '' AS TSerialNumber, '' AS ActualBadnessReason,
                '' AS ReplaceParts, '' AS TestCase, '' AS ObligateOptions1, '' AS ObligateOptions2,
                '' AS ObligateOptions3, '' AS SerialNumber, '' AS TSerialNumber, 0 AS TestCount;
        RETURN 0;

    END;
    
    RETURN 0;

END;

















