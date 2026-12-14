
-- =============================================
-- Author:		<YF1002>
-- Create date: <10 29 2022  1:46PM>
-- Description:	为AGVErrorFlow创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVErrorFlowTreeView]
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
	  SELECT @TaskNo = TaskNo FROM AGVTaskInstruct WHERE AGVTaskInstructId = @I_ParentPKId
	  --  DECLARE @Task TABLE(id INT IDENTITY(1,1),AGVErrorFlowId VARCHAR(12),TaskNo INT,
		 --   类别 NVARCHAR(200),重试状态 NVARCHAR(50),重次次数 INT,CreateDate VARCHAR(12),简单说明  NVARCHAR(255),报错说描述 NVARCHAR(2000))
	  -- INSERT INTO @Task
	  --         ( AGVErrorFlowId,TaskNo,类别,重试状态,重次次数,CreateDate,简单说明,报错说描述)        
			--SELECT  DISTINCT   AGVErrorFlowId,TaskNo AS '任务号',
			--CASE type WHEN 0 THEN '通用错误' 
			--  WHEN 1 THEN '上储信息' 
			--  WHEN 2 THEN '下储信息' 
			--  WHEN 3 THEN '皮带线信息' 
			--  WHEN 4 THEN '自动预约小车' 
			--  WHEN 7 THEN 'AGV服务器通信日志' 
			--  WHEN 8 THEN '皮带线服务器通信日志' 
			--  end	AS '类别',IIF(IsRetryOk =0,'失败','成功') 重试状态 ,RetryQty 重次次数,CONVERT(CHAR,CreateDate,112) AS CreateDate ,
			--Simplemsg AS '简单说明',Msg '报错说描述'
			--FROM        AGVErrorFlow  WHERE TaskNo =  3151 --   ''@TaskNo
	  --   	  UNION  
		   SELECT DISTINCT  MAX(AGVErrorFlowId) AS AGVErrorFlowId,TaskNo AS '任务号',
			CASE type WHEN 0 THEN '通用错误' 
			  WHEN 1 THEN '上储信息' 
			  WHEN 2 THEN '下储信息' 
			  WHEN 3 THEN '皮带线信息' 
			  WHEN 4 THEN '自动预约小车' 
			  WHEN 7 THEN 'AGV服务器通信日志' 
			  WHEN 8 THEN '皮带线服务器通信日志' 
			  end	AS '类别',IsRetryOk 重试状态 ,RetryQty 重次次数,  CONVERT(CHAR,CreateDate,120)  AS CreateDate ,
			Simplemsg AS '简单说明',Msg '报错说描述'
			FROM        AGVErrorFlow  WHERE   CreateDate >= GETDATE() - 3
			GROUP BY TaskNo,type,IsRetryOk,RetryQty,CreateDate,SimpleMsg,Msg
			ORDER BY CreateDate, TaskNo DESC 

		--SELECT AGVErrorFlowId,TaskNo,类别,重试状态,重次次数,CreateDate,简单说明,报错说描述,id FROM @Task ORDER BY CreateDate,TaskNo DESC 
	   RETURN 0
	end	
			
			--向前台返回所有的数据时执行
			SELECT   TOP 500  *
			FROM        AGVErrorFlow ORDER BY CreateDate DESC 
			return 0
END





