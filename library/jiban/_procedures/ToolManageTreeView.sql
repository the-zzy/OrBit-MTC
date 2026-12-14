
-- =============================================
-- Author:		<Andraw>
-- Create date: <03 28 2016  9:58AM>
-- Description:	为ToolManage创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToolManageTreeView]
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
    DECLARE @divisionid VARCHAR(12)= '';
    SELECT  @divisionid = DivisionId
    FROM    SysUser nolock
    WHERE   UserId = @I_OrBitUserId;
	--IF ISNULL(@divisionid,'') =''
	--BEGIN
 --     SET @I_ReturnMessage = 'ServerMessage:用户没定义部门，请先定义后继续'
	--  RETURN -1
	--end

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  ToolManage.ToolManageId, UserCode.UserCodeName AS ToolType, ToolManage.ToolNumber, ToolManage.ToolModel,
                Product.prdname, CASE WHEN ToolManage.ToolStatus = '1' THEN '可用'
                                      WHEN ToolManage.ToolStatus = '2' THEN '停用'
                                      WHEN ToolManage.ToolStatus = '3' THEN '报废'
                                      ELSE '未激活'
                                 END AS ToolStatus, CONVERT(CHAR, ToolManage.CreateDate, 23) AS '创建日期',
                CASE WHEN ToolManage.ToolStatus <> '1' THEN '[RowColor:X4]'
                     WHEN ISNULL(ToolManage.CanuseNumber, 0) > ISNULL(ToolManage.WarningNumber, 0) THEN '[RowColor:X7]'
                END AS ColorControlId
        FROM    ToolManage
        LEFT JOIN UserCode ON UserCode.UserCodeId = ToolManage.ToolTypeId
        LEFT JOIN Product ON Product.ProductId = ToolManage.ProductId
        LEFT JOIN dbo.Workcenter ON Workcenter.WorkcenterId = dbo.ToolManage.WorkcenterId AND Workcenter.Divisionid = @divisionid
        WHERE   ToolManageId = @I_PKId AND ToolManage.ToolTypeId NOT IN ( 'URC1000000OA' ) 
		AND ParentUserCodeId = 'URC1000000O8' AND ToolManage.DeleteFlag <> 'X'
        ORDER BY ToolManage.CreateDate DESC;

        RETURN 0;
    END;

	IF @I_OrBitUserName='SC1905'
	BEGIN
    
		        SELECT  ToolManage.ToolManageId, UserCode.UserCodeName AS ToolType, ToolManage.ToolNumber, ToolManage.ToolModel,
                Product.prdname, CASE WHEN ToolManage.ToolStatus = '1' THEN '可用'
                                      WHEN ToolManage.ToolStatus = '2' THEN '停用'
                                      WHEN ToolManage.ToolStatus = '3' THEN '报废'
                                      ELSE '未激活'
                                 END AS ToolStatus, CONVERT(CHAR, ToolManage.CreateDate, 23) AS '创建日期',
                CASE WHEN ToolManage.ToolStatus <> '1' THEN '[RowColor:X4]'
                     WHEN ISNULL(ToolManage.CanuseNumber, 0) > ISNULL(ToolManage.WarningNumber, 0) THEN '[RowColor:X7]'
                END AS ColorControlId
        FROM    ToolManage
        LEFT JOIN UserCode ON UserCode.UserCodeId = ToolManage.ToolTypeId
        LEFT JOIN Product ON Product.ProductId = ToolManage.ProductId
        LEFT JOIN dbo.Workcenter ON Workcenter.WorkcenterId = dbo.ToolManage.WorkcenterId --AND workcenter.Divisionid = @divisionid
        WHERE    UserCodeId IN ( 'URC1000000O9', 'URC1000000T8',
                                                                                    'URC1000002DU', 'URC1000000OB' ,'URC1000000OA')
	    AND toolmanage.ToolStatus <> '3'

	END
    
	
    IF @I_OrBitUserName IN ( 'SC1902', 'SC1901' )
    BEGIN
		----向前台返回所有的数据时执行
        SELECT  ToolManage.ToolManageId, UserCode.UserCodeName AS ToolType, ToolManage.ToolNumber, ToolManage.ToolModel,
                Product.prdname, CASE WHEN ToolManage.ToolStatus = '1' THEN '可用'
                                      WHEN ToolManage.ToolStatus = '2' THEN '停用'
                                      WHEN ToolManage.ToolStatus = '3' THEN '报废'
                                      ELSE '未激活'
                                 END AS ToolStatus, CONVERT(CHAR, ToolManage.CreateDate, 23) AS '创建日期',
                CASE WHEN ToolManage.ToolStatus <> '1' THEN '[RowColor:X4]'
                     WHEN ISNULL(ToolManage.CanuseNumber, 0) > ISNULL(ToolManage.WarningNumber, 0) THEN '[RowColor:X7]'
                END AS ColorControlId
        FROM    ToolManage
        LEFT JOIN UserCode ON UserCode.UserCodeId = ToolManage.ToolTypeId
        LEFT JOIN Product ON Product.ProductId = ToolManage.ProductId
        LEFT JOIN dbo.Workcenter ON Workcenter.WorkcenterId = dbo.ToolManage.WorkcenterId --AND workcenter.Divisionid = @divisionid
        WHERE   ToolManage.ToolTypeId NOT IN ( 'URC1000000OA' ) AND UserCodeId IN ( 'URC1000000O9', 'URC1000000T8',
                                                                                    'URC1000002DU', 'URC1000000OB' ,'URC1000000OC')
	    AND toolmanage.ToolStatus <> '3'
        --ORDER BY UserCodeId, ToolManage.CreateDate DESC;	

        RETURN 0;

    END;

	----向前台返回所有的数据时执行
    SELECT  ToolManage.ToolManageId, UserCode.UserCodeName AS ToolType, ToolManage.ToolNumber, ToolManage.ToolModel,
            Product.prdname, CASE WHEN ToolManage.ToolStatus = '1' THEN '可用'
                                  WHEN ToolManage.ToolStatus = '2' THEN '停用'
                                  WHEN ToolManage.ToolStatus = '3' THEN '报废'
                                  ELSE '未激活'
                             END AS ToolStatus, CONVERT(CHAR, ToolManage.CreateDate, 23) AS '创建日期',
            CASE WHEN ToolManage.ToolStatus <> '1' THEN '[RowColor:X4]'
                 WHEN ISNULL(ToolManage.CanuseNumber, 0) > ISNULL(ToolManage.WarningNumber, 0) THEN '[RowColor:X7]'
            END AS ColorControlId
    FROM    ToolManage
    LEFT JOIN UserCode ON UserCode.UserCodeId = ToolManage.ToolTypeId
    LEFT JOIN Product ON Product.ProductId = ToolManage.ProductId
    LEFT JOIN dbo.Workcenter ON Workcenter.WorkcenterId = dbo.ToolManage.WorkcenterId --AND workcenter.Divisionid = @divisionid
    WHERE   ToolManage.ToolTypeId NOT IN ( 'URC1000000OA' ) AND ParentUserCodeId = 'URC1000000O8' AND dbo.ToolManage.DeleteFlag <> 'X'
	   AND toolmanage.ToolStatus <> '3'
    --ORDER BY ToolManage.CreateDate DESC;	

    RETURN 0;

END;

