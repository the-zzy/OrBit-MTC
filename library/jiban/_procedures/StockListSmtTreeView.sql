
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <05 27 2020  9:54AM>
-- Description:	为StockList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StockListSmtTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1',				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '',		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '',	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '',			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '',	--用户名
    @I_ResourceId CHAR(12) = '',		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '',	--资源名
    @I_PKId CHAR(12) = '',				--主键
    @I_ParentPKId CHAR(12) = '',			--父级主键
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
    DECLARE @FactoryId CHAR(12),
        @DivisionId CHAR(12);
    SELECT  @FactoryId = FactoryId,
            @DivisionId = DivisionId
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;
    DECLARE @Productissuemoitem TABLE ( Stocklistid VARCHAR(12),
                                        Isok BIT );
    INSERT  INTO @Productissuemoitem
            SELECT  DISTINCT
                    StockListID,
                    IsOK
            FROM    dbo.ProductIssueMOItem
            WHERE   ISNULL(IsOK, 0) = 0;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
        BEGIN
            SELECT  StockListId,
                    StockListName,
			   --StockListDescription,
                    BillState.BillStates + ' '
                    + BillState.BillStatesDescription AS StockListStates,
			   --BT.BillTypeDescription AS StockListType ,
                    SL.FactoryId,
                    F.FactoryName + ' ' + F.FactoryDescription AS FactoryName,
                    SL.DivisionId,
                    D.DivisionName,
                    CreateUser,
                    SL.CreateDate,
                    ModifyUser,
                    SL.ModifyDate,
                    ApproveDate
            FROM    StockList SL
                    LEFT JOIN Division D ON D.DivisionId = SL.DivisionId
                    INNER JOIN Factory F ON F.FactoryId = SL.FactoryId
                    INNER JOIN ( SELECT BillStates.BillStatesId,
                                        BillStates.BillStates,
                                        BillStates.BillStatesDescription
                                 FROM   Bill
                                        INNER  JOIN BillStates ON Bill.BillId = BillStates.BillId
                                 WHERE  Bill.BillName = N'StockList'
                               ) AS BillState ON SL.StockListStates = BillState.BillStates
                    INNER JOIN BillType BT ON BT.BillTypeName = SL.StockListType
            WHERE   StockListId = @I_PKId
            UNION ALL
            SELECT  SL.MaterialIssuanceID AS StockListId,
                    SL.MaterialIssuanceNO StockListName,
                    BillState.BillStates + ' '
                    + BillState.BillStatesDescription AS StockListStates,
			   --BT.BillTypeDescription AS StockListType ,
                    SL.FactoryId,
                    F.FactoryName + ' ' + F.FactoryDescription AS FactoryName,
                    SL.DivisionId,
                    D.DivisionName,
                    CreateUser,
                    SL.CreateDate,
                    ModifyUser,
                    SL.ModifyDate,
                    ApproveDate
            FROM    dbo.MaterialIssuance SL
                    LEFT JOIN Division D ON D.DivisionId = SL.DivisionId
                    INNER JOIN Factory F ON F.FactoryId = SL.FactoryId
                    INNER JOIN ( SELECT BillStates.BillStatesId,
                                        BillStates.BillStates,
                                        BillStates.BillStatesDescription
                                 FROM   Bill
                                        INNER  JOIN BillStates ON Bill.BillId = BillStates.BillId
                                 WHERE  Bill.BillName = N'StockList'
                               ) AS BillState ON SL.MaterialIssuanceState = BillState.BillStates
                    INNER JOIN BillType BT ON BT.BillTypeName = SL.MaterialIssuanceType
                                              AND SL.MaterialIssuanceID = @I_PKId;
            RETURN 0;

        END;
			
		--向前台返回所有的数据时执行    
  
    SELECT DISTINCT
            SL.MaterialIssuanceID AS StockListId,
            SL.MaterialIssuanceNO StockListName,
            BillState.BillStates + ' ' + BillState.BillStatesDescription AS StockListStates,
            SL.MaterialIssuanceType AS StockListType,
            f.WorkcenterName AS WorkCentername,
			 --  F.FactoryName +' '+F.FactoryDescription AS FactoryName,
			 --  SL.DivisionId,
			--   D.DivisionName,
            CreateUser
			   --CONVERT(CHAR,SL.CreateDate,23) AS CrreateDate,
			   --ModifyUser
    FROM    dbo.MaterialIssuance SL
            left JOIN dbo.Workcenter F ON F.WorkcenterId = SL.ToWorkcenterId
            INNER JOIN ( SELECT BillStates.BillStatesId,
                                BillStates.BillStates,
                                BillStates.BillStatesDescription
                         FROM   Bill
                                INNER  JOIN BillStates ON Bill.BillId = BillStates.BillId
                         WHERE  Bill.BillName = N'StockList'
                       ) AS BillState ON SL.MaterialIssuanceState = BillState.BillStates
            INNER JOIN BillType BT ON BT.BillTypeName = SL.MaterialIssuanceType
    WHERE   SL.CreateDate >= GETDATE() - 20
            AND SL.MaterialIssuanceState >= '30'
	UNION ALL
     
	  SELECT  StockListId,
            StockListName,
			   --StockListDescription,
            BillState.BillStates + ' ' + BillState.BillStatesDescription AS StockListStates,
            SL.StockListType AS StockListType,
            'A料不分线体' AS WorkCentername,
			--   F.FactoryName +' '+F.FactoryDescription AS FactoryName,
			  -- SL.DivisionId,
			--   D.DivisionName,
            CreateUser
			  --CONVERT(CHAR, SL.CreateDate,23) AS Createdate,
			  -- ModifyUser
    FROM    StockList SL
            LEFT JOIN Division D ON D.DivisionId = SL.DivisionId
            INNER JOIN Factory F ON F.FactoryId = SL.FactoryId
            INNER JOIN ( SELECT BillStates.BillStatesId,
                                BillStates.BillStates,
                                BillStates.BillStatesDescription
                         FROM   Bill
                                INNER  JOIN BillStates ON Bill.BillId = BillStates.BillId
                         WHERE  Bill.BillName = N'StockList'
                       ) AS BillState ON SL.StockListStates = BillState.BillStates
            INNER JOIN BillType BT ON BT.BillTypeName = SL.StockListType
    WHERE   SL.CreateDate >= GETDATE() - 20
            AND SL.StockListStates >= '30'
    RETURN 0;
END;



