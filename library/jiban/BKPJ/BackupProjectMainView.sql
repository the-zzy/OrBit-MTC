
-- =============================================
-- Author:		<liaodm>
-- Create date: <01 15 2019  2:00PM>
-- Description:	为BackupProject创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BackupProjectMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT 
			    BackupProjectId,    
                TableName,
                TableUseDesc,
                BackupProc,
                Interval,
                ExeRow,
                IsExe,
                ExeMode,
				case ExeMode when '1' then '依Lot数据逻辑' when '2' then '依日期全部处理' when '3' then '依数据增量处理' else '不处理' end as ExeModeName,
                ExecServer,
                SysObjectId,
                LastExecDate
			FROM        BackupProject
			where BackupProjectId=@I_PKId
			return 0

END