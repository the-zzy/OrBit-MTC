
-- =============================================
-- Author:		<1001714>
-- Create date: <08 25 2021  9:07PM>
-- Description:	为CustBOMItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[CustBOMItemMainView]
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
                CustBOMId,
                ItemSequence,
                ProductId,
                QtyRequired,
                QtyPack,
                IsIgnore,
                KDProcess,
                ModifyDate,
                LTEXT,
                IsExpandItem,
                CustomerNumber,
                ModuleName,
                EnglishDescription,
                FieldsA,
                FieldsB,
                SingleWeight,
                SpecificationId,
                ReplaceGroup,
                ReplaceChar,
                IsAllowReplace,
                IsMESTxn
			FROM        CustBOMItem
			where CustBOMItemId=@I_PKId
			return 0

END