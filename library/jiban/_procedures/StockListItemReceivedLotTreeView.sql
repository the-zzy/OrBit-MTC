
-- =============================================
-- Author:		<YF1002>
-- Create date: <10 31 2022  9:39AM>
-- Description:	为StockListItemReceivedLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StockListItemReceivedLotTreeView]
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
     DECLARE @Stocklistid VARCHAR(12)=''
	 DECLARE @ToWorkcenterid VARCHAR(12)=''

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     *
			FROM        StockListItemReceivedLot
			where StockListItemReceivedLotId=@I_PKId 
			return 0
	end
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
	    IF LEFT(@I_ParentPKId,3) = 'MTL'
		BEGIN
		   
           SELECT @Stocklistid = a.MaterialIssuanceId,@ToWorkcenterid = a.ToWorkcenterId  FROM  dbo.MaterialIssuance  a
		   WHERE  a.MaterialIssuanceId = @I_ParentPKId  
		   
		END
		ELSE
		BEGIN
		  
		   SELECT @Stocklistid =a.StockListID
		     FROM  dbo.StockList a    WHERE  a.StockListID = @I_ParentPKId
		   
		END
		
		 SELECT a.MaterialIssuanceNO,c.WorkcenterName,l.MOName,e.prdname,k.SLotNORequesdQty AS '需求数量',k.RecivedQty   AS '接收数量',
		 e.WHPerson,e.ProductDescription		       
		  FROM StocklistMoitemReceived k
		    LEFT JOIN dbo.MaterialIssuance a ON k.Stocklistid = a.MaterialIssuanceID
		    INNER JOIN dbo.Workcenter c ON c.WorkcenterId = @ToWorkcenterid
			INNER JOIN mo l ON l.moid = k.moid 
			LEFT JOIN  product e ON e.ProductId = k.Productid
			WHERE a.Stocklistid = @Stocklistid
			 

		--	SELECT * FROM dbo.StocklistMoitemReceived
		 
	    RETURN 0
	end		
			
			--向前台返回所有的数据时执行
			SELECT     *
			FROM        StockListItemReceivedLot
			return 0
END

 

 --UPDATE dbo.StockListItemReceivedLot SET Stocklistid ='MTLC00001EMO'

