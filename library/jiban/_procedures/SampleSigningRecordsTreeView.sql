
-- =============================================
-- Author:		<2061399>
-- Create date: <05  7 2025 11:54AM>
-- Description:	为SampleSigningRecords创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SampleSigningRecordsTreeView]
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
			SELECT     *
			FROM        SampleSigningRecords
			where SampleSigningRecordsId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.SampleSigningRecords INNER JOIN
			--			dbo.WorkflowStep ON dbo.SampleSigningRecords.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.SampleSigningRecords.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.SampleSigningRecords INNER JOIN
			--			  dbo.WorkflowStep ON dbo.SampleSigningRecords.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.SampleSigningRecords.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 

			----处理重复性数据 。。
			--SELECT  Location,MAX(SampleSigningRecordsId) maxid 
			--INTO #tmpRecords FROM dbo.SampleSigningRecords GROUP BY Location HAVING COUNT(1)> 1

			----删掉同一位置不同ID的数据
			--DELETE b FROM #tmpRecords a
			--INNER JOIN dbo.SampleSigningRecords b ON b.Location=a.Location AND b.SampleSigningRecordsId <> a.maxid


			DECLARE @rowCount INT ;

			IF @I_OrBitUserName IN('2061399','2052731')
			BEGIN

			   SELECT @rowCount = COUNT(*) FROM dbo.TempSampleSigningRecords 
				
				SELECT '' AS SampleSigningRecordsId,'待上传数据'+CONVERT(VARCHAR(20),@rowCount)+'条' AS '承认书位置','' AS prdname,'' as '物料大类','' AS VendorAbbr,
			'' AS 	 FirstSampleDate,
					'' AS 		 SecondSampleDate,
					'' AS 		 ThirdSampleDate,
					'' AS 		 SpecificationReceiptDate,
					'' AS 		 PrintingNumber,
						'' AS 	 ImageLink,
						'' AS 	 SamplingEngineer,'' AS IQC, '' AS FirstDeliveryDate,
						'' AS 	 remark,
						'' AS 	 createdate,
						'' AS 	 createuser
				UNION all
				SELECT   
				     SampleSigningRecordsId,
					 Location AS '承认书位置',
					 p.prdname,
					 d.MATERIAL_CATEGORY as '物料大类',
					 v.VendorAbbr,
					 FirstSampleDate,
					 SecondSampleDate,
					 ThirdSampleDate,
					 SpecificationReceiptDate,
					 PrintingNumber,
					 ImageLink,
					 SamplingEngineer,
					 IQC,
					 FirstDeliveryDate,
					 a.remark,
					 a.createdate,
					 createuser

				 -- A.SampleSigningRecordsId,A.Location,p.prdname,d.MATERIAL_CATEGORY as '物料大类',v.VendorAbbr,A.IQC

				FROM        SampleSigningRecords A 
				LEFT JOIN product p ON p.ProductId = A.productid
				LEFT JOIN dbo.Vendor v ON v.VendorId = A.vendorid

				 INNER JOIN dbo.ProductRoot b ON b.DefaultProductId=a.productid
				 LEFT JOIN dbo.ProductFamily c ON c.ProductFamilyId = b.ProductFamilyId
				 LEFT JOIN (SELECT b.MATERIAL_CODE,a.MATERIAL_CATEGORY
				 FROM iqc_material_classify a INNER JOIN IQC_MATERIAL_CLASSIFY_SUB_FORM b ON b.FK_MATERIAL_ID=a.ID
				 WHERE a.FACTORY='基板') d ON d.MATERIAL_CODE=c.ProductFamilyShortName

				RETURN 0
			END
            

			
			--向前台返回所有的数据时执行
			SELECT     A.SampleSigningRecordsId,A.Location,b.prdname,c.VendorAbbr,A.IQC
			FROM        SampleSigningRecords A 
			LEFT JOIN product b ON b.ProductId = A.productid
			LEFT JOIN dbo.Vendor c ON c.VendorId = A.vendorid
			INNER JOIN dbo.SysUser s ON s.UserId = A.createuser
			WHERE s.UserId = @I_OrBitUserId

			return 0
END
