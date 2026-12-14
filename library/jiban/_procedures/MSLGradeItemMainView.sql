
-- =============================================
-- Author:		<ldm>
-- Create date: <09  7 2017  9:48AM>
-- Description:	为MSLGradeItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MSLGradeItemMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

			SELECT   
					MSLGradeItem.MSLGradeItemId,
					MSLGradeItem.MSLGradeId,
					MSLGradeItem.ProductId,
					ProductRoot.ProductName,
					Product.ProductDescription
			FROM  MSLGradeItem
			inner join Product  on Product.ProductId=MSLGradeItem.ProductId
			inner join ProductRoot  on ProductRoot.ProductRootId=Product.ProductRootId
			where MSLGradeItem.MSLGradeItemId=@I_PKId

			return 0

END