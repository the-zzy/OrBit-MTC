
-- =============================================
-- Author:		<1003153>
-- Create date: <12 11 2025  3:59PM>
-- Description:	为TemperatureDeviceData创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[TemperatureDeviceDataItemMainView]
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
                sn,
                deviceName,
                status,
                deviceTypes,
                electricity,
                temperature,
                humidity,
                formaldehyde,
                tvoc,
                pm25,
                pm10,
                pm100,
                carbonDioxide,
                ammonia,
                light,
                pressure,
                ph,
                do1,
                do2,
                warning,
                di1,
                di2,
                CONVERT(NVARCHAR(20),RecordDate,120) RecordDate,
                CreateTime
			FROM        TemperatureDeviceData
			where TemperatureDeviceDataID=@I_PKId
			return 0

END