
-- =============================================
-- Author:		<yf1002>
-- Create date: <11  2 2022  3:56PM>
-- Description:	为AGVTaskInstructItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVTaskInstructItemTreeView]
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
    DECLARE @Orderno VARCHAR(40)=''

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     *
			FROM        AGVTaskInstructItem
			where AGVTaskInstructItemId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
		
  if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
      IF @I_PlugInCommand ='DEDR'
	  BEGIN
        SELECT  DISTINCT  AGVTaskInstructItemId,
			CASE WHEN TaskType = 0 THEN '上储' 
			                        WHEN  TaskType = 1 THEN '下储' END 任务类型,
			c.ProductName,a.sn,a.CellName,a.Message,AGVFloor,
			 CASE  IsAGVMoveCell  WHEN 0 THEN '待处理'
			      WHEN  1 THEN '处理完成'
				  WHEN  2 THEN '处理失败'
				  WHEN  3 THEN '手动处理'
				  END AS  AGV处理结果,
			CASE WHEN IsSendAGV =0 THEN '未发送'
			     WHEN IsSendAGV =1 THEN '已发送'
				 WHEN IsSendAGV =2 THEN '发送失败'
			END AS 是否发送AGV
			 ,CONVERT(CHAR,a.CreateDate,120) Createdate,
			 boxsn =STUFF(( SELECT    '；' + CONVERT (VARCHAR, B2.SN + '/' + ISNULL(B2.Message,''))
                                      FROM      AGVTaskInstructItem b2
                                      WHERE      b2.CellName = a.CellName AND b2.AGVTaskInstructId = a.AGVTaskInstructId  
                                    FOR
                                      XML PATH('')
                                    ), 1, 1, '')

			FROM        AGVTaskInstructItem a WITH(NOLOCK)
			   INNER JOIN dbo.AGVTaskInstruct K WITH(NOLOCK) ON k.AGVTaskInstructId = a.AGVTaskInstructId
			   INNER JOIN dbo.WW_RMInventory b WITH(NOLOCK) ON b.BoxSN = a.sn 
			   LEFT JOIN productroot c WITH(NOLOCK) ON c.DefaultProductId = b.ProductId
			where a.IsAGVMoveCell <> 1 AND a.CreateDate >= GETDATE() -30
			ORDER BY a.CellName,CONVERT(CHAR,a.CreateDate,120)  DESC 

	  ---SELECT CONVERT(CHAR,GETDATE(),120)

	  END
	  ELSE IF @I_PlugInCommand='AGVM'
      BEGIN
	     SELECT @Orderno = Orderno FROM dbo.AGVDeliverMaster WHERE AGVDeliverMasterID = @I_ParentPKId
          SELECT  DISTINCT  a.AGVTaskInstructItemId,
			CASE WHEN TaskType = 0 THEN '上储' 
			                        WHEN  TaskType = 1 THEN '下储' END 任务类型,
			c.ProductName,a.sn,a.CellName,a.Message,AGVFloor,
			CASE  IsAGVMoveCell  WHEN 0 THEN '待处理'
			      WHEN  1 THEN '处理完成'
				  WHEN  2 THEN '处理失败'
				  WHEN  3 THEN '手动处理'
				  END AS  AGV处理结果,

			CASE WHEN IsSendAGV =0 THEN '未发送'
			     WHEN IsSendAGV =1 THEN '已发送'
				 WHEN IsSendAGV =2 THEN '发送失败'
			END AS 是否发送AGV
			 ,CONVERT(CHAR,a.CreateDate,120) Createdate,
			  boxsn =STUFF(( SELECT    '；' + CONVERT (VARCHAR, B2.SN + '/' + ISNULL(B2.Message,''))
                                      FROM      AGVTaskInstructItem b2
                                      WHERE      b2.CellName = a.CellName AND b2.AGVTaskInstructId = a.AGVTaskInstructId  
                                    FOR
                                      XML PATH('')
                                    ), 1, 1, '')
			FROM    dbo.AGVDeliverFlow l WITH(NOLOCK)
			  INNER JOIN   AGVTaskInstructItem a WITH(NOLOCK) ON a.sn = l.BoxSN 
			   INNER JOIN dbo.AGVTaskInstruct K WITH(NOLOCK) ON k.AGVTaskInstructId = a.AGVTaskInstructId
			   INNER JOIN dbo.WW_RMInventory b WITH(NOLOCK) ON b.BoxSN = a.sn 
			   LEFT JOIN productroot c WITH(NOLOCK) ON c.DefaultProductId = b.ProductId
			where l.OrderNo = @Orderno AND k.TaskType =1
			ORDER BY a.CellName,CONVERT(CHAR,a.CreateDate,120)  DESC 

	  end
      BEGIN
	   SELECT    a.AGVTaskInstructItemId,
			CASE WHEN k.TaskType = 0 THEN '上储' 
			                        WHEN  k.TaskType = 1 THEN '下储' END 任务类型,
			 a.CellName,  boxsn =STUFF(( SELECT    '；' + CONVERT (VARCHAR, B2.SN + '/' + ISNULL(B2.Message,''))
                                      FROM      AGVTaskInstructItem b2
                                      WHERE      b2.CellName = a.CellName AND b2.AGVTaskInstructId = a.AGVTaskInstructId  
                                    FOR
                                      XML PATH('')
                                    ), 1, 1, ''),
			 AGVFloor,
			 CASE  IsAGVMoveCell  WHEN 0 THEN '待处理'
			      WHEN  1 THEN '处理完成'
				  WHEN  2 THEN '处理失败'
				  WHEN  3 THEN '手动处理'
				  END AS  AGV处理结果
			 ,
			CASE WHEN IsSendAGV =0 THEN '未发送'
			     WHEN IsSendAGV =1 THEN '已发送'
				 WHEN IsSendAGV =2 THEN '发送失败'

			END AS 是否发送AGV,a.Message,
			 a.CreateDate,		
			
			 
			 	 
			 拆分备注 =STUFF(( SELECT DISTINCT   '；' + CONVERT (VARCHAR, BOXSN + '数量：' + CAST(t2.BoxQty AS NVARCHAR(50))
			   + '/'+CAST(t2.SplitReturnQty AS NVARCHAR(50))
			 ) 
			 FROM dbo.AGVTaskInstructItem t1  
				inner JOIN dbo.AGVDeliverFlow t2 ON t2.BoxSN = t1.sn AND t2.AGVTaskInstructItemId = t1.AGVTaskInstructItemId 
				WHERE ISNULL(t2.IsSplit,0) =1 AND t1.AGVTaskInstructId =a.AGVTaskInstructId	AND t2.BoxSN = a.sn  					
				 FOR  XML PATH('') ), 1, 1, '') 

			FROM        AGVTaskInstructItem a WITH(NOLOCK)
			   INNER JOIN dbo.AGVTaskInstruct K WITH(NOLOCK) ON k.AGVTaskInstructId = a.AGVTaskInstructId
			   INNER JOIN dbo.WW_RMInventory b WITH(NOLOCK) ON b.BoxSN = a.sn 
			   LEFT JOIN productroot c WITH(NOLOCK) ON c.DefaultProductId = b.ProductId
			where a.AGVTaskInstructId=@I_ParentPKId  
			GROUP BY a.AGVTaskInstructId, AGVTaskInstructItemId,k.TaskType, a.CellName,
			a.Message,AGVFloor,IsAGVMoveCell,IsSendAGV, a.CreateDate,a.sn
			ORDER BY AGVFloor
	  end
			return 0
	end
			
			--向前台返回所有的数据时执行
			SELECT     *
			FROM        AGVTaskInstructItem
			return 0
END




