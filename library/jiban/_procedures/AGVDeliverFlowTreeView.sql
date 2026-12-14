
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 16 2022  5:53PM>
-- Description:	为AGVDeliverFlow创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVDeliverFlowTreeView]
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
	DECLARE @orderName VARCHAR(50)=''
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     *
			FROM        AGVDeliverFlow
			where AGVDeliverFlowId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
        SELECT @orderName =OrderNo FROM dbo.AGVDeliverMaster WHERE AGVDeliverMasterID = @I_ParentPKId
			SELECT  DISTINCT   a.AGVDeliverFlowId,E.CarNo,E.TaskNo,a.boxsn,b.Boxtype,a.boxqty ,c.prdname AS Productname,d.CellName AS '下储储位',b.CellName AS '箱号储位',
			CASE d.IsSendAGV WHEN 0 THEN '未发送' WHEN 1 THEN '已发送' WHEN 2 THEN '发送失败' END 发车状态,
			CASE a.HandleType WHEN 0 THEN 'AGV发料中'  WHEN 1 THEN 'AGV发料失败' WHEN 2 THEN '下架成功待皮带线扫描' 
			WHEN 3 THEN '皮带线已下架待回写WMS' WHEN 4 THEN '回写WMS成功' WHEN 5 THEN '回写WMS失败'  END  返回状态,
			ISNULL(d.Message,'') AS 'AGV信息',			c.ProductDescription,a.HandleError AS 失败原因
			FROM        AGVDeliverFlow a
			   INNER JOIN dbo.WW_RMInventory b ON b.boxsn = a.BoxSN 
			   INNER JOIN dbo.Product c ON c.ProductId = b.ProductId
			   inner JOIN dbo.AGVTaskInstructItem d ON d.AGVTaskInstructItemId = a.AGVTaskInstructItemId
			   LEFT JOIN dbo.AGVTaskInstruct e ON e.AGVTaskInstructId = d.AGVTaskInstructId
			where OrderNo=@orderName  ORDER BY e.TaskNo 
			return 0
	end
			
			--向前台返回所有的数据时执行
			SELECT     *
			FROM        AGVDeliverFlow
			return 0
END

