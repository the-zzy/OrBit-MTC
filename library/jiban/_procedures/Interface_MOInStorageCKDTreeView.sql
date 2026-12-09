
-- =============================================
-- Author:		<phoenix>
-- Create date: <03  6 2017  9:49PM>
-- Description:	为Interface_MOInStorage创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Interface_MOInStorageCKDTreeView]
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

	
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.Interface_MOInStorage INNER JOIN
			--			dbo.WorkflowStep ON dbo.Interface_MOInStorage.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.Interface_MOInStorage.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.Interface_MOInStorage INNER JOIN
			--			  dbo.WorkflowStep ON dbo.Interface_MOInStorage.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.Interface_MOInStorage.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT
			 a.Interface_MOInStorageId 
			 ,a.MOName
			  ,a.InStorageQty
			  ,iif(a.ExecStatus='1','成功','失败') as '执行状态'
			  ,a.MBLNR
			  ,a.Msg
			  ,c.PersonName AS 入库人员
			  ,convert(nvarchar,a.ModifyDate,120) as ModifyDate
			  ,convert(nvarchar,a.CreateDate,120) as CreateDate
			  ,'工单' as '单据'  ,InStorageQty AS checkqty
		  FROM [dbo].[Interface_MOInStorage] a
		      LEFT JOIN dbo.KDShipPalletScan b ON(a.PredictInStorageId = b.KDShipPalletScanId)
			  LEFT JOIN dbo.PersonInfo c ON(c.PersonNumber = b.UserID)
		   where a.PredictInStorageId=@I_ParentPKId
		  union all
		  --产线还机
		  select BorrowBillSubmitID as Interface_MOInStorageId,
		  '' MOName,
		  BorrowBillQty as InStorageQty,
		  case IsSap when '1' then '成功' else '失败' end as '执行状态',
		  TransNumber as MBLNR,
		  SapMesg as Msg,
		 BorrowOperator AS 入库人员,
		    convert(nvarchar,CreateDate,120) as ModifyDate
			,convert(nvarchar,CreateDate,120) as CreateDate
			 ,'借机单' as '单据',BorrowBillQty AS checkqty
		   from BorrowBillSubmit where PredictInStorageId=@I_ParentPKId and BorrowType=1
	
			return 0
END

--select top 10 * from predictinstorage

--SELECT *  FROM  dbo.Interface_MOInStorage WHERE MOName = '001010233717'

--SELECT * FROM dbo.PredictInStorage WHERE PredictInStorageId = 'PTIS00000MJ5'

--SELECT * FROM dbo.PersonInfo WHERE PersonNumber = '2007828'

