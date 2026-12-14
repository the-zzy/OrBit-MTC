


-- =============================================
-- Author:		<MTC m.h.y>
-- Create date: <2008.8.8>
-- Description:	<获取ProductRoot导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[Product_OverDueTreeView] 
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	UPDATE a SET a.productfamilyid = b.ProductFamilyId       FROM dbo.IQCReportSetup a
	   INNER JOIN dbo.ProductFamily b ON(b.ProductFamilyName = a.Value)
	   WHERE a.type1 = 'Z01' AND ISNULL(A.productfamilyid,'') =''

	if @I_ParentPKId<>''
	begin
		SELECT c.DefaultProductId,c.ProductName,a.alarmweek AS 类别警告周期,a.overdue 类别周期,f.usercodedescription as 烘烤时间,
		       d.overdue AS 料号超期周期,d.overdate AS 超期日期, q.aqlmaj AS MAJ标准,Q.AQLMIN AS MIN标准,d.SafeMaterial,
			   d.QualityStandard AS MIN加严标准,d.ProductDescription,b.ProductFamilyShortName FROM dbo.IQCReportSetup a
		     INNER JOIN dbo.ProductFamily b ON(b.ProductFamilyId = a.productfamilyid)
			 INNER JOIN dbo.ProductRoot c ON(b.ProductFamilyId = c.ProductFamilyId)
			 INNER JOIN product d ON d.ProductId = c.DefaultProductId
			 INNER JOIN dbo.IQCReport q ON q.IQCReportid = a.IQCReportID
			 LEFT JOIN usercode f ON f.UserCodeId = d.bomid
			 WHERE a.IQCReportID = @I_ParentPKId
		return 0
	end
    
	if @I_PKId<>''
	begin
		SELECT c.DefaultProductId,c.ProductName,a.alarmweek AS 类别警告周期,a.overdue 类别周期,f.usercodedescription as 烘烤时间,
		       d.overdue AS 料号超期周期,d.overdate AS 超期日期, q.aqlmaj AS MAJ标准,Q.AQLMIN AS MIN标准,d.SafeMaterial,
			   d.QualityStandard AS MIN加严标准,d.ProductDescription,b.ProductFamilyShortName FROM dbo.IQCReportSetup a
		     INNER JOIN dbo.ProductFamily b ON(b.ProductFamilyId = a.productfamilyid)
			 INNER JOIN dbo.ProductRoot c ON(b.ProductFamilyId = c.ProductFamilyId)
			 INNER JOIN product d ON d.ProductId = c.DefaultProductId
			 INNER JOIN dbo.IQCReport q ON q.IQCReportid = a.IQCReportID
			 LEFT JOIN usercode f ON f.UserCodeId = d.bomid
			 WHERE c.DefaultProductId = @I_PKId
		return 0
	end

	--开始处理分页模式,所有的分页实现必须基于PKID
	--@I_FiltCondition传回的分页数据格式为 @PageMode + @TopId +@EndId

			SELECT c.DefaultProductId,c.ProductName,a.alarmweek AS 类别警告周期,a.overdue 类别周期,f.usercodedescription as 烘烤时间,
		       d.overdue AS 料号超期周期,d.overdate AS 超期日期,q.aqlmaj AS MAJ标准,Q.AQLMIN AS Min标准,d.SafeMaterial ,
			   d.QualityStandard AS MIN加严标准,d.ProductDescription,b.ProductFamilyShortName FROM dbo.IQCReportSetup a
		     INNER JOIN dbo.ProductFamily b ON(b.ProductFamilyId = a.productfamilyid)
			 INNER JOIN dbo.ProductRoot c ON(b.ProductFamilyId = c.ProductFamilyId)
			 INNER JOIN dbo.IQCReport q ON q.IQCReportid = a.IQCReportID
			 INNER JOIN product d ON d.ProductId = c.DefaultProductId
			 LEFT JOIN usercode f  ON f.UserCodeId = d.bomid
	 
	return 0

END



