-- =====================================================================
-- 需求10 · 08：补 TPDD 插件（SPI10000035E）的多语言翻译行
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 现状（2026-12-10 只读核对）：
--   总装 SysPlugIn TPDD「温湿度数据查询」PluginId = SPI10000035E，
--   按插件主键查 SysText（TextModule = SPI10000035E）= **0 行** ⇒
--   客户端插件管理页底部「插件多语言翻译」区会整片空白。
--   基板同名插件 SPI100000323 有 1 行（Text1=TemperatureDeviceData / Text2=温湿度数据查询）。
--
-- 口径（dev-standard-metadata §4）：
--   TextOwner = N'[Public Text]'，TextModule = SysPlugIn.PluginId（不是插件名、不是元对象名），
--   Text1 英文 / Text2 简体 / Text3 繁体 三列都填。
--   本行按基板同名插件取值，Text3 与总装既有行风格一致（填简体同名）。
--
-- 幂等：按（TextOwner + TextModule）NOT EXISTS，重复执行不新增。
-- 取号：SysTextId 走 dbo.SysGetObjectPKId。
-- 回滚：rollback/08-tpdd-plugin-systext-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @SysTextId CHAR(12) = '';
DECLARE @Rc        INT      = 0;

IF NOT EXISTS (SELECT 1 FROM dbo.SysText
               WHERE RTRIM(TextOwner) = '[Public Text]'
                 AND RTRIM(TextModule) = 'SPI10000035E')
BEGIN
    SET @Rc = 0;
    SET @SysTextId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'SysText',
                                @PKID = @SysTextId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@SysTextId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，SysTextId=%s，脚本中止（不写入空键）', 16, 1, @Rc, @SysTextId);
        RETURN;
    END;

    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate, Protected)
    VALUES (@SysTextId, N'[Public Text]', N'SPI10000035E', N'',
            N'TemperatureDeviceData', N'温湿度数据查询', N'温湿度数据查询', GETDATE(), 0);

    PRINT N'已补：SysTextId=' + @SysTextId;
END
ELSE
    PRINT N'该插件的多语言行已存在，未重复添加';

-- 核对
SELECT RTRIM(SysTextId) AS SysTextId, RTRIM(TextOwner) AS TextOwner, RTRIM(TextModule) AS TextModule,
       RTRIM(TextControl) AS TextControl, Text1, Text2, Text3, CreateDate
FROM   dbo.SysText
WHERE  RTRIM(TextModule) = 'SPI10000035E';
