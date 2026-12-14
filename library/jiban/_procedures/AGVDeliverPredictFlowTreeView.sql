
-- =============================================
-- Author:		<yf1002>
-- Create date: <12  3 2022 11:54AM>
-- Description:	为AGVDeliverPredictFlow创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVDeliverPredictFlowTreeView]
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
	DECLARE @OrderNo VARCHAR(40)=''
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     *
			FROM        AGVDeliverPredictFlow
			where AGVDeliverPredictFlowId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
        SELECT @OrderNo = OrderNo  FROM dbo.AGVDeliverMaster WHERE AGVDeliverMasterID = @I_ParentPKId
		DECLARE @AGVTaskList TABLE(OrderNo VARCHAR(40),boxsn VARCHAR(50),cellname VARCHAR(40),IsAGVMoveCell INT)
		INSERT INTO @AGVTaskList
		        ( OrderNo,boxsn,cellname,IsAGVMoveCell)
	  SELECT DISTINCT a.OrderNo,a.BoxSN,a.CellName,d.IsAGVMoveCell  FROM AGVDeliverPredictFlow a
	    inner JOIN dbo.AGVTaskInstructItem d ON d.SN = a.BoxSN AND d.CellName = a.CellName
		inner JOIN dbo.AGVTaskInstruct e ON e.AGVTaskInstructId = d.AGVTaskInstructId AND e.TaskType =1 
	   WHERE OrderNo = @OrderNo
  

			SELECT  DISTINCT   c.prdname AS productname, a.OrderNo,a.Sort,a.CellName,a.BoxQty,a.SplitSentQty,a.SplitReturnQty,
			a.Num,CASE  ISNULL(b.IsAGVMoveCell,9) 
			      WHEN 9 THEN '没有任务号'
			      WHEN 0 THEN '待处理'
			      WHEN  1 THEN '处理完成'
				  WHEN  2 THEN '处理失败'
				  WHEN  3 THEN '手动处理'
				  END AS  AGV处理结果,b.IsAGVMoveCell,CONVERT(CHAR,a.CreateDate,120) createdate,			
			a.CellHeader,a.AGVCallRouteNo,a.Boxtype,a.ProductionDateCode,
			 case  ISNULL(b.IsAGVMoveCell,9) 
		      when 9     then  '[RowColor:Y4Z]' 
		      when 0   then  '[RowColor:YAZ]' 
		      when 2   then  '[RowColor:Y4A]' 
		      when 1  then  '[RowColor:YEZ]' 
			  when 3  then  '[RowColor:YEZ]' 
			end
				            ColorControlId  
			 
			FROM        AGVDeliverPredictFlow a
			   LEFT JOIN @AGVTaskList b ON b.boxsn = a.BoxSN  AND b.cellname = a.CellName
			   left JOIN product  c ON c.ProductId =a.Productid		 
			where a.OrderNo = @OrderNo --AND a.CellName ='1#2FAGVB0172901'
			  ORDER BY a.Num DESC 
			return 0
	end	
			
			--向前台返回所有的数据时执行
			SELECT   DISTINCT   *
			FROM        AGVDeliverPredictFlow
			return 0
END



