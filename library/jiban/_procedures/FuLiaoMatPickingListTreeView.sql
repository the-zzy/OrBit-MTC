
-- =============================================
-- Author:		<Gavin>
-- Create date: <03  2 2012 10:18AM>
-- Description:	为PickingList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[FuLiaoMatPickingListTreeView]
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
    IF @I_PKId <> ''
    BEGIN
			
        SELECT  dbo.PickingList.PickingListId, dbo.PickingList.PickingListName, 
                StatusTable.BillStates AS PickingListStates, dbo.PickingList.CreateDate,
                CASE dbo.PickingList.PickingListStates
                  WHEN '10' THEN '未确认'
                  WHEN '20' THEN '已确认'
                  WHEN '30' THEN '回写SAP成功'
                  WHEN '40' THEN '回写SAP失败'
                  WHEN '50' THEN '已关闭'
                END PickingListStates, dbo.PickingList.PickingListDescription, dbo.PickingList.WorkcenterId,
                dbo.PickingList.PickingListType, dbo.PickingList.IssueDateRequired, dbo.PickingList.CreateUserId,
                CASE dbo.PickingList.PickingListStates
                  WHEN '10' THEN '[RowColor:Y4Z]'
                  WHEN '20' THEN '[RowColor:YDZ]'
                  WHEN '30' THEN '[RowColor:YAZ]'
                  WHEN '40' THEN '[RowColor:YEZ]'
                  WHEN '50' THEN '[RowColor:YEZ]'
                END ColorControlId
        FROM    dbo.PickingList
        LEFT OUTER JOIN (
                          SELECT    BillStates AS BillStatesId,
                                    BillStates.BillStates + ' ' + BillStates.BillStatesDescription AS BillStates
                          FROM      Bill
                          INNER JOIN BillStates ON Bill.BillId = BillStates.BillId
                          WHERE     Bill.BillName = 'PickingList'
                        ) AS StatusTable ON PickingList.PickingListStates = StatusTable.BillStatesId
        WHERE   PickingListId = @I_PKId AND PickingListType = 'FL'
        ORDER BY PickingList.CreateDate DESC;
        RETURN 0;
    END;
			

IF @I_ParentPKId <>''

BEGIN
DECLARE @AccessoryIssueName NVARCHAR(50)
SELECT @AccessoryIssueName=AccessoryIssueName FROM dbo.AccessoryIssue WHERE AccessoryIssueId=@I_ParentPKId
    SELECT  dbo.PickingList.PickingListId, dbo.PickingList.PickingListName,  dbo.PickingList.CreateDate,
            CASE dbo.PickingList.PickingListStates
              WHEN '10' THEN '未确认'
              WHEN '20' THEN '已确认'
              WHEN '30' THEN '回写SAP成功'
              WHEN '40' THEN '回写SAP失败'
              WHEN '50' THEN '已关闭'
            END PickingListStates, dbo.PickingList.PickingListDescription, dbo.PickingList.WorkcenterId,
            dbo.PickingList.PickingListType, dbo.PickingList.IssueDateRequired, dbo.PickingList.CreateUserId,
            CASE dbo.PickingList.PickingListStates
              WHEN '10' THEN '[RowColor:Y4Z]'
              WHEN '20' THEN '[RowColor:YDZ]'
              WHEN '30' THEN '[RowColor:YAZ]'
              WHEN '40' THEN '[RowColor:YEZ]'
              WHEN '50' THEN '[RowColor:YEZ]'
            END ColorControlId
    FROM    dbo.PickingList
    --INNER JOIN SysUser ON SysUser.DivisionId = dbo.PickingList.Divisionid -- AND SysUser.UserId = @I_OrBitUserId
    WHERE   PickingList.CreateDate >= '2018-03-01' AND PickingListType = 'FL' ---and PickingList.Divisionid = DIV10000000T
	AND PickingListName=@AccessoryIssueName
    ORDER BY PickingList.CreateDate DESC;

	RETURN 0
END



    SELECT  dbo.PickingList.PickingListId, dbo.PickingList.PickingListName,  dbo.PickingList.CreateDate,
            CASE dbo.PickingList.PickingListStates
              WHEN '10' THEN '未确认'
              WHEN '20' THEN '已确认'
              WHEN '30' THEN '回写SAP成功'
              WHEN '40' THEN '回写SAP失败'
              WHEN '50' THEN '已关闭'
            END PickingListStates, dbo.PickingList.PickingListDescription, dbo.PickingList.WorkcenterId,
            dbo.PickingList.PickingListType, dbo.PickingList.IssueDateRequired, dbo.PickingList.CreateUserId,
            CASE dbo.PickingList.PickingListStates
              WHEN '10' THEN '[RowColor:Y4Z]'
              WHEN '20' THEN '[RowColor:YDZ]'
              WHEN '30' THEN '[RowColor:YAZ]'
              WHEN '40' THEN '[RowColor:YEZ]'
              WHEN '50' THEN '[RowColor:YEZ]'
            END ColorControlId
    FROM    dbo.PickingList
    --INNER JOIN SysUser ON SysUser.DivisionId = dbo.PickingList.Divisionid -- AND SysUser.UserId = @I_OrBitUserId
    WHERE   PickingList.CreateDate >= '2018-03-01' AND PickingListType = 'FL' ---and PickingList.Divisionid = DIV10000000T
    ORDER BY PickingList.CreateDate DESC;

    RETURN 0;
END;














