
-- =============================================
-- Author:		<Billy>
-- Create date: <2019.03.02>
-- Description:	为BinKeyManager创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BinKeyManagerMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT    BinKeyId, KeyName,
			   KeyDesc=case  when KeyName='KEYMASTER' then 'KeyMaster KEY' 
							when KeyName='WIDEVINE' then 'WideVine KEY'
							when KeyName='CIKEY' then 'CI+ KEY'
							when KeyName='HDCP22' then 'HDCP2.2 KEY'
							when KeyName='Playready KEY' then 'PLAYREAD'
							when KeyName='NETFLIX KEY' then 'NETFLIX' end ,
	          Region,Device,Product,Brand,
	          Manufacturer,Model,KeyFileName,
			  case IsUse when 0 then '未使用' when 1 then '已使用' when 2 then '占用中' end as IsUse,
			  UseOperator,UseDateTime,LotSN,
			  IsCancel,Operator,CreateDate
	FROM        BinKey
	where BinKeyId=@I_PKId
	return 0

END