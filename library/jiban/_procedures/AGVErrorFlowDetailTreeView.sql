
-- =============================================
-- Author:		<YF1002>
-- Create date: <10 29 2022  1:46PM>
-- Description:	为AGVErrorFlow创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVErrorFlowDetailTreeView]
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
	DECLARE @TaskNo INT =0

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT  TOP 100   *
			FROM        AGVErrorFlow
			where AGVErrorFlowId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
       --   SELECT @TaskNo = TaskNo FROM AGVTaskInstruct WHERE AGVTaskInstructId = @I_ParentPKId

			--SELECT  TOP  500   AGVErrorFlowId,TaskNo AS '任务号',
			--CASE type WHEN 0 THEN '通用错误' 
			--  WHEN 1 THEN '上储信息' 
			--  WHEN 2 THEN '下储信息' 
			--  WHEN 3 THEN '皮带线信息' 
			--  WHEN 4 THEN '自动预约小车' 
			--  WHEN 7 THEN 'AGV服务器通信日志' 
			--  WHEN 8 THEN '皮带线服务器通信日志' 
			--  end	AS '类别',IsRetryOk 重试状态 ,RetryQty 重次次数,CreateDate,
			--Simplemsg AS '简单说明',Msg '报错说描述'
			--FROM        AGVErrorFlow WHERE   TaskNo  > 0 
			--ORDER BY CreateDate DESC 
        SELECT b.AGVTaskInstructItemId,a.TaskNo,CONVERT(CHAR,a.CreateDate,23)  '任务日期',b.sn,b.CellName,b.AGVFloor AS AGV车层号,
		   CASE b.IsSendAGV WHEN 0 THEN '未发送' 
		       WHEN 1 THEN '已发送'   WHEN 2 THEN '发送失败' END IsSendAGV,

		      CASE   WHEN  b.IsAGVMoveCell= 0 AND a.TaskState = 1 THEN '系统异常' 
			         WHEN  b.IsAGVMoveCell= 2  THEN '处理失败'   
					 ELSE CAST( b.IsAGVMoveCell AS CHAR)
			  END AS IsAGVMoveCell,a.TaskState,
		     ISNULL(b.Message,'') Message FROM dbo.AGVTaskInstruct a 
		     INNER JOIN dbo.AGVTaskInstructItem b ON b.AGVTaskInstructId = a.AGVTaskInstructId
			 WHERE b.IsAGVMoveCell =2 or (a.TaskState = 1 AND b.IsAGVMoveCell = 0) ORDER BY a.CreateDate DESC 

			return 0
	end	
			
			--向前台返回所有的数据时执行
			SELECT   TOP 500  *
			FROM        AGVErrorFlow ORDER BY CreateDate DESC 
			return 0
END


