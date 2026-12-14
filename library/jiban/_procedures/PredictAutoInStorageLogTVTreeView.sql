
-- =============================================
-- Author:		<billy>
-- Create date: <2018.01.25>
-- Description:	自动入库创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PredictAutoInStorageLogTVTreeView]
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
	SELECT
			 Interface_MOInStorageId 
			 ,MOName
			  ,InStorageQty
			  ,iif(ExecStatus='1','成功','失败') as '执行状态'
			  ,MBLNR
			  ,Msg
			  ,convert(nvarchar,ModifyDate,120) as ModifyDate
			  ,convert(nvarchar,CreateDate,120) as CreateDate
		  FROM [dbo].[Interface_MOInStorage]  where ExecStatus<>1
		  and (CreateDate>DATEADD(Day,-30,GETDATE())) 
		  order by CreateDate desc
	--if @I_PlugInCommand='TPIG'
	--begin
	--	select InterfaceExecLogId, LogContent,CreateDate from InterfaceExecLog where ItemName='AutoInStorage' 
	--	 and (CreateDate>DATEADD(Day,-7,GETDATE())) 
	--	order by CreateDate desc
	--end

	--if @I_PlugInCommand='TPIGA'
	--begin
	--	select InterfaceExecLogId, LogContent,CreateDate from InterfaceExecLog where ItemName='AutoInStorage' 
	--	 and (CreateDate>DATEADD(Day,-7,GETDATE())) 
	--	order by CreateDate desc
	--end

	return 0
END