
-- =============================================
-- Author:		<1001714>
-- Create date: <08 24 2021  9:58AM>
-- Description:	为XMStockMoveMaster创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[XMStockMoveMasterTreeView]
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
        SELECT  *
        FROM    XMStockMoveMaster
        WHERE   XMStockMoveMasterId = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			
			/*
			
			--	Xn-单元格背景颜色控制(可选)
		--  Yn-单元格字体颜色的控制 (可选)
		--   n-颜色编号(0-I 共计19种颜色)
		--		0全黑,1全白,2深灰,3浅灰, 4正红,5暗红,6浅红,
		--		7正黄,8深黄,9浅黄, A正蓝,B深蓝,C浅蓝,
		--		D正绿,E深绿,F浅绿, G正紫,H深紫,I浅紫
		--  Z-字体加粗控制码(可选)
			
			*/
			
			--向前台返回所有的数据时执行
    SELECT  XMStockMoveMasterId, batch_id AS batchNo, b.UserCodeDescription, CASE WHEN a.IsUpload = '0' THEN '未上传'
                                                                                  WHEN a.IsUpload = '1' THEN '上传中'
                                                                                  WHEN a.IsUpload = '3' THEN '已上传'
                                                                                  WHEN a.IsUpload = '4' THEN '传失败'
                                                                                  WHEN a.IsUpload = '5' THEN '重复传'
                                                                                  WHEN a.IsUpload = '9' THEN '取消'
                                                                             END AS '状态',
            CASE WHEN a.IsUpload = '0' THEN '[RowColor:Y0Z]'
                 WHEN a.IsUpload = '1' THEN '[RowColor:Y2Z]'
                 WHEN a.IsUpload = '3' THEN '[RowColor:YDZ]'
                 WHEN a.IsUpload = '4' THEN '[RowColor:Y4Z]'
                 WHEN a.IsUpload = '5' THEN '[RowColor:Y9Z]'
            END AS ColorControlId, midoc_num, vndoc_num, a.UpLoadDesc, a.UpLoadDate, a.CreateDate
    FROM    XMStockMoveMaster a
    LEFT JOIN dbo.UserCode b ON b.UserCodeName = a.busi_type
	ORDER BY a.XMStockMoveMasterId DESC;
    RETURN 0;
END;








