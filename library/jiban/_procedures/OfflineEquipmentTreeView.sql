
-- =============================================
-- Author:		<1003076>
-- Create date: <07 23 2025 10:43AM>
-- Description:	为OfflineEquipment创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OfflineEquipmentTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT, --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1',                --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '',           --插件命令
    @I_FiltCondition NVARCHAR(MAX) = '',        --过滤条件表达式
    @I_OrBitUserId CHAR(12) = '',               --用户ID
    @I_OrBitUserName NVARCHAR(100) = '',        --用户名
    @I_ResourceId CHAR(12) = '',                --资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '',         --资源名
    @I_PKId CHAR(12) = '',                      --主键
    @I_ParentPKId CHAR(12) = '',                --父级主键
    @I_Parameter NVARCHAR(100) = ''             --插件参数
                                                --以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
    -- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    --执行TreeView,注意：以下过程必须根据业务的需求进行调整
    --如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF OBJECT_ID('tempdb..#TempCheckResults') IS NOT NULL
        DROP TABLE #TempCheckResults;

    SELECT a.EquipmentAssetBarcode,a.AssetDescription,
           CASE
               WHEN b.CheckItemResult = '√' THEN
                   '√'
               ELSE
                   '×'
           END AS CheckResult,
           b.CreateDate
    INTO #TempCheckResults
    FROM dbo.OfflineEquipment a
        LEFT JOIN dbo.EquipmentUpkeep b
            ON a.EquipmentAssetBarcode = b.EquipmentNum
    WHERE CONVERT(DATE, b.CreateDate) = CONVERT(DATE, GETDATE())
          AND b.DealType = '日点检'; -- 确保只查询日点检的数据


    IF @I_PKId <> '' --当SaveData执行完成后刷新单行时执行
    BEGIN

       SELECT DISTINCT
           a.OfflineEquipmentID,a.AssetDescription,
           a.EquipmentAssetBarcode,
           COALESCE(t.CheckResult, '×') AS CheckResult,
           COALESCE(t.CreateDate, NULL) AS CreateDate
    FROM dbo.OfflineEquipment a
        LEFT JOIN #TempCheckResults t
            ON a.EquipmentAssetBarcode = t.EquipmentAssetBarcode
        WHERE OfflineEquipmentID = @I_PKId
        ORDER BY a.EquipmentAssetBarcode;

        RETURN 0;
    END;
    ----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
    --if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
    --begin
    --	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
    --	SELECT   COUNT(*) AS CountId
    --			FROM      dbo.OfflineEquipment INNER JOIN
    --			dbo.WorkflowStep ON dbo.OfflineEquipment.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
    --			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
    --			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.OfflineEquipment.WorkflowStepId =@I_Parameter 
    --	return 0
    --end

    --if ltrim(@I_Parameter)<>''
    --begin
    --	SELECT  * 
    --			FROM         dbo.OfflineEquipment INNER JOIN
    --			  dbo.WorkflowStep ON dbo.OfflineEquipment.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
    --			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
    --			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.OfflineEquipment.WorkflowStepId =@I_Parameter			
    --	return 0
    --end 

    --向前台返回所有的数据时执行



    SELECT DISTINCT
           a.OfflineEquipmentID,
           a.EquipmentAssetBarcode,a.AssetDescription,
           COALESCE(t.CheckResult, '×') AS CheckResult,
           COALESCE(t.CreateDate, NULL) AS CreateDate
    FROM dbo.OfflineEquipment a
        LEFT JOIN #TempCheckResults t
            ON a.EquipmentAssetBarcode = t.EquipmentAssetBarcode
    ORDER BY a.EquipmentAssetBarcode;


    RETURN 0;
END;
