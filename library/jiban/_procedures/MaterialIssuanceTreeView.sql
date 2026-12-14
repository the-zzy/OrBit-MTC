
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06  4 2020  3:26PM>
-- Description:	为MaterialIssuance创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MaterialIssuanceTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	--获取登陆用户的工厂和部门
    DECLARE @FactoryId CHAR(12) ,
        @DivisionId CHAR(12);
    SELECT  @FactoryId = FactoryId, @DivisionId = DivisionId
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;
	DECLARE @Productissuemoitem TABLE(Stocklistid VARCHAR(12),Isok BIT)
	INSERT INTO @Productissuemoitem 
	   SELECT  DISTINCT MaterialIssuanceId,isok FROM dbo.ProductIssueMOItem WHERE ISNULL(isok,0) = 0
	
	-- 刷新发料单状态， Add by Wang AL 2021.11.23 
    DECLARE @TempToUpdate TABLE
        (
          [MaterialIssuanceID] CHAR(12)
        );

    INSERT  INTO @TempToUpdate ( MaterialIssuanceID )
            SELECT DISTINCT
                    a.MaterialIssuanceID
            FROM    dbo.MaterialIssuance a
            LEFT JOIN dbo.MaterialIssuanceMO b ON b.MaterialIssuanceId = a.MaterialIssuanceID
            LEFT JOIN dbo.MO c ON c.MOId = b.MOId
            LEFT JOIN dbo.MaterialIssuanceItem d ON d.MaterialIssuanceID = a.MaterialIssuanceID
            WHERE   a.CreateDate >= GETDATE() - 30  AND a.MaterialIssuanceState = '50' AND c.MOERPStatus <> '已结算' AND d.MaterialIssuanceItemID IS NOT NULL;


    DECLARE @ToUpdateId VARCHAR(12);

		-- 声明一个游标， 把数据集放到游标里
    DECLARE curToUpdate CURSOR
    FOR
    SELECT  MaterialIssuanceID
    FROM    @TempToUpdate FOR READ ONLY;
-- 打开游标
    OPEN curToUpdate; 

