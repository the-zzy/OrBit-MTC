
-- =============================================
-- Author:		<1001570>
-- Create date: <08 28 2019 12:14PM>
-- Description:	为TVToolListItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TVToolListItemMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	declare @I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数

			--SELECT     a.TVToolListItemid,a.serialnum as serialnum,a.ToolNum as ToolNum,case when a.CurrentStatus='0' then '报废' when a.CurrentStatus='1' then '维修' when a.CurrentStatus='2' then '正常' end as CurrentStatus,a.Buydate as  Buydate
			--FROM        TVToolListItem a left join TVToolList b on a.TVToolListid=b.TVToolListid
			
			SELECT     TVToolListItemid,serialnum ,ToolNum ,case when CurrentStatus='0' then '报废' when CurrentStatus='1' then '维修' when CurrentStatus='2' then '正常' end as CurrentStatus,Buydate 
			FROM        TVToolListItem 

			where TVToolListItemid=@I_PKId 

			--SELECT     
   --             CurrentStatus,
   --             Buydate,
   --             SerialNum,
   --             ToolNum
			--FROM        TVToolListItem
			--where TVToolListId=@I_PKId
			return 0

END

