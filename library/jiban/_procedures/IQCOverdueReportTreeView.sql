
-- =============================================
-- Author:		<2061399>
-- Create date: <06 19 2025  3:16PM>
-- Description:	为IQCOverdueReport创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCOverdueReportTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
					SELECT     IQCOverdueReportId,FORMAT(CreateTime,'yyyy-MM') AS '日期', 
			CASE WHEN a.OverdueType='warning' THEN '预警' ELSE '超期' END AS '类型',
			a.ProductName,d.MATERIAL_CATEGORY AS '物料大类',
	       CASE WHEN a.ProdescAbbr <> '' THEN a.ProdescAbbr
		   WHEN CHARINDEX('/',b.ProductDescription) > 0 THEN SUBSTRING(b.ProductDescription,1,CHARINDEX('/',b.ProductDescription)-1)
		   ELSE '' END AS '品名'
			,b.ProductDescription,
			a.OverDueDate,'' AS 呆滞月份,a.VendorAbbr,a.Quantity,a.InspectionQty,AQL,ACC,REJ,a.DefectiveCount,
			
			CONVERT(VARCHAR(20), a.DefectiveRate*100) + '%' AS '不良率(%)',
			a.PmcFeedback,A.pmcConfirmResult AS 'pmc确认结果' ,a.IqcResult,A.apperance AS '外观',A.upxi AS '上锡',A.tryplug AS '试装',a.Remark
			FROM        IQCOverdueReport a 
			INNER JOIN product b ON b.ProductId = a.ProductId

				 INNER JOIN dbo.ProductRoot bi ON bi.DefaultProductId=a.productid
				 LEFT JOIN dbo.ProductFamily c ON c.ProductFamilyId = bi.ProductFamilyId
				 LEFT JOIN (SELECT b.MATERIAL_CODE,a.MATERIAL_CATEGORY
				 FROM iqc_material_classify a INNER JOIN IQC_MATERIAL_CLASSIFY_SUB_FORM b ON b.FK_MATERIAL_ID=a.ID


				 WHERE a.FACTORY='基板') d ON d.MATERIAL_CODE=c.ProductFamilyShortName
			where IQCOverdueReportId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.IQCOverdueReport INNER JOIN
			--			dbo.WorkflowStep ON dbo.IQCOverdueReport.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.IQCOverdueReport.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.IQCOverdueReport INNER JOIN
			--			  dbo.WorkflowStep ON dbo.IQCOverdueReport.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.IQCOverdueReport.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT     IQCOverdueReportId,FORMAT(CreateTime,'yyyy-MM') AS '日期', 
			CASE WHEN a.OverdueType='warning' THEN '预警' ELSE '超期' END AS '类型',
			a.ProductName,d.MATERIAL_CATEGORY AS '物料大类',
	       CASE WHEN a.ProdescAbbr <> '' THEN a.ProdescAbbr
		   WHEN CHARINDEX('/',b.ProductDescription) > 0 THEN SUBSTRING(b.ProductDescription,1,CHARINDEX('/',b.ProductDescription)-1)
		   ELSE '' END AS '品名'
			,b.ProductDescription,
			a.OverDueDate,'' AS 呆滞月份,a.VendorAbbr,a.Quantity,a.InspectionQty,AQL,ACC,REJ,a.DefectiveCount,
			
			CONVERT(VARCHAR(20), a.DefectiveRate*100) + '%' AS '不良率(%)',
			a.PmcFeedback,A.pmcConfirmResult AS 'pmc确认结果' ,a.IqcResult,A.apperance AS '外观',A.upxi AS '上锡',A.tryplug AS '试装',a.Remark
			FROM        IQCOverdueReport a 
			INNER JOIN product b ON b.ProductId = a.ProductId

				 INNER JOIN dbo.ProductRoot bi ON bi.DefaultProductId=a.productid
				 LEFT JOIN dbo.ProductFamily c ON c.ProductFamilyId = bi.ProductFamilyId
				 LEFT JOIN (SELECT b.MATERIAL_CODE,a.MATERIAL_CATEGORY
				 FROM iqc_material_classify a INNER JOIN IQC_MATERIAL_CLASSIFY_SUB_FORM b ON b.FK_MATERIAL_ID=a.ID


				 WHERE a.FACTORY='基板') d ON d.MATERIAL_CODE=c.ProductFamilyShortName
			WHERE LEFT(b.prdname,3) IN (
			'324','317','310','301','317','303','314','312','313','306',
			'203','215','214','205','305','320','302',
			'310','308','334','304','308','209','318','540','321','208','209','212'
			
			)

			return 0
END
