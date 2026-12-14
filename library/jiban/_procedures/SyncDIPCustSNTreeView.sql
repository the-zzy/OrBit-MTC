
-- =============================================
-- Author:		<1001714>
-- Create date: <08 14 2020  1:49PM>
-- Description:	为DIPMacAllot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[SyncDIPCustSNTreeView]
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

	
    SELECT  UPPER(RIGHT(a.SyncGUID, 12)) AS '导入批次号', MIN(a.CreateDate) CreateDate,
            CASE WHEN ISNULL(a.SNType, 0) = 'M' THEN '研发提供'
                 ELSE '客户提供'
            END AS '号码类型 ', a.BatchQty AS '批次数量', CASE WHEN ISNULL(a.IsUse, 0) = 1 THEN '已使用'
                                                       ELSE '未使用'
                                                  END AS '是否使用',
												  soname ,
												   COUNT(a.CustSN) AS '数量', MIN(a.CustSN) AS BeginSN,
            MAX(a.CustSN) EndSN
    FROM    dbo.SyncDIPCustSN a ( NOLOCK )
    GROUP BY a.SNType, a.SyncGUID,soname, a.IsUse, a.BatchQty;

    RETURN 0;
END;


