
-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[QCMOSTDTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',			--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition NVARCHAR(max)='',	--过滤条件表达式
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
	DECLARE @factoryid VARCHAR(12)
	SELECT @factoryid = FactoryId FROM dbo.SysUser WHERE userid = @I_OrBitUserId 

	if @I_PKId<>''
	begin
		SELECT
			MOId ,
			right(MOName, 10)          as MOName ,
			MOTypeId ,
			MOType.UserCodeDescription as MOType ,
			prdname                    as ProductName ,
			SOName ,
			MO.MOERPStatus ,
			MO.OrganID                 AS 'CustmerPo' ,
			MO.BatchNum
		FROM MO
		left join Product on Product.ProductId=MO.ProductId
		left join UserCode MOType on MOType.UserCodeId=MO.MOTypeId and MOType.ParentUserCodeId='URC1000000DR'
		left join Factory on Factory.FactoryId=MO.FactoryId
		left outer JOIN(
			SELECT dbo.BillStates.BillStates, dbo.BillStates.BillStatesDescription FROM dbo.Bill 
			LEFT OUTER JOIN dbo.BillStates ON dbo.Bill.BillId = dbo.BillStates.BillId WHERE (dbo.Bill.BillName = N'MO')
			) as MOStatusTable on MO.MOStatus = MOStatusTable.BillStates 
		where MOId=@I_PKId
		return 0
	END
    if @I_ParentPKId<>''
	begin
		SELECT MOId,right(MOName,10) as MOName,MOTypeId,MOType.UserCodeDescription as MOType,
		PrdName as ProductName,SoName,mo.OrganID AS 'CustmerPo',mo.BatchNum FROM MO 
		left join Product on Product.ProductId=MO.ProductId
		left join UserCode MOType on MOType.UserCodeId=MO.MOTypeId and MOType.ParentUserCodeId='URC1000000DR'
		left join Factory on Factory.FactoryId=MO.FactoryId
		left outer JOIN(
			SELECT dbo.BillStates.BillStates, dbo.BillStates.BillStatesDescription FROM dbo.Bill 
			LEFT OUTER JOIN dbo.BillStates ON dbo.Bill.BillId = dbo.BillStates.BillId WHERE (dbo.Bill.BillName = N'MO')
			) as MOStatusTable on MO.MOStatus = MOStatusTable.BillStates 
		where MOId=@I_ParentPKId
		return 0
	END
    
	SELECT
		MOId ,
		RIGHT(MOName, 10)          AS MOName ,
		MOTypeId ,
		MOType.UserCodeDescription AS MOType ,
		Product.prdname            AS ProductName ,
		SOName ,
		MO.MOERPStatus,
		MO.OrganID                 AS 'CustmerPo' ,
		MO.BatchNum
	FROM MO
	LEFT JOIN Product ON Product.ProductId=MO.ProductId
	LEFT JOIN UserCode MOType ON MOType.UserCodeId=MO.MOTypeId AND MOType.ParentUserCodeId IN('URC1000000DR','URC1000000Q6')
	WHERE mo.FactoryId=@factoryid AND LEFT(prdname,1) <> '5' AND 
	MO.CreateDate >= GETDATE() - 360 -- AND mo.MOERPStatus <> '已结算'
	return 0
END





