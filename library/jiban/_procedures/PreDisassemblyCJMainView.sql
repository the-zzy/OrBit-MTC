
-- =============================================
-- Author:		<1001570>
-- Create date: <07 26 2019  4:57PM>
-- Description:	为PreDisassembly创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PreDisassemblyCJMainView]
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
				PreName,
				PersonNumber,  
                PersonName,
				RemakeSOname,
				RemakeMOname,
                RemakeMOQtyRequired,
                SOName,
                RemakeQty,
				case PreStates when '0' then '1.工程创建-->2.仓库待扫描'
				when '1' then '1.工程创建-->2.仓库已扫描'
				end
				
			FROM        PreDisassemblyCJ
			where PreDisassemblyCJId=@I_PKId
			return 0

END



