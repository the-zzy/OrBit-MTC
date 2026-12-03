-- 需求5：套模、工装数量自动补充及申请
-- 过程：ToolingToolType_ViewList —— 工装类型值列表（供下拉选工具类型）
-- 目标库：基板 MES 正式 jiban-mes-prod
-- 数据源：dbo.UserCode（UserCodeId = URC100000xxxx，UserCodeName = 中文名）
--         取值范围 = ToolManage 台账里实际在用的 ToolTypeId（自动跟随，不用手维护清单）
-- 已知中文名：URC1000002B8=套模 / URC1000002B9=测试工装 / URC1000002BI=WIFI测试工装
--             URC1000002BB=分板工装 / URC1000002BH、URC1000002BA、URC1000002BJ 等

IF OBJECT_ID(N'dbo.ToolingToolType_ViewList', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.ToolingToolType_ViewList AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[ToolingToolType_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

    SELECT DISTINCT
           u.UserCodeId   AS ToolTypeId,
           u.UserCodeName AS ToolType
    FROM dbo.UserCode u WITH(NOLOCK)
    INNER JOIN (
        SELECT DISTINCT CONVERT(VARCHAR(12), ToolTypeId) AS ToolTypeId
        FROM dbo.ToolManage WITH(NOLOCK)
        WHERE LTRIM(ISNULL(ToolTypeId, N'')) <> N''
    ) t ON t.ToolTypeId = u.UserCodeId
    ORDER BY u.UserCodeName;

    RETURN 0;
END;
GO

-- 自检：上线后单独执行 SELECT RTRIM(ToolTypeId), RTRIM(ToolType) FROM dbo.ToolingToolType_ViewList(N'');
-- ⚠️ 同一批次内不能创建后立刻调用本过程（编译期对象尚不存在），自检要分开跑。
