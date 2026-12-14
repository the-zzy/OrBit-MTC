--**==================================================------
--****************************************************------
--**注意：执行脚本后会修改表结构，请确认执行
--****************************************************------
--**==================================================------
--
-- 2026-12-11 补列：MixSpeed（搅拌转速）
-- 来源：设备入库报文 data.mixspeed（如 "800"），入库、搅拌两个事件都会带
-- 表已登记 SysObject（ObjectId SOB10000016F，前缀 AIFT），补列不重新登记
--

-----=====================[AccessoryInRefrigerator](创建表、修改表)==================================---
IF NOT EXISTS (SELECT * FROM dbo.sysobjects WHERE [name] = N'AccessoryInRefrigerator' AND xtype = N'U')
BEGIN
    CREATE TABLE [dbo].[AccessoryInRefrigerator]
    (
        [AccessoryInRefrigeratorId] CHAR(12) NOT NULL CONSTRAINT [PK_AccessoryInRefrigerator] PRIMARY KEY,
        [AccessoryBarcodeScan] NVARCHAR(100) NULL DEFAULT '',
        [ProductId] CHAR(12) NULL DEFAULT '',
        [ScanOperator] NVARCHAR(100) NULL DEFAULT '',
        [ResourceId] CHAR(12) NULL DEFAULT '',
        [UserId] CHAR(12) NULL DEFAULT '',
        [IsOut] BIT NULL DEFAULT 0,
        [IsCancel] BIT NULL DEFAULT 0,
        [CreateDate] DATETIME NULL DEFAULT GETDATE(),
        [MixSpeed] DECIMAL(18,2) NOT NULL DEFAULT 0
    );
END
ELSE
BEGIN
    IF NOT EXISTS (
        SELECT * FROM dbo.syscolumns
        WHERE id = OBJECT_ID(N'dbo.AccessoryInRefrigerator', N'U') AND name = N'MixSpeed'
    )
    BEGIN
        ALTER TABLE [dbo].[AccessoryInRefrigerator] ADD [MixSpeed] DECIMAL(18,2) NOT NULL DEFAULT 0;
    END
END
GO

-- 业务表：表新建或补列之后都检查序列
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = N'AccessoryInRefrigerator_PK' AND schema_id = SCHEMA_ID(N'dbo'))
BEGIN
    CREATE SEQUENCE [dbo].[AccessoryInRefrigerator_PK]
        AS BIGINT
        START WITH 1
        INCREMENT BY 1
        NO CYCLE;
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AccessoryInRefrigerator')
      AND minor_id = 0
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'辅料入冰箱',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AccessoryInRefrigerator';
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE name = N'MS_Description'
      AND major_id = OBJECT_ID(N'dbo.AccessoryInRefrigerator')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'dbo.AccessoryInRefrigerator'), N'MixSpeed', 'ColumnId')
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description', @value = N'搅拌转速（rpm），取自设备报文 data.mixspeed',
        @level0type = N'SCHEMA', @level0name = N'dbo',
        @level1type = N'TABLE',  @level1name = N'AccessoryInRefrigerator',
        @level2type = N'COLUMN', @level2name = N'MixSpeed';
END
GO
