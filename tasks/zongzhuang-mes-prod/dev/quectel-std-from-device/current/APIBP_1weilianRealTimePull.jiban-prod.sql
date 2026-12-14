
CREATE PROCEDURE dbo.APIBP_1weilianRealTimePull
    @I_ClientId      NVARCHAR(50)  = N'',   -- 不传则取 SysParameter [TH Monitor ClientId]
    @I_GatewayUrl    NVARCHAR(200) = N'',   -- 不传则取 SysParameter [TH Monitor GatewayUrl]
    @I_ReturnMessage NVARCHAR(MAX) = N'' OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TokenParam NVARCHAR(400) = N'[TH Monitor ApiToken]';
    DECLARE @ClientId   NVARCHAR(50)  = LTRIM(RTRIM(ISNULL(@I_ClientId, N'')));
    DECLARE @Url        NVARCHAR(200) = LTRIM(RTRIM(ISNULL(@I_GatewayUrl, N'')));
    DECLARE @LoginUrl   NVARCHAR(200) = N'';
    DECLARE @Pos        INT;
    DECLARE @ReqJson    NVARCHAR(MAX) = N'';
    DECLARE @ReturnJson NVARCHAR(MAX) = N'';
    DECLARE @LoginRes   NVARCHAR(MAX) = N'';
    DECLARE @Token      NVARCHAR(MAX) = N'';
    DECLARE @State      BIT, @Errcode INT, @Code INT, @Msg NVARCHAR(400);
    DECLARE @RowCount   INT = 0;
    DECLARE @MaxDate    DATETIME = NULL;
    DECLARE @Parsed     INT = 0;

    DECLARE @Src TABLE (
        sn            VARCHAR(50),
        deviceName    VARCHAR(100),
        status        INT,
        deviceTypes   VARCHAR(50),
        electricity   INT,
        temperature   VARCHAR(20),
        humidity      VARCHAR(20),
        formaldehyde  VARCHAR(20),
        tvoc          VARCHAR(20),
        pm25          VARCHAR(20),
        pm10          VARCHAR(20),
        pm100         VARCHAR(20),
        carbonDioxide VARCHAR(20),
        ammonia       VARCHAR(20),
        light         VARCHAR(20),
        pressure      VARCHAR(20),
        ph            VARCHAR(20),
        do1           INT,
        do2           INT,
        warning       NVARCHAR(50),
        di1           VARCHAR(100),
        di2           VARCHAR(100),
        RecordDate    DATETIME
    );

    BEGIN TRY
        -- ---------- 1. clientId ----------
        IF @ClientId = N''
        BEGIN
            SELECT TOP 1 @ClientId = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
            FROM   dbo.SysParameter WITH (NOLOCK)
            WHERE  ParameterName = N'[TH Monitor ClientId]';

            IF ISNULL(@ClientId, N'') = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:缺少 clientId，请传入 @I_ClientId 或在 SysParameter 配置 [TH Monitor ClientId]';
                RETURN -1;
            END;
        END;

        -- ---------- 2. 网关地址 ----------
        IF @Url = N''
        BEGIN
            SELECT TOP 1 @Url = LTRIM(RTRIM(ISNULL(ParameterValue, N'')))
            FROM   dbo.SysParameter WITH (NOLOCK)
            WHERE  ParameterName = N'[TH Monitor GatewayUrl]';

            IF ISNULL(@Url, N'') = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:缺少网关地址，请传入 @I_GatewayUrl 或在 SysParameter 配置 [TH Monitor GatewayUrl]';
                RETURN -1;
            END;
        END;

        SET @Pos = CHARINDEX(N'/api/', @Url);
        IF @Pos = 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:网关地址格式无法推导登录地址（需含 /api/）：' + @Url;
            RETURN -1;
        END;
        SET @LoginUrl = LEFT(@Url, @Pos - 1) + N'/api/rest/core/auth/login';

        -- ---------- 3. 取 token（独立键，90 分钟内有效则复用）----------
        SELECT TOP 1 @Token = ISNULL(ParameterValueEx, N'')
        FROM   dbo.SysParameter WITH (NOLOCK)
        WHERE  ParameterName = @TokenParam
          AND  ModifyDate > DATEADD(MINUTE, -90, GETDATE());

        IF ISNULL(@Token, N'') = N''
        BEGIN
            SELECT @LoginRes = dbo.MESCallHelperHttp_ExecRequest(
                @LoginUrl,
                N'{"userName":"admin01","password":"Admin_01"}',
                N'',
                N'POST');

            IF ISNULL(@LoginRes, N'') <> N'' AND ISJSON(@LoginRes) = 1
                SELECT TOP 1 @Token = Value FROM OPENJSON(@LoginRes) WHERE [key] = N'identitytoken';

            IF ISNULL(@Token, N'') = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:获取网关 token 失败，登录地址 ' + @LoginUrl;
                RETURN -1;
            END;

            IF EXISTS (SELECT 1 FROM dbo.SysParameter WHERE ParameterName = @TokenParam)
                UPDATE dbo.SysParameter
                SET    ParameterValueEx = LEFT(@Token, 400), ModifyDate = GETDATE()
                WHERE  ParameterName = @TokenParam;
            ELSE
                INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription, ParameterValue, ParameterValueEx, Protected, CreateDate, ModifyDate)
                VALUES (dbo.Fn_GetObjectPKId(12, N'SysParameter', NEXT VALUE FOR dbo.SysParameter_PK),
                        @TokenParam, N'易维联温湿度拉取专用网关 token（不与环境共用）', N'', LEFT(@Token, 400), 0, GETDATE(), GETDATE());
        END;

        -- ---------- 4. 调网关 ----------
        SET @ReqJson = N'{"clientId":"' + @ClientId + N'","page":0,"rows":50}';
        SET @ReturnJson = N'';

        SELECT @ReturnJson = dbo.MESCallHelperHttp_ExecRequest(
            @Url,
            @ReqJson,
            N'identitytoken=' + @Token,
            N'POST');

        IF ISNULL(@ReturnJson, N'') = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:网关无返回，请检查地址与 token：' + @Url;
            RETURN -1;
        END;

        IF ISJSON(@ReturnJson) = 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:网关返回非 JSON：' + LEFT(@ReturnJson, 300);
            RETURN -1;
        END;

        SELECT @State   = TRY_CONVERT(BIT, JSON_VALUE(@ReturnJson, '$.state')),
               @Errcode = TRY_CONVERT(INT, JSON_VALUE(@ReturnJson, '$.errcode')),
               @Msg     = LEFT(ISNULL(JSON_VALUE(@ReturnJson, '$.msg'), N''), 400);

        IF ISNULL(@State, 0) = 0 OR ISNULL(@Errcode, -1) <> 200
        BEGIN
            -- token 失效则清缓存，下次强制重登
            IF ISNULL(@Errcode, -1) = 401
                UPDATE dbo.SysParameter SET ModifyDate = DATEADD(DAY, -1, GETDATE()) WHERE ParameterName = @TokenParam;

            SET @I_ReturnMessage = N'ServerMessage:网关调用失败（errcode=' + ISNULL(CAST(@Errcode AS NVARCHAR(20)), N'NULL') + N'）：' + ISNULL(@Msg, N'');
            RETURN -1;
        END;

        SET @Code = TRY_CONVERT(INT, JSON_VALUE(@ReturnJson, '$.data.code'));
        IF ISNULL(@Code, -1) <> 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:上游接口返回失败（code=' + ISNULL(CAST(@Code AS NVARCHAR(20)), N'NULL') + N'）：'
                                 + LEFT(ISNULL(JSON_VALUE(@ReturnJson, '$.data.msg'), N''), 300);
            RETURN -1;
        END;

        -- ---------- 5. 解析 + -999 清洗 ----------
        INSERT INTO @Src (
            sn, deviceName, status, deviceTypes, electricity,
            temperature, humidity, formaldehyde, tvoc, pm25, pm10, pm100,
            carbonDioxide, ammonia, light, pressure, ph,
            do1, do2, warning, di1, di2, RecordDate
        )
        SELECT
            LEFT(j.sn, 50),
            LEFT(ISNULL(j.deviceName, ''), 100),
            ISNULL(j.status, 0),
            LEFT(ISNULL(j.deviceTypes, ''), 50),
            ISNULL(j.electricity, 0),
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.temperature)   = -999 THEN NULL ELSE j.temperature   END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.humidity)      = -999 THEN NULL ELSE j.humidity      END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.formaldehyde)  = -999 THEN NULL ELSE j.formaldehyde  END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.tvoc)          = -999 THEN NULL ELSE j.tvoc          END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.pm25)          = -999 THEN NULL ELSE j.pm25          END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.pm10)          = -999 THEN NULL ELSE j.pm10          END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.pm100)         = -999 THEN NULL ELSE j.pm100         END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.carbonDioxide) = -999 THEN NULL ELSE j.carbonDioxide END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.ammonia)       = -999 THEN NULL ELSE j.ammonia       END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.light)         = -999 THEN NULL ELSE j.light         END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.pressure)      = -999 THEN NULL ELSE j.pressure      END,
            CASE WHEN TRY_CONVERT(DECIMAL(18,4), j.ph)            = -999 THEN NULL ELSE j.ph            END,
            ISNULL(j.do1, 0),
            ISNULL(j.do2, 0),
            LEFT(ISNULL(j.warning, N''), 50),
            LEFT(ISNULL(j.di1, N''), 100),
            LEFT(ISNULL(j.di2, N''), 100),
            TRY_CONVERT(DATETIME, j.[date])
        FROM OPENJSON(@ReturnJson, '$.data.data.dataList')
        WITH (
            sn            VARCHAR(50)   '$.sn',
            deviceName    VARCHAR(100)  '$.deviceName',
            status        INT           '$.status',
            deviceTypes   VARCHAR(50)   '$.deviceTypes',
            electricity   INT           '$.electricity',
            temperature   VARCHAR(20)   '$.temperature',
            humidity      VARCHAR(20)   '$.humidity',
            formaldehyde  VARCHAR(20)   '$.formaldehyde',
            tvoc          VARCHAR(20)   '$.tvoc',
            pm25          VARCHAR(20)   '$.pm25',
            pm10          VARCHAR(20)   '$.pm10',
            pm100         VARCHAR(20)   '$.pm100',
            carbonDioxide VARCHAR(20)   '$.carbonDioxide',
            ammonia       VARCHAR(20)   '$.ammonia',
            light         VARCHAR(20)   '$.light',
            pressure      VARCHAR(20)   '$.pressure',
            ph            VARCHAR(20)   '$.ph',
            do1           INT           '$.do1',
            do2           INT           '$.do2',
            warning       NVARCHAR(50)  '$.warning',
            di1           VARCHAR(100)  '$.di1',
            di2           VARCHAR(100)  '$.di2',
            [date]        VARCHAR(30)   '$.date'
        ) AS j
        WHERE ISNULL(j.sn, '') <> ''
          AND TRY_CONVERT(DATETIME, j.[date]) IS NOT NULL;

        SET @Parsed = @@ROWCOUNT;

        IF @Parsed = 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:接口未返回可落库的设备数据；clientId=' + @ClientId;
            RETURN -1;
        END;

        SELECT @MaxDate = MAX(RecordDate) FROM @Src;

        -- ---------- 6. 幂等落库（sn + RecordDate 判重）----------
        INSERT INTO dbo.TemperatureDeviceData (
            TemperatureDeviceDataID, sn, ClientId, deviceName, status, deviceTypes, electricity,
            StdTemperature, temperature, StdHumidity, humidity,
            formaldehyde, tvoc, pm25, pm10, pm100, carbonDioxide, ammonia, light, pressure, ph,
            do1, do2, warning, di1, di2, RecordDate, CreateTime
        )
        SELECT
            dbo.Fn_GetObjectPKId(12, N'TemperatureDeviceData', NEXT VALUE FOR dbo.TemperatureDeviceData_PK),
            s.sn,
            LEFT(@ClientId, 50),
            s.deviceName,
            s.status,
            s.deviceTypes,
            s.electricity,
            CASE WHEN s.deviceName LIKE N'%冰箱%' THEN N'2-10℃' ELSE N'18-28℃' END,
            s.temperature,
            CASE WHEN s.deviceName LIKE N'%冰箱%' THEN N'/'     ELSE N'40-70%' END,
            s.humidity,
            s.formaldehyde, s.tvoc, s.pm25, s.pm10, s.pm100, s.carbonDioxide,
            s.ammonia, s.light, s.pressure, s.ph,
            s.do1, s.do2, s.warning, s.di1, s.di2,
            s.RecordDate,
            GETDATE()
        FROM @Src s
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.TemperatureDeviceData d WITH (NOLOCK)
            WHERE d.sn = s.sn AND d.RecordDate = s.RecordDate
        );

        SET @RowCount = @@ROWCOUNT;

        SET @I_ReturnMessage = N'ServerMessage:拉取完成；clientId=' + @ClientId
                             + N'；解析 ' + CAST(@Parsed AS NVARCHAR(20)) + N' 条'
                             + N'；新增 ' + CAST(@RowCount AS NVARCHAR(20)) + N' 条'
                             + N'；数据时间 ' + ISNULL(CONVERT(NVARCHAR(19), @MaxDate, 120), N'无');
        RETURN 0;
    END TRY
    BEGIN CATCH
        SET @I_ReturnMessage = N'ServerMessage:拉取异常：' + ISNULL(ERROR_MESSAGE(), N'未知错误');
        RETURN -1;
    END CATCH;
END;
