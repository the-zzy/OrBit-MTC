-- =============================================
-- Author:		<Wang RT>
-- Create date: <2021.11.23>
-- Description:	<获取IQCCheckinlotVMM导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[IQCCheckinlotFor471TreeView]
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @VendorMatMoveId CHAR(12);

	SELECT @VendorMatMoveId = b.VendorMatMoveId
	FROM PO a
	INNER JOIN VendorMatMove b ON a.POName = b.MatMoveName
	WHERE a.POId = @I_ParentPKId;

    IF @I_PKId <> ''
    BEGIN
        SELECT  a.IQCCheckinLotId, a.PoName, a.Sequence, a.Deliveryordername, a.ProductName, a.CheckQty,
                CASE WHEN ISNULL(a.IsSAP, 0) = 5 THEN '未提交'
                     WHEN ISNULL(a.IsSAP, 0) = 0 THEN '已提交'
                     WHEN ISNULL(a.IsSAP, 0) = 1 THEN '提交成功'
                     WHEN ISNULL(a.IsSAP, 0) = 2 THEN '提交失败'
                     WHEN ISNULL(a.IsSAP, 0) = 6 THEN '单号关闭'
                     WHEN ISNULL(a.IsSAP, 0) = 7 THEN '单号关闭'
                     WHEN ISNULL(a.IsSAP, 0) = 8 THEN '已换单库入库'
                     WHEN ISNULL(a.IsSAP, 0) = 9 THEN '已检待自动入库'
                END AS '入库状态', a.Factory, a.Lgort, a.SapMesg AS 'SAP返回信息',
                CASE WHEN ISNULL(a.IsSAP, 0) IN ( 0, 6 ) THEN '[RowColor:000]'
                     WHEN ISNULL(a.IsSAP, 0) = 5 THEN '[RowColor:Y5Z]'
                     WHEN ISNULL(a.IsSAP, 0) = 2 THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(a.IsSAP, 0) = 1 THEN '[RowColor:YDZ]'
                END ColorControlId
        FROM    dbo.IQCCheckinLot a
        WHERE   IQCCheckinLotId = @I_PKId;

        RETURN 0;
    END;
			
    IF @I_ParentPKId <> ''
    BEGIN
		
        SELECT  a.IQCCheckinLotId, a.PoName, a.Sequence, a.Deliveryordername, a.ProductName, a.CheckQty,
                CASE WHEN ISNULL(a.IsSAP, 0) = 5 THEN '未提交'
                     WHEN ISNULL(a.IsSAP, 0) = 0 THEN '已提交'
                     WHEN ISNULL(a.IsSAP, 0) = 1 THEN '提交成功'
                     WHEN ISNULL(a.IsSAP, 0) = 2 THEN '提交失败'
                     WHEN ISNULL(a.IsSAP, 0) = 6 THEN '单号关闭'
                     WHEN ISNULL(a.IsSAP, 0) = 7 THEN '单号关闭'
                     WHEN ISNULL(a.IsSAP, 0) = 8 THEN '已换单库入库'
                     WHEN ISNULL(a.IsSAP, 0) = 9 THEN '已检待自动入库'
                END AS '入库状态', a.Factory, a.Lgort, a.SapMesg AS 'SAP返回信息',
                a.CreateDate,
                CASE WHEN ISNULL(a.IsSAP, 0) IN ( 0, 6 ) THEN '[RowColor:000]'
                     WHEN ISNULL(a.IsSAP, 0) = 5 THEN '[RowColor:Y5Z]'
                     WHEN ISNULL(a.IsSAP, 0) = 2 THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(a.IsSAP, 0) = 1 THEN '[RowColor:YDZ]'
                END ColorControlId
        FROM    dbo.IQCCheckinLot a
        WHERE   a.Vendordeliveryid = @VendorMatMoveId
        ORDER BY a.CreateDate

        RETURN 0;
    END;
			
    RETURN 0;
END;



