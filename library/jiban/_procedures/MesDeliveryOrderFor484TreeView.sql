
-- =============================================
-- Author:		<LZH>
-- Create date: <2023.06.19>
-- Description:	为DeliveryOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MesDeliveryOrderFor484TreeView]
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
    DECLARE @currdate DATETIME= NULL;
   
    IF @I_PlugInCommand = 'DLCQ'
    BEGIN      
        SELECT DeliveryOrderId, MESDOName, DeliveryOrderName AS 'SAP交货单号', 
        	CASE DeliveryOrderStatus
                                           WHEN '00' THEN '新建'
                                           WHEN '10' THEN '已启动'
                                           WHEN '20' THEN '已确认'
                                           WHEN '30' THEN '交货单已创建'
                                           WHEN '31' THEN '交货单过账失败'
                                           WHEN '40' THEN '交货单已过账'
                                           WHEN '50' THEN '入库完成'
                                           WHEN '70' THEN '已废弃'
                                         END AS MESStatus, Createdate,
             CASE DeliveryOrderStatus
                  WHEN '20' THEN '[RowColor:Y3Z]'
                  WHEN '30' THEN '[RowColor:YAZ]'
                  WHEN '31' THEN '[RowColor:Y4Z]'
                  WHEN '50' THEN '[RowColor:YDZ]'
                END as ColorControlId                          
        FROM DeliveryOrder
        WHERE   LEFT(MESDOName, 2) = 'XP' 
        AND Createdate > DATEADD(DAY, -365, GETDATE())
    	ORDER BY Createdate DESC;

    END;
   
    RETURN 0;
END;







