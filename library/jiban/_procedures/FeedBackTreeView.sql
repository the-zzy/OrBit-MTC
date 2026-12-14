
-- =============================================
-- Author:		<1001714>
-- Create date: <06 22 2021 10:33AM>
-- Description:	为FeedBack创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FeedBackTreeView]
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



    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  FeedBackId, FeedBackBatch, ProductName, MOQtyRequired, IsFeedBack, MOList, FeedBackDate, CustomerAbbr
        FROM    FeedBack(NOLOCK)
        WHERE   FeedBackId = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.FeedBack INNER JOIN
			--			dbo.WorkflowStep ON dbo.FeedBack.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.FeedBack.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.FeedBack INNER JOIN
			--			  dbo.WorkflowStep ON dbo.FeedBack.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.FeedBack.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行

    SELECT  FeedBackId, FeedBackBatch AS '订单批次', b.batch_id AS '小米批次号' ,c.UserCodeDescription AS '报工类型', ProductName, MOQtyRequired,
            IsFeedBack '是否审核', MOList, a.CreateDate, CustomerAbbr, CASE WHEN b.IsUpload = '0' THEN '未上传'
                                                                        WHEN b.IsUpload = '1' THEN '上传中'
                                                                        WHEN b.IsUpload = '3' THEN '已上传'
                                                                        WHEN b.IsUpload = '4' THEN '传失败'
                                                                        WHEN b.IsUpload = '5' THEN '重复传'
																		WHEN b.IsUpload = '9' THEN '已取消'
																		ELSE '未审核'
                                                                   END AS '状态', b.UpLoadDesc, a.FeedBackDate AS '报工日期',
            CASE WHEN b.IsUpload = '0' THEN '[RowColor:Y0Z]'
                 WHEN b.IsUpload = '1' THEN '[RowColor:Y2Z]'
                 WHEN b.IsUpload = '3' THEN '[RowColor:YDZ]'
                 WHEN b.IsUpload = '4' THEN '[RowColor:Y4Z]'
                 WHEN b.IsUpload = '5' THEN '[RowColor:Y9Z]'
				 WHEN b.IsUpload = '9' THEN '[RowColor:Y2Z]'
            END AS ColorControlId
    FROM    FeedBack a ( NOLOCK )
    LEFT JOIN dbo.XMStockMoveMaster b ON b.FromTableId = a.FeedBackId
    LEFT JOIN dbo.UserCode c ON c.UserCodeName = a.busi_type AND c.ParentUserCodeId = 'URC1000002G9'
    ORDER BY a.CreateDate; 
    RETURN 0;
END;










