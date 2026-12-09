
-- =============================================
-- Author:		<Wang RT>
-- Create date: <2020.7.10>
-- Description:	成品重量采集显示导出
-- =============================================
CREATE PROCEDURE [dbo].[Txn_SuppliedMaterialsWeighOutputExcel]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,      --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @DateFrom DATETIME = NULL,
	@DateTo DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	IF ISNULL(@DateFrom,'') = '' OR ISNULL(@DateTo,'') = ''
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:开始日期和结束日期不能为空！'
		RETURN -1;
	END

	SELECT	CONVERT(VARCHAR(10),a.CreateDate,120) AS 日期,
			a.VendorName AS 供应商,
			a.CountNumber AS 称重次数,
			b.prdname AS 料号,
			b.ProductDescription AS 规格,
			a.StandardWeight AS 标准重量,
			a.MaxWeight AS 重量上限,
			a.MinWeight AS 重量下限,
			a.ActualWeight AS 实际称重,
			a.AvgWeight AS 平均重量,
			a.Result AS 称重结果,
			a.Operator AS 操作员
	FROM dbo.SuppliedMaterialsWeight a
	LEFT JOIN dbo.Product b ON a.ProductId = b.ProductId
	WHERE a.CreateDate > @DateFrom AND a.CreateDate < @DateTo + 1
	ORDER BY a.CreateDate ASC
    
	RETURN 0;

END;




