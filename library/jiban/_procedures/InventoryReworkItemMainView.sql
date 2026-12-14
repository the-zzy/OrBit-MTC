

-- =============================================
-- Author:		<phoenix>
-- Create date: <03 23 2017 11:50PM>
-- Description:	为InventoryReworkItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[InventoryReworkItemMainView]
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
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView


			SELECT 
				 a.InventoryReworkitemId,    
				 a.PalletSN,								 
				  a.BoxSN,
				  a.LotSN, 
                Operator,
				 --case when a.ReworkState='1' then '已处理' when a.ReworkState='2' then '更换条码' else '未处理' end '状态',
                convert(nvarchar(20),a.CreateDate,120) as CreateDate                      
			FROM        InventoryReworkItem a
			where InventoryReworkItemId=@I_PKId
			return 0

END
