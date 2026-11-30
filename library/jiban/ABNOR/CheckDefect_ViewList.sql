-- =============================================
-- Author:		<>
-- Create date: <2020.03.05>
-- Description:	<为元字段获取检验结果>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[CheckDefect_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	IF ISNULL(@QueryParameter,'') IN ('外观','目检')
	BEGIN 
		SELECT '' AS CheckDefect
		UNION all
		SELECT '少件' AS CheckDefect
		UNION ALL
		SELECT '反向' AS CheckDefect
		UNION ALL
		SELECT '错料' AS CheckDefect
		UNION ALL 
		SELECT '浮高' AS CheckDefect
		UNION ALL
		SELECT '撞件' AS CheckDefect
		UNION ALL
		SELECT '连锡' AS CheckDefect
		UNION ALL
		SELECT '飞脚' AS CheckDefect
		UNION ALL
		SELECT '异物' AS CheckDefect
		UNION ALL
		SELECT '点胶不良' AS CheckDefect
		UNION ALL
		SELECT '焊接不良' AS CheckDefect
		UNION ALL
		SELECT '漏工序' AS CheckDefect
		UNION ALL
		SELECT '外观不良' AS CheckDefect
	END 

	-- 不连网/不通电/不响铃/漏导老化/漏写值

	IF ISNULL(@QueryParameter,'')='功能'
	BEGIN 
		SELECT '' AS CheckDefect
		UNION ALL
		SELECT '不连网' AS CheckDefect
		UNION ALL
		SELECT '不通电' AS CheckDefect
		UNION ALL
		SELECT '不响铃' AS CheckDefect
		UNION ALL
		SELECT '漏导老化' AS CheckDefect
		UNION ALL
		SELECT '漏写值' AS CheckDefect
		UNION ALL
		SELECT '不开机' AS CheckDefect
		UNION ALL
		SELECT '不收台' AS CheckDefect
		UNION ALL
		SELECT '不读USB' AS CheckDefect
		UNION ALL
		SELECT '无ID' AS CheckDefect
		UNION ALL
		SELECT '不读卡' AS CheckDefect
		UNION ALL
		SELECT '版本错' AS CheckDefect
		UNION ALL
		SELECT '漏校准' AS CheckDefect
		UNION ALL
		SELECT '测试不良' AS CheckDefect
		UNION ALL
		SELECT '混板' AS CheckDefect
	END 
END;
