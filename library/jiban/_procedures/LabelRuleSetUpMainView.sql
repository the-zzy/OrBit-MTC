
-- =============================================
-- Author:		<1002707>
-- Create date: <12 20 2021 10:01AM>
-- Description:	为LabelRuleSetUp创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelRuleSetUpMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	DECLARE @RuleTypeId CHAR(12) = ''
	DECLARE @RuleType8Id CHAR(12) = ''

	SELECT @RuleType8Id = UserCodeId
	FROM dbo.UserCode
	WHERE UserCodeName = 'RuleType8说明'

	SELECT @RuleTypeId = UserCodeId
	FROM dbo.UserCode
	WHERE UserCodeName = 'RuleType说明'

    SELECT  c.LabelRuleSetUpId,b.VendorId, b.LabelTypeName, d.TypeCode, d.TypeNamen, d.ComposeContent,a.LabelCheckRuleId,
            g.UserCodeDescription AS RuleTypeDescription, f.UserCodeDescription AS RuleType8Description, c.Key1, c.Key2,a.ComposeContentSort
    FROM    LabelCheckRule AS a
    LEFT JOIN dbo.LabelType AS b ON b.LabelTypeId = a.LabelTypeId
    LEFT JOIN dbo.LabelRuleSetUp AS c ON c.LabelRuleSetUpId = a.LabelRuleSetUpId
    LEFT JOIN dbo.LabelAttributeType AS d ON d.LabelAttributeTypeId = a.LabelAttributeTypeId
    LEFT JOIN dbo.UserCode AS f ON f.ParentUserCodeId = @RuleType8Id AND c.RuleType8 = f.UserCodeName
    LEFT JOIN dbo.UserCode g ON g.UserCodeName = c.RuleType AND g.ParentUserCodeId = @RuleTypeId
    WHERE   c.LabelRuleSetUpId = @I_PKId;  
 
    RETURN 0;

END;




