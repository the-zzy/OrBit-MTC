

/*

EXEC dbo.FeedBackItemTreeView
    @I_ReturnMessage = N'' , -- nvarchar(max)
    @I_LanguageId = '' , -- char(1)
    @I_PlugInCommand = '' , -- varchar(5)
    @I_FiltCondition = N'' , -- nvarchar(max)
    @I_OrBitUserId = '' , -- char(12)
    @I_OrBitUserName = N'' , -- nvarchar(100)
    @I_ResourceId = '' , -- char(12)
    @I_ResourceName = N'' , -- nvarchar(100)
    @I_PKId = '' , -- char(12)
    @I_ParentPKId = 'FDBK000000W5' , -- char(12)
    @I_Parameter = N'' -- nvarchar(100)


*/


-- =============================================
-- Author:		<1001714>
-- Create date: <06 22 2021 10:34AM>
-- Description:	为FeedBackItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE   PROCEDURE [dbo].[XMUpLoadErrorTreeView]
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

	IF	EXISTS(SELECT 1 FROM TmpXMUpLoadErrorInfo WHERE createdate > DATEADD(MINUTE,-10,GETDATE()))
	BEGIN
		SELECT     XMStockMoveMasterId,
	    小米批次号,
	    报工CODE,
	    报工类型,
	    未上传,
	    小米单号,
	    小米单号行号,
	    采购单号,
	    采购订单行号,
	    兆驰单号,
	    备注1,
	    备注2,
	    备注,
	    小米返回报错信息,
	    上传失败次数
	     FROM TmpXMUpLoadErrorInfo WHERE createdate > DATEADD(MINUTE,-10,GETDATE())


	END
    ELSE
    BEGIN

	DELETE FROM TmpXMUpLoadErrorInfo

	INSERT INTO  dbo.TmpXMUpLoadErrorInfo
    SELECT  A.XMStockMoveMasterId, A.batch_id AS '小米批次号', A.busi_type AS '报工CODE', u.UserCodeDescription AS '报工类型',
            A.IsUpload AS '未上传', A.midoc_num AS '小米单号', md.midoc_row AS '小米单号行号', pd.MPOName AS '采购单号',
            pd.ItemSequence AS '采购订单行号', A.vndoc_num AS '兆驰单号', A.remark1 AS '备注1', A.remark2 AS '备注2',
            A.Remarks AS '备注', b.UpMsg AS '小米返回报错信息', A.FailNum AS '上传失败次数',GETDATE()
    FROM    [172.16.9.164].MID.dbo.XMStockMoveMaster A WITH ( NOLOCK )
    LEFT JOIN [172.16.9.164].MID.dbo.XMStockMoveDetail md WITH ( NOLOCK ) ON md.XMStockMoveMasterId = A.XMStockMoveMasterId
    LEFT JOIN [172.16.9.164].MID.dbo.XMStockMoveFlow b WITH ( NOLOCK ) ON b.batch_id = A.batch_id
    LEFT JOIN dbo.UserCode u WITH ( NOLOCK ) ON u.UserCodeName = A.busi_type AND u.ParentUserCodeId = 'URC1000002F5'
    LEFT JOIN dbo.VendorDelivery vh WITH ( NOLOCK ) ON vh.VendorDeliveryName = A.vndoc_num
    LEFT JOIN VendorDeliveryItem vd WITH ( NOLOCK ) ON vd.VendorDeliveryId = vh.VendorDeliveryId AND vd.LineSequence = md.vndoc_row
    LEFT JOIN dbo.POItem pd WITH ( NOLOCK ) ON pd.POItemId = vd.POItemId
    WHERE  LEFT(A.batch_id,1)='Y' AND   A.IsUpload = 0 AND b.CreateDate = (
                                                SELECT  MAX(c.CreateDate)
                                                FROM    [172.16.9.164].MID.dbo.XMStockMoveFlow c
                                                WHERE   c.batch_id = b.batch_id
                                              );  -- A.XMStockMoveMasterId LIKE 'XSMM%' AND


	
	SELECT DISTINCT  XMStockMoveMasterId,
	    小米批次号,
	    报工CODE,
	    报工类型,
	    未上传,
	    小米单号,
	    小米单号行号,
	    采购单号,
	    采购订单行号,
	    兆驰单号,
	    备注1,
	    备注2,
	    备注,
	    小米返回报错信息,
	    上传失败次数
	     FROM TmpXMUpLoadErrorInfo WHERE createdate > DATEADD(MINUTE,-10,GETDATE())
	END

    RETURN 0;
END;










