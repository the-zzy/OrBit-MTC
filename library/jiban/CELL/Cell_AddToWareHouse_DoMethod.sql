
-- =============================================
-- Author:		<Billy>
-- Create date: <2020-07-06>
-- Description:	创建库位范围
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Cell_AddToWareHouse_DoMethod]
    @I_Sender NVARCHAR(200) = '' ,                    --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,      --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,                     --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,                --插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,             --过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,                    --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,             --用户名
    @I_ResourceId CHAR(12) = '' ,                     --资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,              --资源名
    @I_PKId CHAR(12) = '' ,                           --主键
    @I_ParentPKId CHAR(12) = '' ,                     --父级主键
    @I_Parameter NVARCHAR(max) = '',                   --插件参数
--以上变量为服务固定接口参数，必须在每一个过程中实现。

@WareHouseName nvarchar(50)

--用户变量结束
AS
BEGIN
    -- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    --执行SaveData,注意：以下过程必须根据业务的需求进行调整
    --如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	declare @WareHouseId char(12)
	declare @CellId char(12)
	declare @WorkCenterCellId char(12)

	declare @CellCount int=0

	declare @PKIdTemp table
	(
		Id Int,
		PKId char(12)
	)

	declare @CellTemp table
	(
		Id int identity(1,1),
		CellId char(12)
	)

	declare @WorkCenterCell table
	(
		 WorkCenterCellId  char(12),
		 WorkcenterId  char(12),
		 CellId  char(12),
		 CreateUser  nvarchar(50),
		 CreateDate  datetime,
		 ModflyUser  nvarchar(50),
		 ModflyDate  datetime,
		 FactoryId  char(12),
		 DivisionId  char(12)
	 )

	Insert into @CellTemp
	(
	    CellId
	)
	Select * from ConvertParameterToTable(@I_Parameter,';')
	
	
	Set @CellId=''

	Select @WareHouseId =WorkcenterId from Workcenter where FactoryId=@FactoryId and WorkcenterName=@WareHouseName

	Select @CellCount=max(Id) from @CellTemp

	insert into @PKIdTemp
	(
	    Id ,
	    PKId
	)
	exec SysGetObjectPKIdBatch
	    @ObjectId = '' ,    -- char(12)
	    @ObjectName = N'WorkCenterCell' , -- nvarchar(100)
	    @RowCount = @CellCount       -- int
	

	Insert into WorkCenterCell
	(
	    WorkCenterCellId ,
	    WorkcenterId ,
	    CellId ,
	    CreateUser ,
	    CreateDate ,
	    ModflyUser ,
	    ModflyDate ,
	    FactoryId ,
	    DivisionId
	)
	Select
		P.PKId,
		@WareHouseId,
		C.CellId,
		@I_OrBitUserName,
		getdate(),
		@I_OrBitUserName,
		getdate(),
		@FactoryId,
		@DivisionId
	from @CellTemp C
	inner join @PKIdTemp P on P.Id = C.Id
	Where
		C.CellId not in
		(
			Select CellId from WorkCenterCell where WorkcenterId = @WareHouseId
		)

	Set @I_ReturnMessage='ServerMessage:库位绑定仓库成功!'
	RETURN 0

END

