
-- =============================================
-- Author:		<Orbit andraw>
-- Create date: <2016.08.12>
-- Description:	为OrderFieldSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingTVTreeView]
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
	DECLARE @divisionid VARCHAR(12)=''
	SELECT @divisionid = DivisionId FROM dbo.SysUser  WHERE UserId = @I_OrBitUserId

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT    
			OFS.OrderFieldSettingId,  
			OFS.OrderName,
            OFS.ModelSettingId,
			MDS.ModelName,
			OFS.ProductName
		FROM        OrderFieldSetting OFS
		INNER JOIN DBO.ModelSetting MDS ON OFS.ModelSettingId=MDS.ModelSettingId
		INNER JOIN DBO.SysUser SU ON OFS.CreateUserId=SU.UserId
		--LEFT JOIN MO on MO.MOId=OFS.MOId
	 --   left join Product on Product.ProductId=OFS.ProductId
	 --   left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		where OFS.OrderFieldSettingId=@I_PKId and OFS.OrderType='TV'
		ORDER BY OFS.CreateDate desc

		return 0
	END

    
	IF @I_OrBitUserName IN('YF1002','Liaodm','1001714','1001942','YF2002','YF1002','1001570') --OR @divisionid  IN ('DIV10000000X','DIV100000006')
	BEGIN
        SELECT  OFS.OrderFieldSettingId,  
				OFS.OrderName,
				OFS.ModelSettingId,
				MDS.ModelName,
				OFS.ProductName
			FROM        OrderFieldSetting OFS
			INNER JOIN DBO.ModelSetting MDS ON OFS.ModelSettingId=MDS.ModelSettingId
			 where OFS.OrderType='TV'    
			ORDER BY OFS.CreateDate DESC
            
			RETURN 0

	end
			
	--向前台返回所有的数据时执行
	if  exists(select 1 from dbo.OrderFieldSetting where OrderFieldSetting.IsHdden=1 )
	begin
	        SELECT  OFS.OrderFieldSettingId,  
				OFS.OrderName,
				OFS.ModelSettingId,
				MDS.ModelName,
				OFS.ProductName
			FROM        OrderFieldSetting OFS
			INNER JOIN DBO.ModelSetting MDS ON OFS.ModelSettingId=MDS.ModelSettingId
			INNER JOIN dbo.SysUser b ON b.UserId = OFS.CreateUserId  AND b.DivisionId = @divisionid
			 where OFS.OrderType='TV'    
			ORDER BY OFS.CreateDate desc
			return 0
	end
	else
	begin
		     SELECT  OFS.OrderFieldSettingId,  
				OFS.OrderName,
				OFS.ModelSettingId,
				MDS.ModelName,
				OFS.ProductName
			FROM        OrderFieldSetting OFS
			INNER JOIN DBO.ModelSetting MDS ON OFS.ModelSettingId=MDS.ModelSettingId
	    	INNER JOIN dbo.SysUser b ON b.UserId = OFS.CreateUserId  AND b.DivisionId = @divisionid
			 where OFS.OrderType='TV'
			ORDER BY OFS.CreateDate desc
			return 0

	end
	


	
END



--SELECT * FROM dbo.VendorDeliveryItemLot WHERE boxsn ='BBXWG00000000032'
--SELECT * FROM dbo.OrderFieldSetting WHERE OrderName ='201007071400'
--SELECT * FROM dbo.SysUser WHERE UserId ='SUR1000004YL'
--SELECT * FROM dbo.Division WHERE DivisionId ='DIV10000000W'

