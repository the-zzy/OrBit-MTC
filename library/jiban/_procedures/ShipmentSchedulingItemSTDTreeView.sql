
-- =============================================
-- Author:		<1001714>
-- Create date: <09  3 2020  8:16AM>
-- Description:	为ShippingPortQueue创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[ShipmentSchedulingItemSTDTreeView]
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
	
	SELECT c.PortName,c.ShippingTruckId,c.TruckNum,c.Container AS 货柜号,c.ComeInPort,c.CloseDate,c.GoOutPort,c.CTimeOutRemark AS 封柜超时备注,c.LTimeOutRemark AS 打单超时备注
	FROM ShipmentScheduling a
	INNER JOIN dbo.ShippingPortQueue c ON c.ShipmentName = a.ShipmentName
	WHERE a.ShipmentSchedulingId = @I_ParentPKId


    RETURN 0;
END;
















