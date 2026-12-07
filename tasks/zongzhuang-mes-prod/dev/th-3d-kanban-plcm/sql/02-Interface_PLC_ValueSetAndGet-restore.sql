-- =====================================================================
-- 回滚：撤销 dbo.Interface_PLC_ValueSetAndGet 的「PLC 温湿度写入插件明细表」新增段
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 做法：按新增段的唯一标记做字符串切除，再把剩下的定义原样 ALTER 回去。
--       不做 DROP + CREATE，权限与依赖关系不受影响。
-- 批次 1：先看清将被切除的内容（只读，不改库）。
-- 批次 2：执行回滚（带内容校验，标记不对就报错中止）。
-- =====================================================================
SET NOCOUNT ON;

-- ---------- 批次 1：查看将被切除的新增段 ----------
DECLARE @d     NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('dbo.Interface_PLC_ValueSetAndGet'));
DECLARE @begin NVARCHAR(100) = N'-- <<PLCM-PLUGIN-INSERT-BEGIN>>';
DECLARE @end   NVARCHAR(100) = N'-- <<PLCM-PLUGIN-INSERT-END>>';
DECLARE @s     INT = 0;
DECLARE @e     INT = 0;

IF ISNULL(@d, N'') = N''
    RAISERROR(N'取不到 dbo.Interface_PLC_ValueSetAndGet 的定义，无法回滚', 16, 1);

SET @s = CHARINDEX(@begin, @d);
SET @e = CHARINDEX(@end, @d);

IF @s = 0 OR @e = 0 OR @e <= @s
    RAISERROR(N'定位不到新增段标记（BEGIN=%d / END=%d），回滚中止；请确认发布的是本版文件', 16, 1, @s, @e);

SELECT SUBSTRING(@d, @s, @e - @s) AS WillBeRemoved;
GO

-- ---------- 批次 2：执行回滚 ----------
SET NOCOUNT ON;

DECLARE @d     NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('dbo.Interface_PLC_ValueSetAndGet'));
DECLARE @begin NVARCHAR(100) = N'-- <<PLCM-PLUGIN-INSERT-BEGIN>>';
DECLARE @end   NVARCHAR(100) = N'-- <<PLCM-PLUGIN-INSERT-END>>';
DECLARE @s     INT = 0;
DECLARE @e     INT = 0;
DECLARE @cut   NVARCHAR(MAX);
DECLARE @new   NVARCHAR(MAX);

IF ISNULL(@d, N'') = N''
    RAISERROR(N'取不到 dbo.Interface_PLC_ValueSetAndGet 的定义，无法回滚', 16, 1);

SET @s = CHARINDEX(@begin, @d);
SET @e = CHARINDEX(@end, @d);

IF @s = 0 OR @e = 0 OR @e <= @s
    RAISERROR(N'定位不到新增段标记（BEGIN=%d / END=%d），回滚中止；请确认发布的是本版文件', 16, 1, @s, @e);

SET @cut = SUBSTRING(@d, @s, @e - @s);

IF CHARINDEX(N'APIBP_PLCEnvPull', @cut) = 0
    RAISERROR(N'切除内容与新增段不符（里面没有 APIBP_PLCEnvPull），回滚中止', 16, 1);

-- 切掉标记行本身（连同 END 标记行），其余原样保留
SET @new = SUBSTRING(@d, 1, @s - 1)
         + SUBSTRING(@d, @e + LEN(@end), LEN(@d) - @e - LEN(@end) + 1);

IF CHARINDEX(N'APIBP_PLCEnvPull', @new) > 0
    RAISERROR(N'切除后仍能搜到 APIBP_PLCEnvPull，回滚中止', 16, 1);

EXEC (@new);

SELECT N'已回滚：dbo.Interface_PLC_ValueSetAndGet 恢复为发布前定义（新增段已切除）' AS RestoreResult;
GO
