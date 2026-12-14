
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06 16 2020  5:33PM>
-- Description:	为MaterialIssuanceMO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MaterialIssuanceMOTreeView]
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


	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	declare @WorkcenterId char(12)=''
	declare @WorkcenterName	NVARCHAR(50)=''

	SELECT @WorkcenterId=ToWorkcenterId FROM MaterialIssuance(nolock) where MaterialIssuanceID=@I_ParentPKId
	SELECT @WorkcenterName=WorkcenterName FROM Workcenter WHERE WorkcenterId = @WorkcenterId

	declare @SMTMountName nvarchar(100)=''
	declare @Id int=0
	
	declare @MaterialIssuanceMO table
	(
		Id int identity(1,1),
		MaterialIssuanceMOId char(12),
		MaterialIssuanceId char(12),
		MOId char(12),
		MOName nvarchar(50),
		ProductId char(12),
		ProductName nvarchar(50),
		ProductDescription nvarchar(200),
		MOQtyRequired decimal(18,6),
		BoardFace nvarchar(50),
		SideCount char(1),
		MachineModel nvarchar(50),
		MakeupNumber Int,
		CreateUser nvarchar(50),
		CreateDate datetime ,
		IsHaveSMTMount  bit default 0,
		SMTMountName nvarchar(500) default ''
	)

	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		--如果为SMT线，则需要查找料站表，按工单、料号、机台、面别条件查找，其中工单为可选
		IF ISNULL(LEFT(@WorkcenterName,1),'') = 'S'
		BEGIN
			insert into @MaterialIssuanceMO
			(
				MaterialIssuanceMOId ,
				MaterialIssuanceId ,
				MOId ,
				MOName ,
				ProductId,
				ProductName ,
				ProductDescription ,
				MOQtyRequired ,
				BoardFace ,
				SideCount,
				MachineModel,
				MakeupNumber ,
				CreateUser ,
				CreateDate 
			)
			SELECT DISTINCT
				   MaterialIssuanceMO.MaterialIssuanceMOId ,
				   MaterialIssuanceMO.MaterialIssuanceId ,
				   MaterialIssuanceMO.MOId ,
				   right(MO.MOName, 10)              as MOName ,
				   MO.ProductId,
				   ProductRoot.ProductName ,
				   Product.ProductDescription ,
				   CAST(MO.MOQtyRequired AS FLOAT) as MOQtyRequired ,
				   BoardFace ,
				   Product.SideCount,
				   Workcenter_Machine.MachineModel,
				   --Product.MakeupNumber,
				   case MachineModel.IsLineBoard
				   when 1 then Product.MakeupNumber
				   else 1 end    as MakeupNumber ,
				   MaterialIssuanceMO.CreateUser ,
				   MaterialIssuanceMO.CreateDate
			FROM MaterialIssuanceMO (nolock)
			inner join MO (nolock) on MO.MOId = MaterialIssuanceMO.MOId
			inner join Product (nolock) on Product.ProductId = MO.ProductId
			inner join ProductRoot (nolock) on ProductRoot.ProductRootId = Product.ProductRootId
			Inner join MaterialIssuance (nolock) on MaterialIssuance.MaterialIssuanceID = MaterialIssuanceMO.MaterialIssuanceId
			inner join Workcenter_Machine on MaterialIssuance.ToWorkcenterId = Workcenter_Machine.WorkcenterId
			inner join MachineModel on MachineModel.MachineModel = Workcenter_Machine.MachineModel
			where MaterialIssuanceMO.MaterialIssuanceId = @I_ParentPKId

			--定义变量
			Declare @MaterialIssuanceMOId char(12)=''
			Declare @MOId char(12)=''
			Declare @ProductId char(12)=''
			Declare @BoardFace nvarchar(50)=''
			declare @MakeupNumber int=0
			declare @MachineModel nvarchar(50)=''

			declare @sMakeupNumber int=0

			Declare FastCur CURSOR FAST_FORWARD  LOCAL FOR  --游标 快速 本地
			Select distinct
				Id,
				MaterialIssuanceMOId ,
				MOId ,
				ProductId ,
				BoardFace,
				MakeupNumber,
				MachineModel
			FROM @MaterialIssuanceMO		
			OPEN FastCur --打开游标
			FETCH NEXT FROM FastCur    --给变量填充游标数据数据
			INTO @Id,@MaterialIssuanceMOId,@MOId,@ProductId,@BoardFace,@MakeupNumber,@MachineModel
			WHILE (@@fetch_status = 0) --判断是否还有数据
			BEGIN

				if exists(Select SMTMount.SMTMountName from SMTMount (nolock)
					Where SMTMount.MOId = @MOId
						And SMTMount.ProductId=@ProductId
						And SMTMount.Side = @BoardFace
						and SMTMount.MachineModel=@MachineModel and IsActivity=1)
				Begin

					Set @SMTMountName=''					
					Set @sMakeupNumber=0

					Select 
						@SMTMountName=SMTMount.SMTMountName 
					from SMTMount
					Where SMTMount.MOId = @MOId
						And SMTMount.ProductId=@ProductId
						And SMTMount.Side = @BoardFace
						And SMTMount.MachineModel=@MachineModel and IsActivity=1

					Update @MaterialIssuanceMO set
						IsHaveSMTMount = 1 ,
						SMTMountName =  @SMTMountName
					where Id=@Id

				End
				else
				Begin
					if exists(Select SMTMount.SMTMountName from SMTMount (nolock)
						Where IsNull(SMTMount.MOId,'') = ''
							And SMTMount.ProductId=@ProductId
							And SMTMount.Side = @BoardFace
							And SMTMount.MachineModel=@MachineModel and IsActivity=1)
					Begin
										
						Set @SMTMountName=''					
						Set @sMakeupNumber=0

						Select 
							@SMTMountName=SMTMount.SMTMountName 
						from SMTMount
						Where isnull(SMTMount.MOId,'') = ''
							And SMTMount.ProductId=@ProductId
							And SMTMount.Side = @BoardFace
							And SMTMount.MachineModel=@MachineModel and IsActivity=1
				
						Update @MaterialIssuanceMO set
							IsHaveSMTMount = 1 ,
							SMTMountName =  @SMTMountName
						where Id=@Id
				
					End
				End

				Set @MaterialIssuanceMOId=''
				Set @MOId=''
				Set @ProductId=''
				Set @BoardFace=''
				Set @MakeupNumber=0
				Set @MachineModel=''
				FETCH NEXT FROM FastCur  --给变量填充下一条游标数据数据
				INTO @Id,@MaterialIssuanceMOId,@MOId,@ProductId,@BoardFace,@MakeupNumber,@MachineModel
			END
			Close FastCur
			DEALLOCATE FastCur
		END
		ELSE
		BEGIN
			insert into @MaterialIssuanceMO
			(
				MaterialIssuanceMOId ,
				MaterialIssuanceId ,
				MOId ,
				MOName ,
				ProductId,
				ProductName ,
				ProductDescription ,
				MOQtyRequired ,
				CreateUser ,
				CreateDate 
			)
			SELECT DISTINCT
				   MaterialIssuanceMO.MaterialIssuanceMOId ,
				   MaterialIssuanceMO.MaterialIssuanceId ,
				   MaterialIssuanceMO.MOId ,
				   right(MO.MOName, 10)              as MOName ,
				   MO.ProductId,
				   ProductRoot.ProductName ,
				   Product.ProductDescription ,
				   CAST ( MO.MOQtyRequired AS FLOAT) as MOQtyRequired ,
				   MaterialIssuanceMO.CreateUser ,
				  MaterialIssuanceMO.CreateDate 
			FROM MaterialIssuanceMO (nolock)
			inner join MO (nolock) on MO.MOId = MaterialIssuanceMO.MOId
			inner join Product (nolock) on Product.ProductId = MO.ProductId
			inner join ProductRoot (nolock) on ProductRoot.ProductRootId = Product.ProductRootId
			Inner join MaterialIssuance (nolock) on MaterialIssuance.MaterialIssuanceID = MaterialIssuanceMO.MaterialIssuanceId
			where
				MaterialIssuanceMO.MaterialIssuanceId = @I_ParentPKId
	    END

		SELECT
			MaterialIssuanceMOId ,
			MaterialIssuanceId ,
			MOId ,
			MOName ,
			ProductId ,
			ProductName ,
			ProductDescription ,
			CAST(MOQtyRequired AS FLOAT) MOQtyRequired ,
			BoardFace ,
			CASE when SideCount='S' then '单面' when SideCount='D' then '双面' end SideCount,
			MakeupNumber,
			MachineModel,
			CreateUser ,
			CONVERT(CHAR,CreateDate,120) AS Createdate ,
			IsHaveSMTMount as '是否有料站表',
			SMTMountName
		FROM @MaterialIssuanceMO
		return 0
	end


	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		 SELECT
			MaterialIssuanceMO.MaterialIssuanceMOId,
			MaterialIssuanceMO.MaterialIssuanceId,
			MaterialIssuanceMO.MOId,
			MO.MOName,
			ProductRoot.ProductName,
			--Product.ProductDescription,
		 	CAST(MO.MOQtyRequired AS FLOAT) as MOQtyRequired,
			CAST(MaterialIssuanceMO.NowRequiredQty AS FLOAT) as NowRequiredQty,
			BoardFace,
			CreateUser,
			CONVERT(CHAR,MaterialIssuanceMO.Createdate,120) AS Createdate
		   FROM        MaterialIssuanceMO
		   inner join MO on MO.MOId=MaterialIssuanceMO.MOId
		   inner join Product on Product.ProductId=MO.ProductId
		   inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	    where MaterialIssuanceMOId=@I_PKId 
		return 0
	end

			
	--向前台返回所有的数据时执行
	SELECT     
		MaterialIssuanceMO.MaterialIssuanceMOId,
		MaterialIssuanceID,
		MaterialIssuanceMO.MOId,
		MO.MOName,
		ProductRoot.ProductName,
		Product.ProductDescription,
		CAST(MO.MOQtyRequired AS FLOAT) as MOQtyRequired,
		CAST(MaterialIssuanceMO.NowRequiredQty AS FLOAT) as NowRequiredQty,
		BoardFace,
		CreateUser,
		CONVERT(CHAR,MaterialIssuanceMO.Createdate,120) AS Createdate
	FROM        MaterialIssuanceMO
	inner join MO on MO.MOId=MaterialIssuanceMO.MOId
	inner join Product on Product.ProductId=MO.ProductId
	inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId

	return 0

END