-- 把游标定位到第一第记录上，
    FETCH NEXT FROM curToUpdate INTO @ToUpdateId;

    WHILE @@FETCH_STATUS = 0
    BEGIN       

        EXEC dbo.RefreshMatIssuanceStatusDoMethod
            @I_ParentPKId = @ToUpdateId;  -- char(12)
       

	-- 把游标定位到下一条记录
        FETCH NEXT FROM curToUpdate
	INTO @ToUpdateId;
    END; 

    CLOSE curToUpdate;
 -- 关闭游标
    DEALLOCATE curToUpdate; -- 释放游标


    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN

        SELECT DISTINCT
                MaterialIssuanceID, CONVERT (VARCHAR(100), MI.CreateDate, 112) AS BillsDate, MaterialIssuanceNO,
                BillState.BillStates + BillState.BillStatesDescription AS MaterialIssuanceState, PA.ProductAllotName,
                
				IIF(stk.Stocklistid IS NULL,PBillState.BillStates + PBillState.BillStatesDescription,'SAP提交失败') AS ProductAllotStatus,
		   --BPA.ProductAllotName as BackProductAllotName,
                MaterialIssuanceDescribe, MaterialIssuanceType, F.FactoryName, Division.DivisionName,
                TD.DivisionName AS ToDivisionName, MI.ToWorkcenterId, TW.WorkcenterName AS ToWorkcenterName,
                MI.MobileCellHeader, MI.CreateUser, MI.CreateDate, MI.ModifyUser, MI.ModifyDate, MI.ApproveUser,
                MI.ApproveDate
        FROM    MaterialIssuance MI ( NOLOCK )
        INNER JOIN Factory F ( NOLOCK ) ON F.FactoryId = MI.FactoryId
        INNER JOIN Division(NOLOCK) ON Division.DivisionId = MI.DivisionId
        INNER JOIN Workcenter TW ( NOLOCK ) ON TW.WorkcenterId = MI.ToWorkcenterId
        INNER JOIN Division TD ( NOLOCK ) ON TD.DivisionId = TW.Divisionid
        LEFT JOIN ProductAllot PA ( NOLOCK ) ON MI.ProductAllotId = PA.ProductAllotId
	    LEFT JOIN @Productissuemoitem STK ON STK.Stocklistid = MI.MaterialIssuanceID
        INNER JOIN (
                     SELECT BillStates.BillStatesId, BillStates.BillStates, BillStates.BillStatesDescription
                     FROM   Bill(NOLOCK)
                     INNER  JOIN BillStates(NOLOCK) ON Bill.BillId = BillStates.BillId
                     WHERE  Bill.BillName = N'MaterialIssuance'
                   ) AS BillState ON MI.MaterialIssuanceState = BillState.BillStates
        LEFT JOIN (
                    SELECT  BillStates.BillStatesId, BillStates.BillStates, BillStates.BillStatesDescription
                    FROM    Bill(NOLOCK)
                    LEFT  JOIN BillStates(NOLOCK) ON Bill.BillId = BillStates.BillId
                    WHERE   Bill.BillName = N'ProductAllot'
                  ) AS PBillState ON PA.ProductAllotStatus = PBillState.BillStates
        WHERE   --MI.FactoryId=@FactoryId AND 
                MaterialIssuanceID = @I_PKId; 
        RETURN 0;
    END;
			 
    IF EXISTS ( SELECT  1
                FROM    MaterialIssuance
                WHERE   MaterialIssuanceID = @I_PKId AND Sequence <> '' OR Sequence IS NOT NULL )
    BEGIN
        SELECT DISTINCT
                MaterialIssuanceID, CONVERT (VARCHAR(100), MI.CreateDate, 112) AS BillsDate, CASE ISNULL(Sequence, '')
                                                                                               WHEN '' THEN ''
                                                                                               ELSE 'C类发料单'
                                                                                             END '发料单类别',
                MaterialIssuanceNO, 
				IIF(STK.Stocklistid IS NULL,BillState.BillStates + BillState.BillStatesDescription,'SAP提交失败') AS MaterialIssuanceState,
                PA.ProductAllotName, PBillState.BillStates + PBillState.BillStatesDescription AS ProductAllotStatus,
		   --BPA.ProductAllotName as BackProductAllotName,
                MaterialIssuanceDescribe, MaterialIssuanceType, F.FactoryName, Division.DivisionName,
                TD.DivisionName AS ToDivisionName, MI.ToWorkcenterId, TW.WorkcenterName AS ToWorkcenterName,
                MI.MobileCellHeader, MI.CreateUser, MI.CreateDate, MI.ModifyUser, MI.ModifyDate, MI.ApproveUser,
                MI.ApproveDate
        FROM    MaterialIssuance MI ( NOLOCK )
        INNER JOIN Factory F ( NOLOCK ) ON F.FactoryId = MI.FactoryId
        INNER JOIN Division(NOLOCK) ON Division.DivisionId = MI.DivisionId
        INNER JOIN Workcenter TW ( NOLOCK ) ON TW.WorkcenterId = MI.ToWorkcenterId
        INNER JOIN Division TD ( NOLOCK ) ON TD.DivisionId = TW.Divisionid
        LEFT JOIN ProductAllot PA ( NOLOCK ) ON MI.ProductAllotId = PA.ProductAllotId
	    LEFT JOIN @Productissuemoitem STK ON STK.Stocklistid = MI.MaterialIssuanceID
        INNER JOIN (
                     SELECT BillStates.BillStatesId, BillStates.BillStates, BillStates.BillStatesDescription
                     FROM   Bill(NOLOCK)
                     INNER  JOIN BillStates(NOLOCK) ON Bill.BillId = BillStates.BillId
                     WHERE  Bill.BillName = N'MaterialIssuance'
                   ) AS BillState ON MI.MaterialIssuanceState = BillState.BillStates
        LEFT JOIN (
                    SELECT  BillStates.BillStatesId, BillStates.BillStates, BillStates.BillStatesDescription
                    FROM    Bill(NOLOCK)
                    LEFT  JOIN BillStates(NOLOCK) ON Bill.BillId = BillStates.BillId
                    WHERE   Bill.BillName = N'ProductAllot'
                  ) AS PBillState ON PA.ProductAllotStatus = PBillState.BillStates
        WHERE   --MI.FactoryId=@FactoryId and 
                (
                  MI.DivisionId = @DivisionId OR TW.Divisionid = @DivisionId
                ) AND (Sequence <> '' OR Sequence IS NOT NULL) AND mi.CreateDate > DATEADD(DAY,-360,GETDATE())
        ORDER BY MI.CreateDate DESC;
        RETURN 0;
    END; 
    RETURN 0;
END;




