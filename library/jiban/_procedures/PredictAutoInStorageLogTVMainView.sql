
-- =============================================
-- Author:		<billy>
-- Create date: <2018.01.25>
-- Description:	自动入库创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PredictAutoInStorageLogTVMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	--declare @StorageQty decimal(18,4)=0,
	--@SumStorageQty decimal(18,4)=0,
	--@Soname nvarchar(50)=''

	--select @Soname=SOName from  PredictInStorage where PredictInStorageId=@I_PKId
	--select @SumStorageQty=sum(isnull(PredictInStorageQty,0)) from PredictInStorageItemPalletSN where SOName=@Soname
	
    SELECT  InterfaceExecLogId, LogContent, CreateDate
    FROM    InterfaceExecLog
    WHERE   ItemName = 'AutoInStorage' AND InterfaceExecLogId = @I_PKId;

    RETURN 0;

END;
