
-- =============================================
-- Author:		<Alick>
-- Create date: <03 31 2012 11:38AM>
-- Description:	为ProductBack创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductBackTreeView]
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
	declare
		@UFactoryId char(12) ,
		@UDivisionId char(12) ,
		@IsVendorUser bit,
		@VendorId char(12)
	Select
		@UFactoryId = SysUser.FactoryId ,
		@UDivisionId = SysUser.DivisionId ,
		@IsVendorUser=SysUser.IsVendorUser,
		@VendorId=Vendor.VendorId
	from SysUser
	left Join Vendor on SysUser.UserName=Vendor.VendorName
	where
		UserId = @I_OrBitUserId

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	declare @FDivisionId char(12)
	declare @TDivisionId char(12)

	if @I_PKId<>''
	begin
		SELECT
			PB.ProductBackId ,
			PB.ProductBackName ,
			ProductBackType ,
			ProductAllot.ProductAllotName,
			MI.MaterialIssuanceNO,
			b.BillStates + ' ' + b.BillStatesDescription AS ProductBackStatus ,
			Factory.FactoryName,
			Division.DivisionName,
			BW.WorkcenterName as BackWorkcenterName,
			BD.DivisionName as BackDivisionName,
			BV.VendorName   as BackVendorName,
			PB.ApproveUser,
			PB.ApproveDate,
			PB.CreateUser,
			PB.CreateDate,
			PB.ModifyUser,
			PB.ModifyDate
		FROM ProductBack PB
	    Left join  ProductAllot(nolock) on  ProductAllot.ProductAllotId = PB.ProductAllotId
		LEFT JOIN  dbo.MaterialIssuance MI(nolock) ON pb.MaterialIssuanceId = MI.MaterialIssuanceID
		inner join Factory on Factory.FactoryId = PB.FactoryId
		Left join Division on Division.DivisionId = PB.DivisionId
		Left join Workcenter BW on  PB.BackWorkcenterId= BW.WorkcenterId
		Left join Division BD on PB.BackDivisionId=BD.DivisionId
		Left Join Vendor BV on PB.BackVendorId=BV.VendorId
		LEFT JOIN(SELECT     BillStates.BillStates, 
			                        BillStates.BillStatesDescription
                        FROM       Bill 
						INNER JOIN BillStates ON Bill.BillId = BillStates.BillId
                        WHERE      (Bill.BillName = 'ProductBack')) AS b ON PB.ProductBackStatus = b.BillStates
			where 
				PB.FactoryId=@UFactoryId
			and ProductBackId=@I_PKId
			Order by
				PB.CreateDate desc
			return 0
	end

	if IsNull(@VendorId,'')<>''
	begin
		SELECT
			PB.ProductBackId ,
			PB.ProductBackName ,
			ProductBackType ,
			ProductAllot.ProductAllotName,
			MI.MaterialIssuanceNO,
			b.BillStates + ' ' + b.BillStatesDescription AS ProductBackStatus ,
			Factory.FactoryName,
			Division.DivisionName,
			BW.WorkcenterName as BackWorkcenterName,
			BD.DivisionName as BackDivisionName,
			BV.VendorName   as BackVendorName,
			PB.ApproveUser,
			PB.ApproveDate,
			PB.CreateUser,
			PB.CreateDate,
			PB.ModifyUser,
			PB.ModifyDate
		FROM ProductBack PB
	    Left join  ProductAllot(nolock) on  ProductAllot.ProductAllotId = PB.ProductAllotId
		LEFT JOIN  dbo.MaterialIssuance MI(nolock) ON pb.MaterialIssuanceId = MI.MaterialIssuanceID
		inner join Factory on Factory.FactoryId = PB.FactoryId
		Left join Division on Division.DivisionId = PB.DivisionId
		Left join Workcenter BW on  PB.BackWorkcenterId= BW.WorkcenterId
		Left join Division BD on PB.BackDivisionId=BD.DivisionId
		Left Join Vendor BV on PB.BackVendorId=BV.VendorId
		LEFT JOIN(SELECT     BillStates.BillStates, 
									BillStates.BillStatesDescription
						FROM       Bill 
						INNER JOIN BillStates ON Bill.BillId = BillStates.BillId
						WHERE      (Bill.BillName = 'ProductBack')) AS b ON PB.ProductBackStatus = b.BillStates
			where
			--	PB.FactoryId=@UFactoryId
				PB.BackVendorId=@VendorId
			And PB.CreateDate > getdate()-180
			Order by
				PB.CreateDate desc

	End

	if @UDivisionId<>@FDivisionId and @UDivisionId<>@TDivisionId
	Begin
		SELECT
			PB.ProductBackId ,
			PB.ProductBackName ,
			ProductBackType ,
			ProductAllot.ProductAllotName,
			MI.MaterialIssuanceNO,
			b.BillStates + ' ' + b.BillStatesDescription AS ProductBackStatus ,
			Factory.FactoryName,
			Division.DivisionName,
			BW.WorkcenterName as BackWorkcenterName,
			BD.DivisionName as BackDivisionName,
			BV.VendorName   as BackVendorName,
			PB.ApproveUser,
			PB.ApproveDate,
			PB.CreateUser,
			PB.CreateDate,
			PB.ModifyUser,
			PB.ModifyDate
		FROM ProductBack PB
	    Left join  ProductAllot(nolock) on  ProductAllot.ProductAllotId = PB.ProductAllotId
		LEFT JOIN  dbo.MaterialIssuance MI(nolock) ON pb.MaterialIssuanceId = MI.MaterialIssuanceID
		inner join Factory on Factory.FactoryId = PB.FactoryId
		Left join Division on Division.DivisionId = PB.DivisionId
		Left join Workcenter BW on  PB.BackWorkcenterId= BW.WorkcenterId
		Left join Division BD on PB.BackDivisionId=BD.DivisionId
		Left Join Vendor BV on PB.BackVendorId=BV.VendorId
		LEFT JOIN(SELECT     BillStates.BillStates, 
									BillStates.BillStatesDescription
						FROM       Bill 
						INNER JOIN BillStates ON Bill.BillId = BillStates.BillId
						WHERE      (Bill.BillName = 'ProductBack')) AS b ON PB.ProductBackStatus = b.BillStates
			where
				PB.FactoryId=@UFactoryId
			And PB.CreateDate > getdate()-180
			Order by
				PB.CreateDate desc
	End
	
	SELECT
		PB.ProductBackId ,
		PB.ProductBackName ,
		ProductBackType ,
		ProductAllot.ProductAllotName,
		MI.MaterialIssuanceNO,
		b.BillStates + ' ' + b.BillStatesDescription AS ProductBackStatus ,
		Factory.FactoryName,
		Division.DivisionName,
		BW.WorkcenterName as BackWorkcenterName,
		BD.DivisionName as BackDivisionName,
		PB.ApproveUser,
		PB.ApproveDate,
		PB.CreateUser,
		PB.CreateDate,
		PB.ModifyUser,
		PB.ModifyDate
	FROM ProductBack PB(nolock) 
	Left join  ProductAllot(nolock) on  ProductAllot.ProductAllotId = PB.ProductAllotId
	LEFT JOIN  dbo.MaterialIssuance MI(nolock) ON pb.MaterialIssuanceId = MI.MaterialIssuanceID
	inner join Factory(nolock)  on Factory.FactoryId = PB.FactoryId
	Left join Division(nolock)  on Division.DivisionId = PB.DivisionId
	Left join Workcenter BW(nolock)  on  PB.BackWorkcenterId= BW.WorkcenterId
	Left join Division BD(nolock)  on BW.DivisionId=BD.DivisionId
	LEFT JOIN(SELECT     BillStates.BillStates, 
			                    BillStates.BillStatesDescription
                    FROM       Bill (nolock) 
					INNER JOIN BillStates(nolock)  ON Bill.BillId = BillStates.BillId
                    WHERE      (Bill.BillName = 'ProductBack')) AS b ON PB.ProductBackStatus = b.BillStates
		where
			PB.FactoryId=@UFactoryId
		--AND (PB.DivisionId=@UDivisionId or BD.DivisionId=@UDivisionId  or BD.DivisionId = 'DIV10000000N' )
		And PB.CreateDate > getdate()-180
		Order by
			PB.CreateDate desc

			return 0
END


--SELECT *FROM  Division



