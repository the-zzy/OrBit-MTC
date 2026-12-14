-- =============================================
-- Author:<Orbit Team Andraw>
-- Create date: <2016.08.12>
-- Description:	删除TVLabel表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelTVMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  dbo.Label.LabelId, dbo.Label.LabelName, dbo.Label.LabelRevision, dbo.Label.CustomerId,
            dbo.Customer.CustomerName, dbo.Label.LabelDescription, dbo.OrderFieldSetting.OrderFieldSettingId,
            dbo.OrderFieldSetting.OrderName, dbo.Label.ModelSettingId, ModelSetting.ModelName, dbo.Label.LabelDataSource,
            UserCode.UserCodeDescription AS LabelDataSourceDesc, dbo.Label.CustomerType, dbo.Label.ModifyDate, dbo.Label.CreateDate,
            dbo.Label.LabelFile, dbo.Label.DrawingSheet, dbo.Label.LabelSQLString AS O_SQL_LabelSQLString
    FROM    dbo.Label
    LEFT OUTER JOIN dbo.Customer ON dbo.Label.CustomerId = dbo.Customer.CustomerId
    LEFT OUTER JOIN dbo.OrderFieldSetting ON dbo.Label.OrderFieldSettingId = dbo.OrderFieldSetting.OrderFieldSettingId
    LEFT JOIN ModelSetting ON ModelSetting.ModelSettingId = dbo.Label.ModelSettingId
    LEFT JOIN UserCode ON UserCode.UserCodeName = dbo.Label.LabelDataSource
    WHERE   Label.LabelId = @I_PKId AND LabelType = 'TV' --AND OrderFieldSetting.OrderType = 'TV'; --  AND OrderFieldSetting.OrderType='TV' Add by Wang AL 2019.05.05

    RETURN 0;


END;



