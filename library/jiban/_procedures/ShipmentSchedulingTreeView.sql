
-- =============================================
-- Author:		<1001942>
-- Create date: <10 27 2020  9:19PM>
-- Description:	为ShipmentScheduling创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ShipmentSchedulingTreeView]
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

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  ShipmentSchedulingId, CONVERT(VARCHAR(10),AppointmentDate,120) AS CreateDate, ShipmentName, BookingNote, SOName, TrailerCompany, ContainerType, Qty
        FROM    ShipmentScheduling
        WHERE   ShipmentSchedulingId = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.ShipmentScheduling INNER JOIN
			--			dbo.WorkflowStep ON dbo.ShipmentScheduling.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ShipmentScheduling.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.ShipmentScheduling INNER JOIN
			--			  dbo.WorkflowStep ON dbo.ShipmentScheduling.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ShipmentScheduling.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
	--向前台返回所有的数据时执行
    SELECT  ShipmentSchedulingId, CONVERT(VARCHAR(10),a.AppointmentDate,120) AS CreateDate, a.ShipmentName, a.BookingNote, b.Container AS '货柜号', SOName, 
			CASE WHEN c.ShippingPortQueueId IS NULL AND DATEDIFF(MINUTE,a.AppointmentDate,GETDATE()) > 1 THEN '迟到'
				 WHEN c.ShippingPortQueueId IS NULL THEN '未到场' 
				 WHEN ISNULL(c.GoOutPort,'') <> '' THEN '已离场'
				 WHEN DATEDIFF(MINUTE,c.ComeInPort,GETDATE()) >= 300 THEN '超时' 
				 WHEN c.WaitQueue > 0 AND DATEDIFF(MINUTE,c.CreateDate,GETDATE()) >= 300 AND ISNULL(c.ComeInPort,'') = '' THEN '排队超时'
				 WHEN c.WaitQueue > 0 THEN '排队中'
				 WHEN c.WorkQueue > 0 THEN '作业中' END AS '状态',
			TrailerCompany, ContainerType, Qty,
			CASE WHEN ISNULL(c.CloseDate,'') <> '' THEN '[状态:XDY0Z]'
				 WHEN DATEDIFF(MINUTE,c.ComeInPort,GETDATE()) >= 300 OR (c.ShippingPortQueueId IS NULL AND DATEDIFF(MINUTE,a.AppointmentDate,GETDATE()) > 1) THEN '[状态:X4Y0Z]'
				 ELSE '[状态:X7Y0Z]'
			END AS ColorControlId
    FROM    ShipmentScheduling a
	LEFT JOIN dbo.ShippingPortQueue c ON a.ShipmentName = c.ShipmentName
	LEFT JOIN dbo.ShippingTruck b ON b.ShippingTruckId = c.ShippingTruckId
	ORDER BY a.CreateDate DESC ,ShipmentName 

    RETURN 0;

END;













