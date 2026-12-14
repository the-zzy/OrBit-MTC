
-- =============================================
-- Author:		<phoenix>
-- Create date: <03  6 2017  9:49PM>
-- Description:	为Interface_MOInStorage创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Interface_MOInStorageTreeView]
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

			--向前台返回所有的数据时执行
			SELECT
			 a.Interface_MOInStorageId 
			 ,a.MOName,a.LGORT,k.prdname AS Productname,
			  a.InStorageQty,d.MOQtyRequired - ISNULL(d.MOQtyDone,0) AS '未完数量'
			  
			  ,iif(a.ExecStatus='1','成功',IIF(a.ExecStatus='5','待提交',IIF(a.execstatus='0','已提交','失败'))) as '执行状态'
			  ,a.MBLNR
			  ,a.Msg
			  ,c.PersonName AS 入库人员
			  ,convert(nvarchar,a.ModifyDate,120) as ModifyDate
			  ,convert(nvarchar,a.CreateDate,120) as CreateDate
			  ,'工单' as '单据'  ,InStorageQty AS checkqty,
			  k.ProductDescription
		  FROM [dbo].[Interface_MOInStorage] a
		      LEFT JOIN dbo.PredictInStorage b ON(a.PredictInStorageId = b.PredictInStorageId)
			  LEFT JOIN dbo.PersonInfo c ON(c.PersonNumber = b.PredictInStorageOperator)
			  LEFT JOIN mo d WITH(NOLOCK) ON d.MOName = a.MOName
			  LEFT JOIN product k ON k.ProductId = d.ProductId
		   where a.PredictInStorageId=@I_ParentPKId
		  union all
		  --产线还机
		  select BorrowBillSubmitID as Interface_MOInStorageId,
		  '' MOName,'' lgort,Productname,
		  BorrowBillQty as InStorageQty,0 AS '未完数量',
		  case IsSap when '1' then '成功' when '0' then '已提交' when '5' then '待提交' else '失败' end as '执行状态',
		  TransNumber as MBLNR,
		  SapMesg as Msg,
		 BorrowOperator AS 入库人员,
		    convert(nvarchar,CreateDate,120) as ModifyDate
			,convert(nvarchar,CreateDate,120) as CreateDate
			 ,'借机单' as '单据',BorrowBillQty AS checkqty,'' AS ProductDescription
		   from BorrowBillSubmit where PredictInStorageId=@I_ParentPKId and BorrowType=1
	
			return 0
END

--select top 10 * from predictinstorage

--SELECT *  FROM  dbo.Interface_MOInStorage WHERE MOName = '001010233717'

--SELECT * FROM dbo.PredictInStorage WHERE PredictInStorageId = 'PTIS00000MJ5'

--SELECT * FROM dbo.PersonInfo WHERE PersonNumber = '2007828'
