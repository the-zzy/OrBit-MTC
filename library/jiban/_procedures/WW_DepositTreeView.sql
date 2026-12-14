
-- =============================================
-- Author:		<1002443>
-- Create date: <12  6 2021  4:04PM>
-- Description:	为WW_Deposit创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WW_DepositTreeView]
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
   DECLARE  @AccessoryIssueName NVARCHAR(50)
   DECLARE @Workcenterid VARCHAR(12)=''
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN  
	      SELECT @AccessoryIssueName = AccessoryIssueName FROM AccessoryIssue  where AccessoryIssueId=@I_PKId 
			SELECT     
         WW_DepositId,FactoryId	,DivisionId	,WorkCenterId,	VendorId	,ProductId,	Qty,	LastModifyDate	,ModifyUserId	,LotSN	,CASE  WHEN ISonCang=1 THEN '在产线'

                  WHEN ISonCang=0 THEN '在产线'  END AS 是否在库 ,	PickingListName,	IsCancel,	SiteId AS 场地
			FROM        WW_Deposit
			where PickingListName=@AccessoryIssueName 
			return 0
	END
    
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN  
	  IF @I_PlugInCommand ='MTISA'
	  begin
	     SELECT @Workcenterid = ToWorkcenterId  FROM dbo.MaterialIssuance WHERE MaterialIssuanceID = @I_ParentPKId
		 SELECT WW_DepositId,c.WorkcenterName,b.ProductName,a.qty,a.PickingListName,a.Remark   FROM dbo.WW_Deposit a
		     INNER JOIN productroot b ON b.DefaultProductId = a.ProductId
			 INNER JOIN dbo.Workcenter c ON c.WorkcenterId = a.WorkCenterId 
			 WHERE a.WorkCenterId = @Workcenterid
		 RETURN 0
       END
       

	      SELECT @AccessoryIssueName = AccessoryIssueName FROM AccessoryIssue  where AccessoryIssueId=@I_PKId 
			SELECT     
         WW_DepositId,FactoryId	,DivisionId	,WorkCenterId,	VendorId	,ProductId,	Qty,	LastModifyDate	,ModifyUserId	,LotSN	,CASE  WHEN ISonCang=1 THEN '在产线'

                  WHEN ISonCang=0 THEN '在产线'  END AS 是否在库 ,	PickingListName,	IsCancel,	SiteId AS 场地
			FROM        WW_Deposit
			where PickingListName=@AccessoryIssueName 
			return 0
	END
    

		if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN

	SELECT @AccessoryIssueName = AccessoryIssueName FROM AccessoryIssue  where AccessoryIssueId=@I_ParentPKId 
					SELECT     
            WW_DepositId,FactoryId	,DivisionId	,WorkCenterId,	VendorId	,ProductId,	Qty,	LastModifyDate	,ModifyUserId	,LotSN	,CASE  WHEN ISonCang=1 THEN '在产线'

 WHEN ISonCang=0 THEN '在产线'  END AS 是否在库 ,	PickingListName,	IsCancel,	SiteId AS 场地
			FROM        WW_Deposit
			--LEFT JOIN dbo.Site ON Site.SiteId = WW_Deposit.SiteId
			where PickingListName=@AccessoryIssueName 
			return 0
	end
			
			
			--向前台返回所有的数据时执行
			SELECT     *
			FROM        WW_Deposit
			return 0
END





