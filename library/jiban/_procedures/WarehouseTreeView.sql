-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<获取Workcenter的导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[WarehouseTreeView]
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

	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId
	
	if @I_PKId<>''
	begin
		SELECT
			WorkcenterId ,
			WorkcenterName as WarehouseName,
			WorkcenterDescription as WarehouseDescription,
			t1.ProductStoreType,
			DepositCode,
			IsLock
		FROM
			Workcenter
		LEFT  JOIN (SELECT     TOP (100) PERCENT ParameterValue AS ProductStoreTypeID, ParameterDescription AS ProductStoreType
                    FROM          SysParameter
                    WHERE      (ParameterName = '[ProductStore Type]')
                    ORDER BY ProductStoreTypeID) AS t1 ON Workcenter.ProductStoreType = t1.ProductStoreTypeID 
		WHERE
			(WorkcenterId = @I_PKId)
		and Workcenter.ProductStoreType <> '0'
		ORDER BY
			WorkcenterName

		return 0
	END
	
	IF @I_OrBitUserName = '1002873'
	BEGIN 
		SELECT
		Workcenter.WorkcenterId ,
		WorkcenterName  as WarehouseName,
		WorkcenterDescription as WarehouseDescription,
		WorkcenterCode as WarehouseCode,
		t1.ProductStoreType,
		DepositCode,
		IsLock
		FROM
			Workcenter
		LEFT  JOIN (SELECT     TOP (100) PERCENT ParameterValue AS ProductStoreTypeID, ParameterDescription AS ProductStoreType
	            FROM          SysParameter
	            WHERE      (ParameterName = '[ProductStore Type]')
	            ORDER BY ProductStoreTypeID) AS t1 ON Workcenter.ProductStoreType = t1.ProductStoreTypeID 
		where			
			Workcenter.ProductStoreType <> '0'
		ORDER BY
			WorkcenterName
	
		return 0
	END
	

	SELECT
		Workcenter.WorkcenterId ,
		WorkcenterName  as WarehouseName,
		WorkcenterDescription as WarehouseDescription,
		WorkcenterCode as WarehouseCode,
		t1.ProductStoreType,
		DepositCode,
		IsLock
	FROM
		Workcenter
	LEFT  JOIN (SELECT     TOP (100) PERCENT ParameterValue AS ProductStoreTypeID, ParameterDescription AS ProductStoreType
            FROM          SysParameter
            WHERE      (ParameterName = '[ProductStore Type]')
            ORDER BY ProductStoreTypeID) AS t1 ON Workcenter.ProductStoreType = t1.ProductStoreTypeID 
	where
		FactoryId = @FactoryId
	   AND DivisionId = @DivisionId AND
		Workcenter.ProductStoreType <> '0'
	ORDER BY
		WorkcenterName

	return 0
END



