
-- =============================================
-- Author:		<Wang RT>
-- Create date: <2020.7.30>
-- Description:	查询超过30分钟未核对的站位
-- =============================================
CREATE PROCEDURE  [dbo].[PDA_MaterialCheckTimeoutDoMethod]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@MachineNumber VARCHAR(10) = '',
@WorkcenterName NVARCHAR(10) = ''

AS
BEGIN

	--RETURN 0 
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	DECLARE @MOId CHAR(12) = '';
	DECLARE @WorkcenterId CHAR(12) = ''

	SELECT @WorkcenterId = WorkcenterId  FROM dbo.Workcenter WHERE WorkcenterName = @WorkcenterName

	SELECT TOP 1 @MOId = MOId
	FROM dbo.MOLotOnRecord (NOLOCK)
	WHERE CreateDate > CONVERT(VARCHAR(10),GETDATE()-1,120)
	AND WorkcenterId = @WorkcenterId 
	ORDER BY CreateDate DESC

	SELECT a.MachineNumber, a.SLotNO, a.Side, DATEDIFF(MINUTE,a.CreateDate,GETDATE()) AS '已上料时间(分钟)',RIGHT(c.MOName,10) AS MOName
	FROM MOLotOnRecord a (NOLOCK)
	LEFT JOIN SMTOnLineVerify b (NOLOCK) ON a.LotSN = b.LotSN AND b.CreateDate  > a.CreateDate
	LEFT JOIN dbo.MO c (NOLOCK) ON a.MOId = c.MOId
	WHERE   a.CreateDate > CONVERT(VARCHAR(10),GETDATE()-1,120)
	AND a.MOId = @MOId 
	AND a.WorkcenterId = @WorkcenterId
	AND	ISNULL(QCCheckFlag, 0) = 0 
	AND DATEDIFF(MINUTE,a.CreateDate,GETDATE()) < 120
	AND b.SMTOnLineVerifyId IS NULL
	AND a.MachineNumber IS NOT NULL

	RETURN 0;

END




































