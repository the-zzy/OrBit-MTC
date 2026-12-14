
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  2 2020  5:19PM>
-- Description:	为LXPickingList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LXPickingListTreeView]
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


    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  LXPickingList.LXPickingListId, LXPickingList.PickingListName, LXPickingList.OANumber,
                StatusTable.BillStates AS PickingListtatus, LXPickingList.CreateDate
        FROM    LXPickingList
        LEFT OUTER JOIN (
                          SELECT    BillStates AS BillStatesId,
                                    BillStates.BillStates + ' ' + BillStates.BillStatesDescription AS BillStates
                          FROM      Bill
                          INNER JOIN BillStates ON Bill.BillId = BillStates.BillId
                          WHERE     Bill.BillName = 'LXPickingList'
                        ) AS StatusTable ON LXPickingList.PickingListStatus = StatusTable.BillStatesId
        WHERE   LXPickingList.LXPickingListId = @I_PKId
        ORDER BY LXPickingList.PickingListName;
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.LXPickingList INNER JOIN
			--			dbo.WorkflowStep ON dbo.LXPickingList.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.LXPickingList.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.LXPickingList INNER JOIN
			--			  dbo.WorkflowStep ON dbo.LXPickingList.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.LXPickingList.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 

	SELECT a.LXPickingListId,MIN(CAST(b.IsOK AS int)) AS isok,MIN(b.QtyIssued) AS qtyissued
	INTO #tmpStatus
	 FROM dbo.LXPickingList a 
	INNER JOIN dbo.LXPickingListItem b ON b.LXPickingListId = a.LXPickingListId
	GROUP BY a.LXPickingListId

	UPDATE t SET t.qtyissued = 99
	FROM #tmpStatus t
	LEFT JOIN dbo.LXPickingListItem b ON b.LXPickingListId = t.LXPickingListId
	WHERE b.IsOK=0 AND b.QtyIssued =B.PickQty

	--SELECT * FROM #tmpStatus WHERE qtyissued=99

	--SELECT * FROM dbo.LXPickingList WHERE LXPickingListId='LXP1000004UJ'
			
			--向前台返回所有的数据时执行
    SELECT  LXPickingList.LXPickingListId, LXPickingList.PickingListName, LXPickingList.OANumber, PickingListType,
           -- StatusTable.BillStates AS PickingListtatus
			 CASE WHEN t.isok=0 AND T.qtyissued <> 0 THEN '51 SAP回传失败' 
			 WHEN t.isok=0 AND t.qtyissued=0 THEN '30 正在执行'
			 ELSE StatusTable.BillStates end AS PickingListtatus
			, Factory.FactoryName, Division.DivisionName,
            TD.DivisionName ToDivisionName, TV.VendorName, TW.WorkcenterName ToWarehouseName, LXPickingList.CreateDate
    FROM    LXPickingList
	LEFT JOIN #tmpStatus t ON t.LXPickingListId = LXPickingList.LXPickingListId
    LEFT JOIN Factory ON Factory.FactoryId = LXPickingList.FactoryId
    LEFT JOIN Division ON Division.DivisionId = LXPickingList.DivisionId
    LEFT JOIN Division TD ON TD.DivisionId = LXPickingList.ToDivisionId
    LEFT JOIN Vendor TV ON TV.VendorId = LXPickingList.ToVendorId
    LEFT JOIN Workcenter TW ON TW.WorkcenterId = LXPickingList.ToWorkcenterId
    LEFT  JOIN (
                 SELECT BillStates AS BillStatesId,
                        BillStates.BillStates + ' ' + BillStates.BillStatesDescription AS BillStates
                 FROM   Bill
                 INNER JOIN BillStates ON Bill.BillId = BillStates.BillId
                 WHERE  Bill.BillName = 'LXPickingList'
               ) AS StatusTable ON LXPickingList.PickingListStatus = StatusTable.BillStatesId --WHERE LXPickingList.CreateDate > GETDATE() -15 --AND LXPickingList.PickingListStatus <> '50'
    ORDER BY CreateDate, LXPickingList.PickingListName;

    RETURN 0;
END;








