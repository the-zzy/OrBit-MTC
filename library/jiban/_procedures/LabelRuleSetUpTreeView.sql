
-- =============================================
-- Author:		<1002707>
-- Create date: <12 20 2021 10:01AM>
-- Description:	为LabelRuleSetUp创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelRuleSetUpTreeView]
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

	--declare @VendorId char(12)
	--SELECT @VendorId=VendorId FROM LabelType a LEFT JOIN LabelCheckRule b on b.LabelTypeId=a.LabelTypeId
	--		where LabelRuleSetUpId=@I_PKId 

    DECLARE @RuleTypeId CHAR(12) = '';
    DECLARE @RuleType8Id CHAR(12) = '';

    SELECT  @RuleType8Id = UserCodeId
    FROM    dbo.UserCode
    WHERE   UserCodeName = 'RuleType8说明';

    SELECT  @RuleTypeId = UserCodeId
    FROM    dbo.UserCode
    WHERE   UserCodeName = 'RuleType说明';

    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  a.LabelRuleSetUpId,--a.LabelCheckRuleId, a.LabelTypeId,  a.LabelAttributeTypeId,b.LabelTypeName, d.TypeCode,
                d.TypeNamen,
                REPLACE(REPLACE(REPLACE(REPLACE(d.ComposeContent, '1', '批次号'), '2', '周期'), '3', '料号'), '4', '数量') AS ComposeContent,
                e.UserCodeDescription AS 规则设置, c.Key1, c.Key2, f.UserCodeDescription AS 规则描述, a.ComposeContentSort
        FROM    LabelCheckRule AS a
        LEFT JOIN dbo.LabelType AS b ON b.LabelTypeId = a.LabelTypeId
        LEFT JOIN dbo.LabelRuleSetUp AS c ON c.LabelRuleSetUpId = a.LabelRuleSetUpId
        LEFT JOIN dbo.LabelAttributeType AS d ON d.LabelAttributeTypeId = a.LabelAttributeTypeId
        LEFT JOIN dbo.UserCode AS e ON e.ParentUserCodeId = @RuleTypeId AND c.RuleType = e.UserCodeName
        LEFT JOIN dbo.UserCode AS f ON f.ParentUserCodeId = @RuleType8Id AND c.RuleType8 = f.UserCodeName
        WHERE   a.LabelTypeId = @I_ParentPKId
        ORDER BY TypeNamen;
        RETURN 0;
    END;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  a.LabelRuleSetUpId,--a.LabelCheckRuleId, a.LabelTypeId,  a.LabelAttributeTypeId,b.LabelTypeName, d.TypeCode,
                b.VendorId, d.TypeNamen,
                REPLACE(REPLACE(REPLACE(REPLACE(d.ComposeContent, '1', '批次号'), '2', '周期'), '3', '料号'), '4', '数量') AS ComposeContent,
                e.UserCodeDescription AS 规则设置, c.Key1, c.Key2, f.UserCodeDescription AS 规则描述, a.ComposeContentSort
        FROM    LabelCheckRule AS a
        LEFT JOIN dbo.LabelType AS b ON b.LabelTypeId = a.LabelTypeId
        LEFT JOIN dbo.LabelRuleSetUp AS c ON c.LabelRuleSetUpId = a.LabelRuleSetUpId
        LEFT JOIN dbo.LabelAttributeType AS d ON d.LabelAttributeTypeId = a.LabelAttributeTypeId
        LEFT JOIN dbo.UserCode AS e ON e.ParentUserCodeId = @RuleTypeId AND c.RuleType = e.UserCodeName
        LEFT JOIN dbo.UserCode AS f ON f.ParentUserCodeId = @RuleType8Id AND c.RuleType8 = f.UserCodeName
        WHERE   c.LabelRuleSetUpId = @I_PKId
        ORDER BY TypeNamen;
        RETURN 0; 
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.LabelRuleSetUp INNER JOIN
			--			dbo.WorkflowStep ON dbo.LabelRuleSetUp.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.LabelRuleSetUp.WorkflowStepId =@I_Parameter 
			--	return 0
			--end

			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.LabelRuleSetUp INNER JOIN
			--			  dbo.WorkflowStep ON dbo.LabelRuleSetUp.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.LabelRuleSetUp.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
    SELECT  a.LabelRuleSetUpId,--a.LabelCheckRuleId, a.LabelTypeId,  a.LabelAttributeTypeId,b.LabelTypeName, d.TypeCode,
            d.TypeNamen, d.ComposeContent AS ComposeContent3,
            REPLACE(REPLACE(REPLACE(REPLACE(d.ComposeContent, '1', '批次号'), '2', '周期'), '3', '料号'), '4', '数量') AS ComposeContent,
            e.UserCodeDescription AS 规则设置, c.Key1, c.Key2, f.UserCodeDescription AS 规则描述, a.ComposeContentSort
    FROM    LabelCheckRule AS a
    LEFT JOIN dbo.LabelType AS b ON b.LabelTypeId = a.LabelTypeId
    LEFT JOIN dbo.LabelRuleSetUp AS c ON c.LabelRuleSetUpId = a.LabelRuleSetUpId
    LEFT JOIN dbo.LabelAttributeType AS d ON d.LabelAttributeTypeId = a.LabelAttributeTypeId
    LEFT JOIN dbo.UserCode AS e ON e.ParentUserCodeId = @RuleTypeId AND c.RuleType = e.UserCodeName
    LEFT JOIN dbo.UserCode AS f ON f.ParentUserCodeId = @RuleType8Id AND c.RuleType8 = f.UserCodeName
    WHERE   a.LabelTypeId = @I_ParentPKId
    ORDER BY TypeNamen;
END;





