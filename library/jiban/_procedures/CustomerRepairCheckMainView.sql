-- =============================================
-- Author:		<Zheng Weibin>
-- Create date: <2023.1.30>
-- Description:	<获取CustomerRepairCheck的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[CustomerRepairCheckMainView] @I_PKId CHAR(12) = ''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	---查看表中是否有IsCheck CheckRate字段，没有则插入
 --   IF NOT EXISTS ( SELECT  1
 --                   FROM    sysobjects T1
 --                   INNER JOIN syscolumns T2 ON T1.id = T2.id
 --                   WHERE   T1.name = 'Customer' AND T2.name = 'IsCheck' AND T2.name = 'CheckRate' )
 --   BEGIN 
	---- 新增两个字段 
 --       ALTER TABLE dbo.Customer ADD IsCheck BIT DEFAULT 'FALSE'; 
 --       ALTER TABLE dbo.Customer ADD CheckRate CHAR(10);
 --   END;


    SELECT  Customer.CustomerId, Customer.CustomerName, Customer.CustomerAbbr, Customer.CustomerDescription,
            Customer.IsCheck, Customer.CheckRate
    FROM    Customer
    WHERE   ( Customer.CustomerId = @I_PKId );
END;


