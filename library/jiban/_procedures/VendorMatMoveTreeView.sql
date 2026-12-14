
-- =============================================
-- Author:		<1001942>
-- Create date: <07  2 2021  2:25PM>
-- Description:	为VendorMatMove创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorMatMoveTreeView]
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
        SELECT  VendorMatMoveId, MatMoveName, b.VendorName + ' ' + b.VendorAbbr AS VendorName,
                c.UserCodeDescription AS MoveType, CASE WHEN a.DocStatus = '00' THEN '新建'
														WHEN a.DocStatus = '10' THEN '新建'
                                                        WHEN a.DocStatus = '40' THEN '待审核'
                                                        WHEN a.DocStatus = '50' THEN '完成'
                                                   END AS DocStatus, CONVERT(VARCHAR(10), a.CreateDate) AS CreateDate
        FROM    VendorMatMove a
        LEFT JOIN dbo.Vendor b ON b.VendorId = a.VendorId
        LEFT JOIN dbo.UserCode c ON a.MoveTypeId = c.UserCodeId
        WHERE   VendorMatMoveId = @I_PKId  AND a.MoveTypeId<>'URC1000002K7'; 
        RETURN 0;
    END;

    SELECT  a.VendorMatMoveId, MAX(b.IsSAP) AS IsSAP
    INTO    #TempIQCCheckinLot
    FROM    dbo.VendorMatMove a
    LEFT JOIN dbo.IQCCheckinLot b ON b.Deliveryordername = a.MatMoveName
    GROUP BY a.VendorMatMoveId;

    IF @I_OrBitUserName = '1002714'
    BEGIN 	    
	     
	     		--向前台返回所有的数据时执行
        SELECT  DISTINCT
                a.VendorMatMoveId, MatMoveName, b.VendorName + ' ' + b.VendorAbbr AS VendorName,
                c.UserCodeDescription AS MoveType, CASE WHEN a.DocStatus = '00' THEN '新建'
														WHEN a.DocStatus = '10' THEN '新建'
                                                        WHEN a.DocStatus = '40' THEN '待审核'
                                                        WHEN a.DocStatus = '50' THEN '完成'
                                                   END AS DocStatus, CASE WHEN e.IsSAP = 1 THEN '提交SAP成功'
                                                                          WHEN e.IsSAP = 2 THEN '提交SAP错误'
                                                                     END AS 'SAP状态',
                CASE WHEN d.IsUpload = '0' THEN '未上传'
                     WHEN d.IsUpload = '1' THEN '已上传兆驰中间库'
                     WHEN d.IsUpload = '3' THEN '已上传小米'
                     WHEN d.IsUpload = '4' THEN '上传小米失败'
                     WHEN d.IsUpload = '5' THEN '重复上传'
                END AS '上传小米状态', d.UpLoadDesc AS '小米返回消息', CONVERT(VARCHAR(10), a.CreateDate, 120) AS CreateDate,
                CASE WHEN ISNULL(e.IsSAP, 0) = 2 THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(e.IsSAP, 0) = 1 THEN '[RowColor:YDZ]'
                END ColorControlId
        FROM    VendorMatMove a
        LEFT JOIN dbo.Vendor b ON b.VendorId = a.VendorId
        LEFT JOIN dbo.UserCode c ON a.MoveTypeId = c.UserCodeId
        LEFT JOIN dbo.XMStockMoveMaster d ON a.MatMoveName = d.vndoc_num
        LEFT JOIN #TempIQCCheckinLot e ON e.VendorMatMoveId = a.VendorMatMoveId
        WHERE   a.CreateDate > '2021-09-01' AND a.MoveTypeId<>'URC1000002K7';

    END; 
    ELSE
    BEGIN
         
	     
	     		--向前台返回所有的数据时执行
        SELECT  DISTINCT
                a.VendorMatMoveId, MatMoveName, b.VendorName + ' ' + b.VendorAbbr AS VendorName,
                c.UserCodeDescription AS MoveType, CASE WHEN a.DocStatus = '00' THEN '新建'
														WHEN a.DocStatus = '10' THEN '新建'
                                                        WHEN a.DocStatus = '40' THEN '待审核'
                                                        WHEN a.DocStatus = '50' THEN '完成'
                                                   END AS DocStatus, CASE WHEN e.IsSAP = 1 THEN '提交SAP成功'
                                                                          WHEN e.IsSAP = 2 THEN '提交SAP错误'
																		  WHEN e.IsSAP = 5 THEN '待提交SAP'
                                                                     END AS 'SAP状态',
                CASE WHEN d.IsUpload = '0' THEN '未上传'
                     WHEN d.IsUpload = '1' THEN '已上传兆驰中间库'
                     WHEN d.IsUpload = '3' THEN '已上传小米'
                     WHEN d.IsUpload = '4' THEN '上传小米失败'
                     WHEN d.IsUpload = '5' THEN '重复上传'
                END AS '上传小米状态', d.UpLoadDesc AS '小米返回消息', CONVERT(VARCHAR(10), a.CreateDate, 120) AS CreateDate,
                CASE WHEN ISNULL(e.IsSAP, 0) = 2 THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(e.IsSAP, 0) = 1 THEN '[RowColor:YDZ]'
                END ColorControlId
        FROM    VendorMatMove a
        LEFT JOIN dbo.Vendor b ON b.VendorId = a.VendorId
        LEFT JOIN dbo.UserCode c ON a.MoveTypeId = c.UserCodeId
        LEFT JOIN dbo.XMStockMoveMaster d ON a.MatMoveName = d.vndoc_num
        LEFT JOIN #TempIQCCheckinLot e ON e.VendorMatMoveId = a.VendorMatMoveId
        WHERE   a.CreateDate > '2021-09-01' AND [ParentUserCodeId] = 'URC1000002F5'  AND a.MoveTypeId<>'URC1000002K7'
        AND a.DocStatus <> '80'
		ORDER BY a.VendorMatMoveId DESC;
    END;
	
    DROP TABLE #TempIQCCheckinLot;

    RETURN 0;
END;













