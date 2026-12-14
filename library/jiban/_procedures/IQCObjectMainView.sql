
-- =============================================
-- Author:		<yf1002>
-- Create date: <06 26 2018  8:54AM>
-- Description:	为IQCObject创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCObjectMainView]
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
                IqcOrderid,
                Defect_C_1,
                Defect_C_2,
                Defect_Maj_1,
                Defect_Maj_2,
                Defect_Min_1,
                Defect_Min_2,
				Size_L,
				Size_H,
				Size_W,
                Value1,
                Value2,
                Value3,
				Value4,
                value5,
                Value6,
                Value7,
				Value8,
				Value9,
				Value10,
                Value11,
				Value12,
				Value13,
                Value14,                
                Value15,
                Value16,                
                value17,               
                Value18,                
                value19
			FROM        IQCObject
			where IQCObjectId=@I_PKId
			return 0

END