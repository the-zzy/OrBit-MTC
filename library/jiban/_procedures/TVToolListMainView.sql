
-- =============================================
-- Author:		<1001570>
-- Create date: <08 28 2019  9:54AM>
-- Description:	为TVToolList创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TVToolListMainView]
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
				TVToolListId,ProductName,
                ProductDescription,
				case when ToolType='0' then '钢网' when ToolType='1' then '刀模'  end as ToolType,
                case when ToolStatus='0' then '启用' when ToolStatus='1' then '停用'  end as ToolStatus
                --ModifyDate,
                --ProductId
				
				
			FROM        TVToolList
			where TVToolListId=@I_PKId
			return 0

END

