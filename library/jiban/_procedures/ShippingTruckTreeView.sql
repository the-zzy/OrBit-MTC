
-- =============================================
-- Author:		<1001714>
-- Create date: <09  2 2020  9:54PM>
-- Description:	为ShippingTruck创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ShippingTruckTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	IF @I_PlugInCommand = 'SHPS'
	BEGIN
	    
		SELECT b.*
		FROM dbo.ShippingScheduleTransit a
		INNER JOIN dbo.ShippingTruck b ON b.ShipSo = a.ShipSo
		WHERE a.ShippingScheduleTransitId = @I_ParentPKId
		RETURN 0

	END
			
			--向前台返回所有的数据时执行
    SELECT  ShippingTruckId, ApplyId, ApplyCom, ApplyDate, ApplyEmpNo, b.PersonName AS ApplyEmpName, ApplyDept,
            ApplyPhone, TruckNum, TruckDriver, DriverPhone, TransportCom, ShipSo, PlanComeInDate, PlanGoOutDate,
            ComeInDate, GoOutDate, a.CreateDate, a.PlanShippingDate, a.CloseDate, a.CabinetDate
    FROM    ShippingTruck a ( NOLOCK )
    LEFT JOIN dbo.PersonInfo b ( NOLOCK ) ON b.PersonNumber = a.ApplyEmpNo;


	
    RETURN 0;
END;


