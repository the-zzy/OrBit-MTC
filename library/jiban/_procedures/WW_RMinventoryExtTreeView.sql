
-- =============================================
-- Author:		<yf1002>
-- Create date: <01  6 2020  5:31PM>
-- Description:	为WW_RMinventoryExt创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WW_RMinventoryExtTreeView]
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
	BEGIN

			SELECT     a.lotsn,a.VendorSn,c.prdname AS Productname,c.ProductDescription,b.lotsn AS '绑定批号'
			,b.lotqty AS '批次数量',b.ProductionDateCode AS 'D/C',b.ProductionLotNO AS '生产批次'--raoym 2023-09-21
			,a.CreateDate,k.UserName
			FROM        WW_RMinventoryExt a
			      left JOIN dbo.VendorDeliveryitemlot b ON b.lotsn = a.lotsn
				  INNER JOIN dbo.Product c WITH(NOLOCK) ON c.ProductId = b.ProductId
				  LEFT JOIN dbo.SysUser k ON k.UserId=a.CreateUserid
			where WW_RMinventoryExtId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.WW_RMinventoryExt INNER JOIN
			--			dbo.WorkflowStep ON dbo.WW_RMinventoryExt.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.WW_RMinventoryExt.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.WW_RMinventoryExt INNER JOIN
			--			  dbo.WorkflowStep ON dbo.WW_RMinventoryExt.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.WW_RMinventoryExt.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 

			DECLARE @tmpWW TABLE
			(
				WWID CHAR(12),
				VendorSn NVARCHAR(500),
				CreateDate DATETIME,
				CreateUserid CHAR(12)
			)

	


			
			--向前台返回所有的数据时执行
			sELECT     a.lotsn,l.VendorName,a.VendorSn,c.prdname AS Productname,c.ProductDescription
			,b.lotqty AS '批次数量',b.ProductionDateCode AS 'D/C',b.ProductionLotNO AS '生产批次' ----raoym 2023-09-21
			,a.CreateDate,k.UserName
			FROM        WW_RMinventoryExt a
			      INNER JOIN dbo.WW_RMInventory b ON b.WWId = a.WWID
				  LEFT JOIN vendor l ON l.VendorId = b.VendorId
				  INNER JOIN dbo.Product c WITH(NOLOCK) ON c.ProductId = b.ProductId
				   LEFT JOIN dbo.SysUser k ON k.UserId=a.CreateUserid
				  WHERE a.CreateDate >= GETDATE() - 1000

			return 0
END
