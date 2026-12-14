
-- =============================================
-- Author:		<1001942>
-- Create date: <07  6 2020  3:06PM>
-- Description:	为LineMatReturnStock创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineMatReturnStockTreeView]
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

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT  CONVERT(VARCHAR(10), a.CreateDate, 120) AS CreateDate,
                      CASE WHEN c.BoxType = 'LLBL' OR c.BoxType = 'LL' THEN '来料不良'
                 WHEN c.BoxType = 'LLPP' THEN '来料破屏'
                 WHEN c.BoxType = 'ZCBL' OR c.BoxType = 'ZZ' THEN '制程不良'
                 WHEN c.BoxType = 'ZCPP' THEN '制程破屏'
                      END AS '不良类别',a.BoxSN, b.prdname, SUM(a.BoxQty) AS SumBoxQty, a.Operator,d.PersonName
               FROM    dbo.LineMatReturnStock a
                 inner JOIN dbo.Product b ON b.ProductId = a.ProductId
                 inner JOIN dbo.LineMatReturn c ON a.BoxSN = c.BoxSN AND c.LineMatReturnId = @I_PKId
	             LEFT JOIN dbo.PersonInfo d ON a.Operator = d.PersonNumber
                 WHERE   CASE WHEN c.BoxType = 'LLBL' OR c.BoxType = 'LL' THEN '来料不良'
                     WHEN c.BoxType = 'LLPP' THEN '来料破屏'
                     WHEN c.BoxType = 'ZCBL' OR c.BoxType = 'ZZ' THEN '制程不良'
                     WHEN c.BoxType = 'ZCPP' THEN '制程破屏'
                END IS NOT NULL
                 GROUP BY CONVERT(VARCHAR(10), a.CreateDate, 120), a.BoxSN, BoxType, b.prdname, a.Operator,d.PersonName
               ORDER BY CreateDate DESC;
			return 0
	end
			--以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.LineMatReturnStock INNER JOIN
			--			dbo.WorkflowStep ON dbo.LineMatReturnStock.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.LineMatReturnStock.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			if @I_ParentPKId<>''
			begin
				SELECT  CONVERT(VARCHAR(10), a.CreateDate, 120) AS CreateDate,
                      CASE WHEN c.BoxType = 'LLBL' OR c.BoxType = 'LL' THEN '来料不良'
                 WHEN c.BoxType = 'LLPP' THEN '来料破屏'
                 WHEN c.BoxType = 'ZCBL' OR c.BoxType = 'ZZ' THEN '制程不良'
                 WHEN c.BoxType = 'ZCPP' THEN '制程破屏'
                      END AS '不良类别',a.BoxSN, b.prdname, SUM(a.BoxQty) AS SumBoxQty, a.Operator,d.PersonName
               FROM    dbo.LineMatReturnStock a
                 inner JOIN dbo.Product b ON b.ProductId = a.ProductId
                 inner JOIN dbo.LineMatReturn c ON a.BoxSN = c.BoxSN AND c.LineMatReturnId = @I_ParentPKId
	             LEFT JOIN dbo.PersonInfo d ON a.Operator = d.PersonNumber
                 WHERE   CASE WHEN c.BoxType = 'LLBL' OR c.BoxType = 'LL' THEN '来料不良'
                         WHEN c.BoxType = 'LLPP' THEN '来料破屏'
                         WHEN c.BoxType = 'ZCBL' OR c.BoxType = 'ZZ' THEN '制程不良'
                           WHEN c.BoxType = 'ZCPP' THEN '制程破屏' 
                      END IS NOT NULL
                 GROUP BY CONVERT(VARCHAR(10), a.CreateDate, 120), a.BoxSN, BoxType, b.prdname, a.Operator,d.PersonName
               ORDER BY CreateDate DESC;
	
				return 0
			end 
			
	--向前台返回所有的数据时执行
    SELECT  CONVERT(VARCHAR(10), a.CreateDate, 120) AS CreateDate,
            CASE WHEN c.BoxType = 'LLBL' OR c.BoxType = 'LL' THEN '来料不良'
                 WHEN c.BoxType = 'LLPP' THEN '来料破屏'
                 WHEN c.BoxType = 'ZCBL' OR c.BoxType = 'ZZ' THEN '制程不良'
                 WHEN c.BoxType = 'ZCPP' THEN '制程破屏'
            END AS '不良类别',a.BoxSN, b.prdname, SUM(a.BoxQty) AS SumBoxQty, a.Operator,d.PersonName
    FROM    dbo.LineMatReturnStock a
    LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
    LEFT JOIN dbo.LineMatReturn c ON a.BoxSN = c.BoxSN
	LEFT JOIN dbo.PersonInfo d ON a.Operator = d.PersonNumber
    WHERE   CASE WHEN c.BoxType = 'LLBL' OR c.BoxType = 'LL' THEN '来料不良'
                 WHEN c.BoxType = 'LLPP' THEN '来料破屏'
                 WHEN c.BoxType = 'ZCBL' OR c.BoxType = 'ZZ' THEN '制程不良'
                 WHEN c.BoxType = 'ZCPP' THEN '制程破屏'
            END IS NOT NULL
    GROUP BY CONVERT(VARCHAR(10), a.CreateDate, 120), a.BoxSN, BoxType, b.prdname, a.Operator,d.PersonName
    ORDER BY CreateDate DESC;

    RETURN 0;
END;



