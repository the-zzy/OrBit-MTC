-- =====================================================================
-- =====================================================================
-- 总装移远（quectel）温湿度：命中 productKey 记忆（每台记住上次命中的 key）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.APIBP_QuectelEnvPull（配套：dbo.TemperatureDevice 新增列 ProductKey）
--
-- 背景：多 productKey 之后，挂在第二个 key（p11wi3）下的设备每轮都要先试一次注定失败的
--   p11zM5；设备接入后 key 基本不变，没必要每轮重试。
--
-- 改动：
--   1) 台账 dbo.TemperatureDevice 加列 ProductKey VARCHAR(30) NULL（只给本过程读写，不上台账页面）
--   2) 逐台取数前先读台账记忆的 key：记着就只试它；没记着按 [TH Monitor QuecProductKeys] 清单顺序试
--   3) 记忆的 key 取不到数时，仍按清单试其余 key；命中后回写台账（首次命中 / 记忆过期都会更新）
--   其余（参数签名、返回码、token、窗口、幂等落库、告警状态链、回执）一行不动。
--
-- ⚠️ 发布顺序：先加列（01），再改过程（02）；回滚顺序相反。
-- 回滚：tasks/zongzhuang-mes-prod/dev/quectel-key-memory/rollback/
-- =====================================================================
-- =====================================================================
-- 总装移远（quectel）温湿度：支持多 productKey（同一兆驰账号下的多条产品线）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.APIBP_QuectelEnvPull
--
-- 背景：2026-12-14 新增设备 5CBA754DFCB6 挂在 p11wi3（HD-9W）产品节点下，
--   而过程把 productKey 钉死在 [TH Monitor QuecProductKey] = p11zM5（HD-9W兆驰）；
--   实测 p11zM5 + 该 deviceKey 命中 0 台、p11wi3 命中 1 台 ⇒ 登记台账也拉不到数。
--
-- 改动（最小兼容）：
--   1) 新增 SysParameter [TH Monitor QuecProductKeys]：逗号分隔的允许清单（按顺序试）
--   2) 每台设备按清单逐个 productKey 取数，上游 code=200 即止；全部取不到才报错
--   3) 清单没配或为空 ⇒ 回落到原单键 [TH Monitor QuecProductKey]，现网行为与报错文案不变
--   入参 @I_ProductKey 依旧拒绝：productKey 只从 SysParameter 取，防跨客户串户
--
-- 配套数据：[TH Monitor QuecProductKeys] = p11zM5,p11wi3（见任务 deploy.sql）
-- 回滚：rollback/APIBP_QuectelEnvPull.multiproductkey.rollback.sql
-- =====================================================================
-- 总装移远（quectel）温湿度：标准值改取设备设定，不再写死
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.APIBP_QuectelEnvPull
--
-- 背景：过程落库时把 StdTemperature / StdHumidity 写死成 '18-28℃' / '40-70%'，
--   而设备（移远 App）每一帧都上报自己设的上下限 —— 2026-12-11 实测 dmData：
--     id=8 温度上限 25 / id=9 温度下限 19 / id=10 湿度上限 75 / id=11 湿度下限 45
--   （与设备 App 配置逐项对上）。写死值与设备设定不一致 ⇒ 看板预警判定和
--   设备自己的告警对不上（如「光学模切车间」湿度 71~73% 被判预警，设备上限是 75）。
--
-- 改动（现网正文 26579 基础上，三处）：
--   1) @Src 表加 4 列：TempHi / TempLo / HumHi / HumLo
--   2) 帧解析多取 id=8/9/10/11（与现有 id=1/2/13/15 同写法）
--   3) 落库时拼标准值：'下限-上限℃' / '下限-上限%'；
--      设备没报上下限（或数值非法）时回落到原来的 '18-28℃' / '40-70%'，看板行为不变
--      下限 < 0 时分隔符用 '~'（看板解析先找 '~' 再找 '-'，负值才不会切错）
--
-- 其余逻辑、参数签名、返回码、告警状态链（6.5 段）一律不动。
-- 回滚：rollback/APIBP_QuectelEnvPull.std-from-device.rollback.sql（= 现网原文改 ALTER）
-- =====================================================================
CREATE PROCEDURE dbo.APIBP_QuectelEnvPull
    @I_ProductKey         VARCHAR(30)   = N'',     -- ⛔ 兼容占位，不可用：传非空值直接拒绝（见下 1.1）
    @I_DeviceKey          VARCHAR(60)   = N'',     -- 指定单台；空 = 遍历登记表内启用设备（越界值会被台账过滤掉）
    @I_PageSize           NVARCHAR(20)  = N'',     -- 不传取 SysParameter；用 NVARCHAR 收，避免平台传空串触发转换异常
    @I_ReturnMessage      NVARCHAR(MAX) = N'' OUTPUT,
    @I_ExceptionFieldName NVARCHAR(200) = N'' OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    DECLARE @Pk         VARCHAR(30)   = N'';     -- 只从 SysParameter 取，⛔ 不接受入参覆盖
    DECLARE @KeyList    NVARCHAR(400) = N'';     -- 多产品线清单（逗号分隔），同样只从 SysParameter 取
    DECLARE @Keys       TABLE (seq INT IDENTITY(1,1) PRIMARY KEY, Pk VARCHAR(30));
    DECLARE @k          INT           = 1;
    DECLARE @kn         INT           = 0;
    DECLARE @UpOk       BIT           = 0;
    DECLARE @UpMsg      NVARCHAR(400) = N'';
    DECLARE @Try        TABLE (seq INT PRIMARY KEY, Pk VARCHAR(30));  -- 本台要试的 key（记忆优先）；seq 显式写入，不用 IDENTITY
    DECLARE @RemPk      VARCHAR(30)   = '';     -- 台账里记住的命中 key（空 = 没记过）
    DECLARE @OnlyDev    VARCHAR(60)   = LTRIM(RTRIM(ISNULL(@I_DeviceKey, N'')));
    DECLARE @Ps         INT           = ISNULL(TRY_CONVERT(INT, NULLIF(LTRIM(RTRIM(@I_PageSize)), N'')), 0);
    DECLARE @WindowMin  INT           = 1440;
    DECLARE @TokenUrl   NVARCHAR(300) = N'';
    DECLARE @HistoryUrl NVARCHAR(300) = N'';
    DECLARE @LoginUrl   NVARCHAR(300) = N'';
    DECLARE @Ak         NVARCHAR(200) = N'';
    DECLARE @As         NVARCHAR(200) = N'';
    DECLARE @GwUser     NVARCHAR(100) = N'';
    DECLARE @GwPass     NVARCHAR(100) = N'';
    DECLARE @IdTok      NVARCHAR(400) = N'';   -- 网关 identitytoken
    DECLARE @QToken     NVARCHAR(400) = N'';   -- 移远 access_token
    DECLARE @LoginRes   NVARCHAR(MAX) = N'';
    DECLARE @LoginBody  NVARCHAR(MAX) = N'';
    DECLARE @TokenRes   NVARCHAR(MAX) = N'';
    DECLARE @Raw        NVARCHAR(500) = N'';
    DECLARE @Enc        NVARCHAR(600) = N'';
    DECLARE @Pwd        VARCHAR(64)   = '';
    DECLARE @Resp       NVARCHAR(MAX) = N'';
    DECLARE @Inner      NVARCHAR(MAX) = N'';
    DECLARE @Arr        NVARCHAR(MAX) = N'';
    DECLARE @State      BIT, @Errcode INT, @Msg NVARCHAR(400), @UpCode INT;
    DECLARE @DevKey     VARCHAR(60), @DevName NVARCHAR(100), @DevSn CHAR(12);
    DECLARE @i          INT = 1, @n INT = 0;
    DECLARE @Parsed     INT = 0, @Added INT = 0, @Dup INT = 0, @Invalid INT = 0;
    DECLARE @BeginTime  DATETIME, @EndTime DATETIME = GETDATE();
    DECLARE @Src TABLE (
        RowNo       INT IDENTITY(1,1) PRIMARY KEY,
        SN          CHAR(12)      NOT NULL,
        DeviceName  NVARCHAR(100) NOT NULL DEFAULT N'',
        ProductKey  VARCHAR(30)   NOT NULL DEFAULT '',
        DeviceKey   VARCHAR(60)   NOT NULL DEFAULT '',
        Temperature NVARCHAR(20)  NULL,
        Humidity    NVARCHAR(20)  NULL,
        -- 怀兴原始告警值（物模型 id=13 / id=15）：0 上限报警 / 1 下限报警 / 2 无告警
        TempAlarm   VARCHAR(5)    NULL,
        HumAlarm    VARCHAR(5)    NULL,
        -- 设备端自设的上下限（物模型 id=8 温度上限 / id=9 温度下限 /
        -- id=10 湿度上限 / id=11 湿度下限）：设备每帧都带，改成取这里而不是写死
        TempHi      NVARCHAR(20)  NULL,
        TempLo      NVARCHAR(20)  NULL,
        HumHi       NVARCHAR(20)  NULL,
        HumLo       NVARCHAR(20)  NULL,
        RecordDate  DATETIME      NULL
    );
    DECLARE @Dev TABLE (seq INT IDENTITY(1,1), DeviceKey VARCHAR(60), DeviceName NVARCHAR(100), SN CHAR(12));
    BEGIN TRY
        SET @I_ReturnMessage      = N'';
        SET @I_ExceptionFieldName = N'';
        /* ---------- 1. 读配置 ---------- */
        SELECT TOP 1 @TokenUrl = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
        FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor QuecGatewayUrl]';
        IF ISNULL(@TokenUrl, N'') = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:缺少 [TH Monitor QuecGatewayUrl]（网关取 token 地址）';
            SET @I_ExceptionFieldName = N'[TH Monitor QuecGatewayUrl]';
            RETURN -1;
        END
        IF @TokenUrl NOT LIKE N'%quectel/token'
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:[TH Monitor QuecGatewayUrl] 必须以 /quectel/token 结尾，当前值 ' + @TokenUrl;
            SET @I_ExceptionFieldName = N'[TH Monitor QuecGatewayUrl]';
            RETURN -1;
        END
        SET @HistoryUrl = REPLACE(@TokenUrl, N'/quectel/token', N'/quectel/history');
        SET @LoginUrl   = LEFT(@TokenUrl, CHARINDEX(N'/api/', @TokenUrl) - 1) + N'/api/rest/core/auth/login';
        SELECT TOP 1 @Ak = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
        FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor QuecAccessKey]';
        SELECT TOP 1 @As = LTRIM(RTRIM(ISNULL(NULLIF(ParameterValue, N''), ParameterValueEx)))
        FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor QuecAccessSecret]';
        IF ISNULL(@Ak, N'') = N'' OR ISNULL(@As, N'') = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:缺少移远凭据 [TH Monitor QuecAccessKey] / [TH Monitor QuecAccessSecret]';
            SET @I_ExceptionFieldName = N'[TH Monitor QuecAccessKey]';
            RETURN -1;
        END
        /* ---------- 1.1 productKey 防串户（2026-11-04 加）----------
           AK 是服务商级凭证（2026-11-04 实测仍可见 79 个产品，跨兆驰/领航/隆基/讯飞…多家客户）。
           productKey 是唯一的数据隔离手段 ⇒ 必须钉死在 SysParameter。
           ⛔ 不许通过入参传 productKey：一传就等于把别家客户设备库的读权限开口子。 */
        IF ISNULL(LTRIM(RTRIM(ISNULL(@I_ProductKey, N''))), N'') <> N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:不接受 @I_ProductKey 入参（productKey 钉死在 [TH Monitor QuecProductKey]，防数据串户）';
            SET @I_ExceptionFieldName = N'[TH Monitor QuecProductKey]';
            RETURN -1;
        END
        IF @Pk = N''
        BEGIN
            SELECT TOP 1 @Pk = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
            FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor QuecProductKey]';
        END
        /* ---------- 1.2 多产品线（2026-12-14 加）----------
           同一兆驰账号下设备可能挂在不同产品节点（p11zM5 HD-9W兆驰 / p11wi3 HD-9W …），
           productKey 仍只从 SysParameter 取，⛔ 不接受入参（防跨客户串户）。
           [TH Monitor QuecProductKeys] = 逗号分隔的允许清单，逐台按顺序试；
           该键没配或为空 ⇒ 回落到单键 [TH Monitor QuecProductKey]，现网行为不变。 */
        SELECT TOP 1 @KeyList = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
        FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor QuecProductKeys]';
        IF ISNULL(@KeyList, N'') = N''
            INSERT INTO @Keys (Pk) VALUES (@Pk);
        ELSE
            INSERT INTO @Keys (Pk)
            SELECT LTRIM(RTRIM(value))
            FROM STRING_SPLIT(@KeyList, N',')
            WHERE LTRIM(RTRIM(value)) <> N''
            ORDER BY CHARINDEX(value, @KeyList);
        SELECT @kn = COUNT(*) FROM @Keys;
        IF @kn = 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:[TH Monitor QuecProductKeys] 没有有效 productKey';
            SET @I_ExceptionFieldName = N'[TH Monitor QuecProductKeys]';
            RETURN -1;
        END
        IF ISNULL(@Pk, N'') = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:缺少 [TH Monitor QuecProductKey]';
            SET @I_ExceptionFieldName = N'[TH Monitor QuecProductKey]';
            RETURN -1;
        END
        IF @Ps <= 0
        BEGIN
            SELECT TOP 1 @Ps = ISNULL(TRY_CONVERT(INT, LTRIM(RTRIM(ISNULL(NULLIF(ParameterValue, N''), ParameterValueEx)))), 0)
            FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor QuecPageSize]';
        END
        IF @Ps <= 0 SET @Ps = 200;
        SELECT TOP 1 @WindowMin = ISNULL(TRY_CONVERT(INT, LTRIM(RTRIM(ISNULL(NULLIF(ParameterValue, N''), ParameterValueEx)))), 0)
        FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor QuecWindowMinutes]';
        IF @WindowMin <= 0 SET @WindowMin = 1440;
        SET @BeginTime = DATEADD(MINUTE, -@WindowMin, @EndTime);
        SELECT TOP 1 @GwUser = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
        FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor Gateway User]';
        SELECT TOP 1 @GwPass = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
        FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor Gateway Pass]';
        IF ISNULL(@GwUser, N'') = N'' OR ISNULL(@GwPass, N'') = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:缺少网关账号 [TH Monitor Gateway User] / [TH Monitor Gateway Pass]';
            SET @I_ExceptionFieldName = N'[TH Monitor Gateway User]';
            RETURN -1;
        END
        /* ---------- 2. 网关 identitytoken（90 分钟内复用，与易维联共用同一键）---------- */
        SELECT TOP 1 @IdTok = ISNULL(ParameterValueEx, N'')
        FROM dbo.SysParameter WITH (NOLOCK)
        WHERE ParameterName = N'[TH Monitor ApiToken]'
          AND ModifyDate > DATEADD(MINUTE, -90, GETDATE());
        IF ISNULL(@IdTok, N'') = N''
        BEGIN
            SET @LoginBody = N'{"userName":"' + @GwUser + N'","password":"' + @GwPass + N'"}';
            SELECT @LoginRes = dbo.MESCallHelperHttp_ExecRequest(@LoginUrl, @LoginBody, N'', N'POST');
            IF ISNULL(@LoginRes, N'') <> N'' AND ISJSON(@LoginRes) = 1
                SELECT TOP 1 @IdTok = [value] FROM OPENJSON(@LoginRes) WHERE [key] = N'identitytoken';
            IF ISNULL(@IdTok, N'') = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:获取网关 identitytoken 失败：' + LEFT(ISNULL(@LoginRes, N'空返回'), 200);
                SET @I_ExceptionFieldName = N'[TH Monitor Gateway User]';
                RETURN -1;
            END
            UPDATE dbo.SysParameter
            SET ParameterValueEx = LEFT(@IdTok, 400), ModifyDate = GETDATE()
            WHERE ParameterName = N'[TH Monitor ApiToken]';
        END
        /* ---------- 3. 移远 access_token（缓存 60 分钟）----------
           2026-11-05：SysParameter.ParameterValueEx 已扩至 nvarchar(1000)，
           可正常缓存（移远 token 实测 249 字符；旧列宽 nvarchar(400) 只有 200 字符，
           2026-11-04 写缓存时撞 Msg 8152）。
           缓存时长取 **60 分钟**：文档正文写「有效期 2 小时、建议每 1 小时刷新」，
           响应体 expires_in=86400（24 小时），两者冲突 ⇒ 取保守的 1 小时。
           ⚠️ 前置：目标库 SysParameter.ParameterValueEx 必须已扩宽，
              否则这里会重新撞 8152。建表前置件见 2026-11-05-tv-sysparam-widen-parametervalueex.sql。 */
        SELECT TOP 1 @QToken = ISNULL(ParameterValueEx, N'')
        FROM dbo.SysParameter WITH (NOLOCK)
        WHERE ParameterName = N'[TH Monitor QuecToken]'
          AND ModifyDate > DATEADD(MINUTE, -60, GETDATE());
        IF ISNULL(@QToken, N'') = N''
        BEGIN
            SET @Raw = N'ver=1&auth_mode=accessKey&sign_method=sha256&access_key=' + @Ak
                     + N'&timestamp='
                     + CONVERT(NVARCHAR(20), DATEDIFF_BIG(MILLISECOND, '1970-01-01', GETUTCDATE()));
            SET @Enc = REPLACE(REPLACE(@Raw, N'=', N'%253D'), N'&', N'%2526');
            SET @Pwd = LOWER(CONVERT(VARCHAR(64),
                         HASHBYTES('SHA2_256', CONVERT(VARCHAR(800), @Raw + @As)), 2));
            SELECT @TokenRes = dbo.MESCallHelperHttp_ExecRequest(
                       @TokenUrl + N'?username=' + @Enc + N'&password=' + @Pwd + N'&grant_type=password',
                       N'', N'identitytoken=' + @IdTok, N'GET');
            IF ISNULL(@TokenRes, N'') <> N'' AND ISJSON(@TokenRes) = 1
                SELECT TOP 1 @QToken = [value] FROM OPENJSON(@TokenRes, N'$.data') WHERE [key] = N'access_token';
            IF ISNULL(@QToken, N'') = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:获取移远 token 失败：' + LEFT(ISNULL(@TokenRes, N'空返回'), 250);
                SET @I_ExceptionFieldName = N'[TH Monitor QuecAccessKey]';
                RETURN -1;
            END
            -- 全量写入，不截断（列已是 nvarchar(1000)，token 249 字符绰绰有余）
            UPDATE dbo.SysParameter
            SET ParameterValueEx = @QToken, ModifyDate = GETDATE()
            WHERE ParameterName = N'[TH Monitor QuecToken]';
        END
        /* ---------- 4. 设备清单（与易维联共用台账，按 Platform 收窄）---------- */
        -- ⛔ Platform = 'quectel' 是硬前提：移远的 deviceKey 拿到易维联那边查不到，
        --    APIBP_1weilianHistoryPull 遇到上游 code≠0 会直接 RETURN -1 ⇒ 易维联补漏整批挂。
        IF NOT EXISTS (SELECT 1 FROM sys.columns
                       WHERE object_id = OBJECT_ID(N'dbo.TemperatureDevice') AND name = N'Platform')
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:dbo.TemperatureDevice 缺少 Platform 列，请先执行 2026-10-30-tv-temperaturedevice-platform.sql';
            SET @I_ExceptionFieldName = N'';
            RETURN -1;
        END
        INSERT INTO @Dev (DeviceKey, DeviceName, SN)
        SELECT RTRIM(SN), DeviceName, RTRIM(SN)
        FROM dbo.TemperatureDevice WITH (NOLOCK)
        WHERE IsActivity = 1 AND ISNULL(IsCancel, 0) = 0
          AND ISNULL(Platform, N'1weilian') = N'quectel'
          AND (ISNULL(@OnlyDev, N'') = N'' OR RTRIM(SN) = @OnlyDev);
        SET @n = @@ROWCOUNT;
        IF @n = 0
        BEGIN
            IF ISNULL(@OnlyDev, N'') <> N''
                SET @I_ReturnMessage = N'ServerMessage:设备 ' + @OnlyDev + N' 不在台账（Platform=quectel 且启用）内，拒绝拉取';
            ELSE
                SET @I_ReturnMessage = N'ServerMessage:台账 dbo.TemperatureDevice 没有 Platform=quectel 的启用设备，无需拉取';
            SET @I_ExceptionFieldName = N'';
            RETURN -1;
        END
        /* ---------- 5. 逐台取历史 ---------- */
        WHILE @i <= @n
        BEGIN
            SELECT @DevKey = DeviceKey, @DevName = DeviceName, @DevSn = SN
            FROM @Dev WHERE seq = @i;
            /* 多产品线：按 [TH Monitor QuecProductKeys] 清单顺序逐个试，上游 code=200 即止
               （内层循环体沿用原缩进，保持改动最小） */
            /* 命中 key 记忆（2026-12-14 加）：台账 ProductKey 记着这台上次命中的 key，先试它；
               失败才按清单顺序试其余 key，命中后回写。设备接入后 key 基本不变，
               正常情况下每台只发一次上游请求，省掉注定失败的那一次。 */
            SET @RemPk = '';
            SELECT @RemPk = LTRIM(RTRIM(ISNULL(ProductKey, '')))
            FROM dbo.TemperatureDevice WITH (NOLOCK) WHERE SN = @DevSn;
            DELETE FROM @Try;
            INSERT INTO @Try (seq, Pk)
            SELECT ROW_NUMBER() OVER (ORDER BY t.ord), t.Pk
            FROM (
                SELECT 1 AS ord, @RemPk AS Pk WHERE @RemPk <> ''
                UNION ALL
                SELECT 2 AS ord, k.Pk FROM @Keys k WHERE k.Pk <> @RemPk
            ) t;
            SELECT @kn = COUNT(*) FROM @Try;
            SET @k = 1;
            SET @UpOk = 0;
            SET @UpMsg = N'';
            WHILE @k <= @kn
            BEGIN
            SELECT @Pk = Pk FROM @Try WHERE seq = @k;
            SELECT @Resp = dbo.MESCallHelperHttp_ExecRequest(
                       @HistoryUrl
                     + N'?token='      + REPLACE(@QToken, N' ', N'%20')
                     + N'&productKey=' + @Pk
                     + N'&deviceKey='  + @DevKey
                     + N'&pageNo=1&pageSize=' + CAST(@Ps AS NVARCHAR(10)),
                       N'',
                       N'identitytoken=' + @IdTok + N';Authorization=' + @QToken,
                       N'GET');
            IF ISNULL(@Resp, N'') = N'' OR ISJSON(@Resp) = 0
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:设备 ' + @DevKey + N' 返回非 JSON：' + LEFT(ISNULL(@Resp, N'空返回'), 150);
                SET @I_ExceptionFieldName = N'';
                RETURN -1;
            END
            SELECT @State   = TRY_CONVERT(BIT, JSON_VALUE(@Resp, '$.state')),
                   @Errcode = TRY_CONVERT(INT, JSON_VALUE(@Resp, '$.errcode')),
                   @Msg     = LEFT(ISNULL(JSON_VALUE(@Resp, '$.msg'), N''), 300);
            IF @State IS NOT NULL AND ISNULL(@State, 0) = 0
            BEGIN
                IF ISNULL(@Errcode, -1) = 401
                    UPDATE dbo.SysParameter SET ModifyDate = DATEADD(DAY, -1, GETDATE())
                    WHERE ParameterName = N'[TH Monitor ApiToken]';
                SET @I_ReturnMessage = N'ServerMessage:网关调用失败（errcode='
                    + ISNULL(CAST(@Errcode AS NVARCHAR(20)), N'NULL') + N'）：' + ISNULL(@Msg, N'');
                SET @I_ExceptionFieldName = N'';
                RETURN -1;
            END
            SET @Inner = JSON_QUERY(@Resp, N'$.data');
            IF @Inner IS NULL
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:网关未返回 data（设备 ' + @DevKey + N'）：' + LEFT(@Resp, 150);
                SET @I_ExceptionFieldName = N'';
                RETURN -1;
            END
            SET @UpCode = TRY_CONVERT(INT, JSON_VALUE(@Inner, '$.code'));
            IF ISNULL(@UpCode, -1) <> 200
            BEGIN
                /* 这台设备不在当前 productKey 下：记下原因，试清单里的下一个 */
                SET @UpMsg = N'ServerMessage:移远返回失败（code='
                    + ISNULL(CAST(@UpCode AS NVARCHAR(20)), N'NULL') + N'）：'
                    + LEFT(ISNULL(JSON_VALUE(@Inner, '$.msg'), N''), 200);
                SET @k += 1;
                CONTINUE;
            END
            SET @UpOk = 1;
            /* 命中 key 与记忆不同（首次命中或记忆过期）⇒ 回写台账 */
            IF @Pk <> @RemPk
                UPDATE dbo.TemperatureDevice SET ProductKey = @Pk
                WHERE SN = @DevSn
                  AND (ProductKey IS NULL OR LTRIM(RTRIM(ProductKey)) = '' OR LTRIM(RTRIM(ProductKey)) = @RemPk);
            SET @Arr = JSON_QUERY(@Inner, N'$.data');
            IF @Arr IS NULL SET @Arr = JSON_QUERY(@Inner, N'$.data.list');
            IF @Arr IS NOT NULL
            BEGIN
                INSERT INTO @Src (SN, DeviceName, ProductKey, DeviceKey, Temperature, Humidity, TempAlarm, HumAlarm, TempHi, TempLo, HumHi, HumLo, RecordDate)
                SELECT
                    ISNULL(NULLIF(RTRIM(@DevSn), ''), LEFT(ISNULL(j.deviceKey, ''), 12)),
                    LEFT(ISNULL(NULLIF(@DevName, N''), j.deviceName), 100),
                    LEFT(ISNULL(j.productKey, @Pk), 30),
                    LEFT(ISNULL(j.deviceKey, @DevKey), 60),
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4),
                             (SELECT TOP 1 JSON_VALUE(x.[value], '$.value') FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '1')) = -999
                         THEN NULL
                         ELSE (SELECT TOP 1 JSON_VALUE(x.[value], '$.value') FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '1') END,
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4),
                             (SELECT TOP 1 JSON_VALUE(x.[value], '$.value') FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '2')) = -999
                         THEN NULL
                         ELSE (SELECT TOP 1 JSON_VALUE(x.[value], '$.value') FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '2') END,
                    -- 告警状态：id=13 温度报警类型、id=15 湿度报警类型（0 上限 / 1 下限 / 2 无告警）
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 5) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '13'),
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 5) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '15'),
                    -- 设备自设的上下限（2026-12-11 实测：8 温度上限 / 9 温度下限 / 10 湿度上限 / 11 湿度下限）
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 20) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '8'),
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 20) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '9'),
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 20) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '10'),
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 20) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '11'),
                    DATEADD(MINUTE, DATEDIFF(MINUTE, GETUTCDATE(), GETDATE()),
                            DATEADD(SECOND, TRY_CONVERT(BIGINT, LEFT(j.createTime, 13)) / 1000, CAST('1970-01-01' AS DATETIME)))
                FROM OPENJSON(@Arr)
                WITH (
                    deviceKey  VARCHAR(60)   '$.deviceKey',
                    deviceName NVARCHAR(100) '$.deviceName',
                    productKey VARCHAR(30)   '$.productKey',
                    createTime VARCHAR(30)   '$.createTime',
                    dmData     NVARCHAR(MAX) '$.dmData'
                ) AS j
                WHERE ISNULL(j.createTime, '') <> ''
                  AND ISNULL(j.dmData, N'') <> N'';
            END
            BREAK;
            END   /* 产品线循环结束 */
            IF @UpOk = 0
            BEGIN
                /* 只配了一个 productKey 时，报错文案与原来完全一致 */
                SET @I_ReturnMessage = CASE WHEN @kn = 1 THEN @UpMsg
                    ELSE N'ServerMessage:设备 ' + @DevKey + N' 在已配置的 productKey 下都取不到数据；最后一次：' + @UpMsg END;
                SET @I_ExceptionFieldName = N'';
                RETURN -1;
            END
            SET @i += 1;
        END
        SELECT @Parsed  = COUNT(*) FROM @Src;
        SELECT @Invalid = COUNT(*) FROM @Src WHERE RecordDate IS NULL OR Temperature IS NULL OR Humidity IS NULL;
        /* ---------- 6. 幂等落库 ---------- */
        INSERT INTO dbo.TemperatureDeviceData (
            TemperatureDeviceDataID, sn, ClientId, deviceName, status, deviceTypes, electricity,
            StdTemperature, temperature, StdHumidity, humidity, do1, do2, RecordDate, CreateTime
        )
        SELECT
            dbo.Fn_GetObjectPKId(12, N'TemperatureDeviceData', NEXT VALUE FOR dbo.TemperatureDeviceData_PK),
            u.SN,
            LEFT(u.ProductKey, 50),
            u.DeviceName,
            0,
            '',
            0,
            -- 标准值取设备自设的上下限（id=8/9/10/11）；取不到或数值非法时回落到写死值
            CASE WHEN u.TempLoTxt IS NULL OR u.TempHiTxt IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.TempLoTxt) IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.TempHiTxt) IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.TempHiTxt) <= 0
                  OR TRY_CONVERT(DECIMAL(18,4), u.TempHiTxt) < TRY_CONVERT(DECIMAL(18,4), u.TempLoTxt)
                 THEN N'18-28℃'
                 ELSE u.TempLoTxt
                    + CASE WHEN TRY_CONVERT(DECIMAL(18,4), u.TempLoTxt) < 0 THEN N'~' ELSE N'-' END
                    + u.TempHiTxt + N'℃' END,
            u.Temperature,
            CASE WHEN u.HumLoTxt IS NULL OR u.HumHiTxt IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.HumLoTxt) IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.HumHiTxt) IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.HumHiTxt) <= 0
                  OR TRY_CONVERT(DECIMAL(18,4), u.HumHiTxt) < TRY_CONVERT(DECIMAL(18,4), u.HumLoTxt)
                 THEN N'40-70%'
                 ELSE u.HumLoTxt
                    + CASE WHEN TRY_CONVERT(DECIMAL(18,4), u.HumLoTxt) < 0 THEN N'~' ELSE N'-' END
                    + u.HumHiTxt + N'%' END,
            u.Humidity,
            0,
            0,
            u.RecordDate,
            GETDATE()
        FROM (
            SELECT s.*,
                   f.TempLoTxt, f.TempHiTxt, f.HumLoTxt, f.HumHiTxt,
                   ROW_NUMBER() OVER (PARTITION BY s.SN, s.RecordDate ORDER BY s.RowNo) AS rn
            FROM @Src s
            CROSS APPLY (SELECT
                    -- 上下限文本：整数去掉小数尾巴（'25.0' → '25'），其余原样
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4), s.TempLo) IS NOT NULL
                          AND TRY_CONVERT(DECIMAL(18,4), s.TempLo) = FLOOR(TRY_CONVERT(DECIMAL(18,4), s.TempLo))
                         THEN CONVERT(NVARCHAR(20), CONVERT(INT, TRY_CONVERT(DECIMAL(18,4), s.TempLo)))
                         ELSE CONVERT(NVARCHAR(20), TRY_CONVERT(DECIMAL(18,4), s.TempLo)) END AS TempLoTxt,
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4), s.TempHi) IS NOT NULL
                          AND TRY_CONVERT(DECIMAL(18,4), s.TempHi) = FLOOR(TRY_CONVERT(DECIMAL(18,4), s.TempHi))
                         THEN CONVERT(NVARCHAR(20), CONVERT(INT, TRY_CONVERT(DECIMAL(18,4), s.TempHi)))
                         ELSE CONVERT(NVARCHAR(20), TRY_CONVERT(DECIMAL(18,4), s.TempHi)) END AS TempHiTxt,
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4), s.HumLo) IS NOT NULL
                          AND TRY_CONVERT(DECIMAL(18,4), s.HumLo) = FLOOR(TRY_CONVERT(DECIMAL(18,4), s.HumLo))
                         THEN CONVERT(NVARCHAR(20), CONVERT(INT, TRY_CONVERT(DECIMAL(18,4), s.HumLo)))
                         ELSE CONVERT(NVARCHAR(20), TRY_CONVERT(DECIMAL(18,4), s.HumLo)) END AS HumLoTxt,
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4), s.HumHi) IS NOT NULL
                          AND TRY_CONVERT(DECIMAL(18,4), s.HumHi) = FLOOR(TRY_CONVERT(DECIMAL(18,4), s.HumHi))
                         THEN CONVERT(NVARCHAR(20), CONVERT(INT, TRY_CONVERT(DECIMAL(18,4), s.HumHi)))
                         ELSE CONVERT(NVARCHAR(20), TRY_CONVERT(DECIMAL(18,4), s.HumHi)) END AS HumHiTxt
                 ) f
            WHERE ISNULL(s.SN, '') <> ''
              AND s.RecordDate IS NOT NULL
              AND s.RecordDate >= @BeginTime
              AND s.RecordDate <= @EndTime
              /* 2026-12-10：温度或湿度为空的报文不落库（原来只统计成 @Invalid，仍会写一行 NULL），
                 否则看板取「最新一条」时会被这种空值行判成掉线。 */
              AND s.Temperature IS NOT NULL
              AND s.Humidity IS NOT NULL
        ) u
        WHERE u.rn = 1
          AND NOT EXISTS (
              SELECT 1 FROM dbo.TemperatureDeviceData d WITH (NOLOCK)
              WHERE d.sn = u.SN AND d.RecordDate = u.RecordDate
          );
        SET @Added = @@ROWCOUNT;
        SET @Dup = @Parsed - @Added - @Invalid;
        IF @Dup < 0 SET @Dup = 0;
        /* ---------- 6.5 告警状态变化落库（写 dbo.TemperatureDeviceDataWarn）----------
           怀兴的告警不是事件流，而是**持续状态值**：dmData 里 id=13 温度、id=15 湿度，
           取值 0 上限报警 / 1 下限报警 / 2 无告警 ⇒ 只在「状态发生变化」时落一条。
           编码对齐易维联那套告警表（1 高温 / 2 低温 / 3 高湿 / 4 低湿，解除 = +100），
           这样看板与查询逻辑不用改。
           起点状态从该设备最后一条告警记录反推（无记录 = 无告警），保证跨轮次不重复、不遗漏。 */
        DECLARE @WarnAdded INT = 0;
        DECLARE @cSN CHAR(12), @cName NVARCHAR(100), @cDate DATETIME,
                @cT VARCHAR(5), @cH VARCHAR(5), @cTemp NVARCHAR(20), @cHum NVARCHAR(20),
                @pT VARCHAR(5), @pH VARCHAR(5), @wWr VARCHAR(10), @wTxt NVARCHAR(50),
                @wData NVARCHAR(50), @lastSN CHAR(12) = '';
        DECLARE wcur CURSOR LOCAL FAST_FORWARD FOR
            SELECT s.SN, s.DeviceName, s.RecordDate,
                   CASE s.TempAlarm WHEN '0' THEN '1' WHEN '1' THEN '2' ELSE '0' END,  -- 1 高温 / 2 低温 / 0 无
                   CASE s.HumAlarm  WHEN '0' THEN '3' WHEN '1' THEN '4' ELSE '0' END,  -- 3 高湿 / 4 低湿 / 0 无
                   s.Temperature, s.Humidity
            FROM @Src s
            WHERE s.RecordDate IS NOT NULL
              AND s.RecordDate >= @BeginTime
              AND s.RecordDate <= @EndTime
              -- ⛔ 必须排除「空帧」：设备除 13 项正常帧外，还会发 dmData 只有 1 项的空帧
              --    （与正常帧间隔 1 秒）。空帧没有 id=13/15，若不排除，
              --    CASE ... ELSE '0' 会把它当成「无告警」，导致状态被来回打：
              --    告警 → 空帧(误判无) → 解除 → 正常帧 → 又告警，1 秒内凭空刷出两条记录。
              --    2026-11-06 实测 8 条里有 4 条是这么来的。
              AND ISNULL(s.TempAlarm, '') <> ''
              AND ISNULL(s.HumAlarm,  '') <> ''
            ORDER BY s.SN, s.RecordDate;
        OPEN wcur;
        FETCH NEXT FROM wcur INTO @cSN, @cName, @cDate, @cT, @cH, @cTemp, @cHum;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            IF @cSN <> @lastSN
            BEGIN
                SELECT @pT = ISNULL((SELECT TOP 1 CASE WHEN w.WrId IN ('1','2') THEN w.WrId ELSE '0' END
                                     FROM dbo.TemperatureDeviceDataWarn w WITH (NOLOCK)
                                     WHERE w.SN = @cSN AND w.WrId IN ('1','2','101','102')
                                     ORDER BY w.RecordDate DESC, w.CreateDate DESC), '0');
                SELECT @pH = ISNULL((SELECT TOP 1 CASE WHEN w.WrId IN ('3','4') THEN w.WrId ELSE '0' END
                                     FROM dbo.TemperatureDeviceDataWarn w WITH (NOLOCK)
                                     WHERE w.SN = @cSN AND w.WrId IN ('3','4','103','104')
                                     ORDER BY w.RecordDate DESC, w.CreateDate DESC), '0');
                SET @lastSN = @cSN;
            END
            /* --- 温度 --- */
            IF @cT <> @pT
            BEGIN
                SET @wWr = NULL; SET @wTxt = NULL; SET @wData = NULL;
                IF @cT = '1'
                    BEGIN SET @wWr = '1';   SET @wTxt = N'高温告警';     SET @wData = @cTemp; END
                ELSE IF @cT = '2'
                    BEGIN SET @wWr = '2';   SET @wTxt = N'低温告警';     SET @wData = @cTemp; END
                ELSE IF @cT = '0' AND @pT = '1'
                    BEGIN SET @wWr = '101'; SET @wTxt = N'高温告警解除'; SET @wData = @cTemp; END
                ELSE IF @cT = '0' AND @pT = '2'
                    BEGIN SET @wWr = '102'; SET @wTxt = N'低温告警解除'; SET @wData = @cTemp; END
                IF @wWr IS NOT NULL
                BEGIN
                    INSERT INTO dbo.TemperatureDeviceDataWarn
                          (TemperatureDeviceDataWarnId, SN, DeviceName, WrId, WrData, WarnContent, RecordDate, CreateDate)
                    SELECT dbo.Fn_GetObjectPKId(12, N'TemperatureDeviceDataWarn', NEXT VALUE FOR dbo.TemperatureDeviceDataWarn_PK),
                           @cSN, ISNULL(@cName, N''), @wWr, @wData, @wTxt, @cDate, GETDATE()
                    WHERE NOT EXISTS (
                        SELECT 1 FROM dbo.TemperatureDeviceDataWarn d WITH (NOLOCK)
                        WHERE d.SN = @cSN AND d.WrId = @wWr AND d.RecordDate = @cDate);
                    SET @WarnAdded += @@ROWCOUNT;
                END
                SET @pT = @cT;
            END
            /* --- 湿度 --- */
            IF @cH <> @pH
            BEGIN
                SET @wWr = NULL; SET @wTxt = NULL; SET @wData = NULL;
                IF @cH = '3'
                    BEGIN SET @wWr = '3';   SET @wTxt = N'高湿告警';     SET @wData = @cHum; END
                ELSE IF @cH = '4'
                    BEGIN SET @wWr = '4';   SET @wTxt = N'低湿告警';     SET @wData = @cHum; END
                ELSE IF @cH = '0' AND @pH = '3'
                    BEGIN SET @wWr = '103'; SET @wTxt = N'高湿告警解除'; SET @wData = @cHum; END
                ELSE IF @cH = '0' AND @pH = '4'
                    BEGIN SET @wWr = '104'; SET @wTxt = N'低湿告警解除'; SET @wData = @cHum; END
                IF @wWr IS NOT NULL
                BEGIN
                    INSERT INTO dbo.TemperatureDeviceDataWarn
                          (TemperatureDeviceDataWarnId, SN, DeviceName, WrId, WrData, WarnContent, RecordDate, CreateDate)
                    SELECT dbo.Fn_GetObjectPKId(12, N'TemperatureDeviceDataWarn', NEXT VALUE FOR dbo.TemperatureDeviceDataWarn_PK),
                           @cSN, ISNULL(@cName, N''), @wWr, @wData, @wTxt, @cDate, GETDATE()
                    WHERE NOT EXISTS (
                        SELECT 1 FROM dbo.TemperatureDeviceDataWarn d WITH (NOLOCK)
                        WHERE d.SN = @cSN AND d.WrId = @wWr AND d.RecordDate = @cDate);
                    SET @WarnAdded += @@ROWCOUNT;
                END
                SET @pH = @cH;
            END
            FETCH NEXT FROM wcur INTO @cSN, @cName, @cDate, @cT, @cH, @cTemp, @cHum;
        END
        CLOSE wcur;
        DEALLOCATE wcur;
        /* ---------- 7. 回写最近记录时间到台账 ModifyDate ---------- */
        -- 台账没有 LastRecordDate 列，用 ModifyDate 兼作「最近采集时间」可诊断信号；
        -- ⛔ 不新增列：加列要连带元对象登记，收益不抵成本。
        UPDATE dbo.TemperatureDevice
        SET ModifyDate = GETDATE()
        FROM dbo.TemperatureDevice
        INNER JOIN (
            SELECT SN, MAX(RecordDate) AS MaxDate FROM @Src
            WHERE RecordDate IS NOT NULL GROUP BY SN
        ) mx ON mx.SN = dbo.TemperatureDevice.SN
        WHERE dbo.TemperatureDevice.IsActivity = 1
          AND ISNULL(dbo.TemperatureDevice.Platform, N'1weilian') = N'quectel';
        /* ---------- 8. 回执 ---------- */
        SET @I_ReturnMessage = N'设备 ' + CAST(@n AS NVARCHAR(10))
                             + N' 台；解析 ' + CAST(@Parsed AS NVARCHAR(10))
                             + N' 条；新增 ' + CAST(@Added AS NVARCHAR(10))
                             + N' 条；重复跳过 ' + CAST(@Dup AS NVARCHAR(10))
                             + N' 条；无效 ' + CAST(@Invalid AS NVARCHAR(10))
                             + N' 条；告警新增 ' + CAST(@WarnAdded AS NVARCHAR(10))
                             + N' 条；窗口 ' + CONVERT(NVARCHAR(19), @BeginTime, 120)
                             + N' ~ ' + CONVERT(NVARCHAR(19), @EndTime, 120);
        SET @I_ExceptionFieldName = N'';
        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'APIBP_QuectelEnvPull', N'SQL_EXCEPTION', N'CATCH', N'移远温湿度拉取异常',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), NULL);
        SET @I_ReturnMessage = N'ServerMessage:拉取异常（' + CAST(ERROR_NUMBER() AS NVARCHAR(20))
                             + N' 第 ' + CAST(ERROR_LINE() AS NVARCHAR(10)) + N' 行）：'
                             + LEFT(ISNULL(ERROR_MESSAGE(), N'未知错误'), 400);
        SET @I_ExceptionFieldName = N'';
        RETURN -1;
    END CATCH
END