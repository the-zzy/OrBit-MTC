-- =============================================
-- 锡膏设备网关配套表（2026-12-11，Rev4 最简落库版）
--   1. dbo.SolderDeviceErrorCode  错误码字典（中英文案）
--   2. dbo.SolderDeviceApiLog     上报响应与落库留痕窄表
-- Rev4 变化：不再建 SolderDeviceStationMap 工位映射表
--       （ResourceId / WorkcenterId 按已定口径留空，设备报文没有 MES 主键）
-- 说明：没有配置开关表 —— 设备能自己管的事（4小时解冻、解冻时限、6个月未使用、
--       空瓶未回收、跳步补记）一律不在服务端判断，改由设备侧保证。
--       库中已存在同名对象时跳过建表，只补种子数据（可重复执行）
-- =============================================

-- ------------------------------------------------------------
-- 1. 错误码字典
-- ------------------------------------------------------------
IF OBJECT_ID(N'dbo.SolderDeviceErrorCode', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SolderDeviceErrorCode
    (
        Code        NVARCHAR(20)  NOT NULL,
        MsgZh       NVARCHAR(400) NULL,
        MsgEn       NVARCHAR(400) NULL,
        Description NVARCHAR(500) NULL,
        CONSTRAINT PK_SolderDeviceErrorCode PRIMARY KEY CLUSTERED (Code)
    );
END;
GO

-- ------------------------------------------------------------
-- 2. 上报留痕窄表
-- ------------------------------------------------------------
IF OBJECT_ID(N'dbo.SolderDeviceApiLog', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SolderDeviceApiLog
    (
        LogId                CHAR(12)      NOT NULL,
        ProcName             NVARCHAR(100) NOT NULL,
        Action               NVARCHAR(50)  NULL,
        PluginCommand        NVARCHAR(10)  NULL,   -- 对应人工插件：AIFT / AORT / AGUA
        AccessoryBarcodeScan NVARCHAR(100) NULL,
        IdempotencyKey       NVARCHAR(200) NULL,   -- action|条码|requestTime，仅供对账
        EventTime            DATETIME      NULL,
        IsSuccess            BIT           NOT NULL,
        ErrorCode            NVARCHAR(20)  NULL,
        Message              NVARCHAR(1000) NULL,
        TargetTable          NVARCHAR(100) NULL,
        TargetPKId           CHAR(12)      NULL,
        DeviceStation        NVARCHAR(50)  NULL,
        DeviceLocation       NVARCHAR(50)  NULL,
        DeviceStage          NVARCHAR(50)  NULL,
        OperatorNo           NVARCHAR(50)  NULL,
        RequestJson          NVARCHAR(MAX) NULL,
        CreateDate           DATETIME      NOT NULL CONSTRAINT DF_SolderDeviceApiLog_CreateDate DEFAULT GETDATE(),
        CONSTRAINT PK_SolderDeviceApiLog PRIMARY KEY CLUSTERED (LogId)
    );

    CREATE INDEX IX_SolderDeviceApiLog_Action_Barcode
        ON dbo.SolderDeviceApiLog (Action, AccessoryBarcodeScan, CreateDate);

    CREATE INDEX IX_SolderDeviceApiLog_CreateDate
        ON dbo.SolderDeviceApiLog (CreateDate);
END;
GO

IF OBJECT_ID(N'dbo.SolderDeviceApiLog_PK', N'SO') IS NULL
    CREATE SEQUENCE dbo.SolderDeviceApiLog_PK
        AS BIGINT START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807 CACHE 10;
GO

-- ------------------------------------------------------------
-- 3. 错误码种子数据（幂等键 SOLDER_01 表示「重复上报，已处理」）
-- ------------------------------------------------------------
MERGE dbo.SolderDeviceErrorCode AS T
USING (VALUES
    (N'SOLDER_00', N'操作成功！',                                                   N'Success!',                                                            N'通用成功'),
    (N'SOLDER_01', N'重复上报，已处理，无需重复操作！',                             N'Duplicated request, already processed, no need to repeat!',           N'幂等命中'),
    (N'SOLDER_02', N'参数[InputRequest]不能为空！',                               N'Parameter [InputRequest] is empty!',                                 N'参数为空'),
    (N'SOLDER_03', N'传入的参数[InputRequest]非JSON格式！',                        N'Parameter [InputRequest] is not valid JSON!',                        N'报文非 JSON'),
    (N'SOLDER_04', N'辅料条码不能为空，请扫描',                                    N'Solder paste barcode is required, please scan!',                     N'缺条码'),
    (N'SOLDER_05', N'未知的上报动作[{0}]！',                                       N'Unknown action [{0}]!',                                               N'未知 action'),
    (N'SOLDER_16', N'批号[{0}]不存在！',                                           N'Batch number [{0}] does not exist!',                                 N'库存查不到料号'),
    (N'SOLDER_19', N'服务器内部错误，请联系管理员！',                               N'Server internal error, please contact the administrator!',            N'未捕获异常'),
    (N'SOLDER_20', N'锡膏条码[{0}]无数据！',                                       N'No solder paste data for barcode [{0}]!',                             N'查询无数据'),
    (N'SOLDER_21', N'参数[LotSN]不能为空！',                                       N'Parameter [LotSN] is required!',                                     N'缺批号'),
    (N'SOLDER_23', N'事件类报文请上报到 API_UploadSolderData 接口！',               N'Event requests should be sent to API_UploadSolderData!',             N'调用过程用错'),
    (N'SOLDER_24', N'锡膏条码[{0}]已空瓶回收，不能入库！',                         N'Barcode [{0}] has been recovered as an empty bottle, cannot be stored!', N'已空瓶回收（终态）'),
    (N'SOLDER_25', N'锡膏条码[{0}]回流次数已达上限 5 次！',                        N'Barcode [{0}] has reached the reflow limit of 5 times!',              N'回流次数超上限'),
    (N'SOLDER_26', N'锡膏条码[{0}]已领用，需先退回才能入冰箱！',                   N'Barcode [{0}] has been issued, please return it before putting into the refrigerator!', N'已领用未退回')
) AS S (Code, MsgZh, MsgEn, Description)
ON T.Code = S.Code
WHEN MATCHED THEN
    UPDATE SET T.MsgZh = S.MsgZh, T.MsgEn = S.MsgEn, T.Description = S.Description
WHEN NOT MATCHED THEN
    INSERT (Code, MsgZh, MsgEn, Description) VALUES (S.Code, S.MsgZh, S.MsgEn, S.Description);
GO
