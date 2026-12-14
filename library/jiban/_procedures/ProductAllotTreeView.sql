
-- =============================================
-- Author:		<neil>
-- Create date: <04  5 2012  1:57PM>
-- Description:	为ProductAllot创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
-- =============================================
-- Author:		<neil>
-- Create date: <04  5 2012  1:57PM>
-- Description:	为ProductAllot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductAllotTreeView]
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
		--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	DECLARE @AllotType NVARCHAR(30)=''
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	--IF @I_PlugInCommand ='ALODV'
	--   SET @AllotType = '超期调拨'



	if @I_PKId<>''
	begin
		SELECT
			PA.ProductAllotId ,
			PA.ProductAllotName ,
			b.BillStates + b.BillStatesDescription AS ProductAllotStatus ,
			PA.ProductAllotType As BillsType,
			Factory.FactoryName,
			Division.DivisionName,
			TD.DivisionName as ToDivisionName,
			TV.VendorName as ToVendorName,
			PA.ApproveUser,
			PA.ApproveDate,
			PA.CreateUser,
			PA.CreateDate,
			PA.ModifyUser,
			PA.ModifyData
		FROM ProductAllot PA(nolock)
		inner join Factory (nolock)on Factory.FactoryId = PA.FactoryId
		inner join Division (nolock)on Division.DivisionId = PA.DivisionId
		Left join Division TD (nolock)on TD.DivisionId=PA.ToDivisionid	
		left join Vendor TV(nolock) on PA.ToVendorId=TV.VendorId
		LEFT JOIN
		(SELECT
				BillStates.BillStates ,
				BillStates.BillStatesDescription
			FROM Bill(nolock)
			INNER JOIN BillStates(nolock) ON Bill.BillId = BillStates.BillId
			WHERE
				(Bill.BillName = 'ProductAllot')) AS b ON PA.ProductAllotStatus = b.BillStates
		left join
		(SELECT BillTYPE.BillTypeName , 
				  BillTYPE.BillTypeDescription			  
		   FROM   BillTYPE (nolock)
		   INNER JOIN Bill(nolock) ON BillTYPE.BillId = Bill.BillId
		   WHERE  Bill.BillName = 'ProductAllot') as T on PA.ProductAllotType = T.BillTypeName
			where 	PA.ProductAllotId=@I_PKId
			AND PA.IsCancel = 0


			return 0
	end

  IF @I_PlugInCommand ='ALODV'
  begin
	SELECT
		PA.ProductAllotId ,
		PA.ProductAllotName ,
		b.BillStates + b.BillStatesDescription AS ProductAllotStatus ,
		PA.ProductAllotType As BillsType,
		Factory.FactoryName,
		Division.DivisionName,
		TD.DivisionName as ToDivisionName,
		TV.VendorName as ToVendorName,
		PA.ApproveUser,
		PA.ApproveDate,
		PA.CreateUser,
		PA.CreateDate,
		PA.ModifyUser,
		PA.ModifyData
	FROM ProductAllot PA(nolock)
	inner join Factory (nolock)on Factory.FactoryId = PA.FactoryId
	left join Division (nolock)on Division.DivisionId = PA.DivisionId
	Left join Division TD (nolock)on TD.DivisionId=PA.ToDivisionid	
	left join Vendor TV(nolock) on PA.ToVendorId=TV.VendorId
	LEFT JOIN
	(SELECT
			BillStates.BillStates ,
			BillStates.BillStatesDescription
		FROM Bill(nolock)
		INNER JOIN BillStates(nolock) ON Bill.BillId = BillStates.BillId
		WHERE
			(Bill.BillName = 'ProductAllot')) AS b ON PA.ProductAllotStatus = b.BillStates
	left join
	(SELECT BillTYPE.BillTypeName , 
	          BillTYPE.BillTypeDescription			  
       FROM   BillTYPE (nolock)
	   INNER JOIN Bill (nolock) ON BillTYPE.BillId = Bill.BillId
       WHERE  Bill.BillName = 'ProductAllot') as T on PA.ProductAllotType = T.BillTypeName
		where 	PA.FactoryId= 'FAC10000000L'  ---@FactoryId
	--	and PA.DivisionId=@DivisionId
		AND ISNULL(PA.IsCancel,0) = 0 AND PA.ProductAllotType ='超期调拨'
		And PA.CreateDate > getdate() - 360
       Order By PA.ProductAllotStatus,PA.CreateDate DESC
	end
    ELSE
    BEGIN
      SELECT
		PA.ProductAllotId ,
		PA.ProductAllotName ,
		b.BillStates + b.BillStatesDescription AS ProductAllotStatus ,
		PA.ProductAllotType As BillsType,
		Factory.FactoryName,
		Division.DivisionName,
		TD.DivisionName as ToDivisionName,
		TV.VendorName as ToVendorName,
		PA.ApproveUser,
		PA.ApproveDate,
		PA.CreateUser,
		PA.CreateDate,
		PA.ModifyUser,
		PA.ModifyData
	FROM ProductAllot PA(nolock)
	inner join Factory (nolock)on Factory.FactoryId = PA.FactoryId
	inner join Division (nolock)on Division.DivisionId = PA.DivisionId
	Left join Division TD (nolock)on TD.DivisionId=PA.ToDivisionid	
	left join Vendor TV(nolock) on PA.ToVendorId=TV.VendorId
	LEFT JOIN
	(SELECT
			BillStates.BillStates ,
			BillStates.BillStatesDescription
		FROM Bill(nolock)
		INNER JOIN BillStates(nolock) ON Bill.BillId = BillStates.BillId
		WHERE
			(Bill.BillName = 'ProductAllot')) AS b ON PA.ProductAllotStatus = b.BillStates
	left join
	(SELECT BillTYPE.BillTypeName , 
	          BillTYPE.BillTypeDescription			  
       FROM   BillTYPE (nolock)
	   INNER JOIN Bill (nolock) ON BillTYPE.BillId = Bill.BillId
       WHERE  Bill.BillName = 'ProductAllot') as T on PA.ProductAllotType = T.BillTypeName
		where 	PA.DivisionId=@DivisionId
		AND PA.IsCancel = 0
		And PA.CreateDate > getdate() - 360
		AND EXISTS(
			SELECT 1
			FROM dbo.SysUser_Factory
			WHERE SysUser_Factory.FactoryId = PA.FactoryId
			AND SysUser_Factory.UserId = @I_OrBitUserId
		)
       Order By PA.ProductAllotStatus,PA.CreateDate DESC


    end
		
		return 0

END



