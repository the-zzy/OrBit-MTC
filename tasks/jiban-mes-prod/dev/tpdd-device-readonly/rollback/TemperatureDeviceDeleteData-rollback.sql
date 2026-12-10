-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 回滚：TemperatureDeviceDeleteData 恢复为发布前定义
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
-- 来源：2026-12-10 procedure_pull 拉到的现网原文，只把 CREATE 改成 ALTER。
-- =====================================================================
--**==================================================------

--****************************************************------

--**注意:元对象 Old存储过程将被覆盖，存储过程更新包括 ViewList过程的更新

--****************************************************------

--**==================================================------



-- =============================================

-- Author:            <1003153>

-- Create date:       <2026.10.21>

-- Description:       插件 TPDD（温湿度数据查询）删除设备台账。

--                    元对象 TemperatureDeviceData 的主键列为 SN。

--                    将 TemperatureDevice.IsCancel 置 1、IsActivity 置 0，

--                    不删除采集明细 TemperatureDeviceData 和告警 TemperatureDeviceDataWarn。

-- =============================================

ALTER PROCEDURE [dbo].[TemperatureDeviceDeleteData]

    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,

    @I_LanguageId CHAR(1) = '1',

    @I_PlugInCommand VARCHAR(5) = '',

    @I_OrBitUserId CHAR(12) = '',

    @I_OrBitUserName NVARCHAR(100) = '',

    @I_ResourceId CHAR(12) = '',

    @I_ResourceName NVARCHAR(100) = '',

    @I_PKId CHAR(12) = '',

    @I_ParentPKId CHAR(12) = '',

    @I_Parameter NVARCHAR(100) = ''

AS

BEGIN

    BEGIN TRY

        SET NOCOUNT ON;

        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;



        SET @I_ReturnMessage = N'';



        IF LTRIM(RTRIM(ISNULL(@I_PKId, N''))) = N''

        BEGIN

            SET @I_ReturnMessage = N'ServerMessage:未提供主键';

            RETURN -1;

        END;



        IF NOT EXISTS (

            SELECT 1

            FROM dbo.TemperatureDevice WITH (NOLOCK)

            WHERE SN = @I_PKId

              AND IsCancel = 0

        )

        BEGIN

            SET @I_ReturnMessage = N'ServerMessage:记录不存在或已删除';

            RETURN -1;

        END;



        DECLARE @FieldsChanged NVARCHAR(MAX);

        EXEC dbo.SysGetTableFieldsCombine N'TemperatureDevice', @I_PKId, @FieldsChanged OUTPUT;



        UPDATE dbo.TemperatureDevice

        SET IsCancel = 1,

            IsActivity = 0,

            ModifyDate = GETDATE()

        WHERE SN = @I_PKId

          AND IsCancel = 0;



        IF @@ROWCOUNT = 0

        BEGIN

            SET @I_ReturnMessage = N'ServerMessage:记录不存在或已删除';

            RETURN -1;

        END;



        EXEC dbo.SysWriteInModifyHistory

            @ObjectName = N'TemperatureDevice',

            @TablePKId = @I_PKId,

            @ModifyType = N'Delete',

            @UserName = @I_OrBitUserName,

            @ModifyHistory = @FieldsChanged;



        SET @I_ReturnMessage = N'ServerMessage:操作成功';

        RETURN 0;

    END TRY

    BEGIN CATCH

        DECLARE @ErrNum INT = ERROR_NUMBER();

        DECLARE @ErrLine INT = ERROR_LINE();

        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();



        INSERT INTO dbo.SqlProcedureIssueLog (

            ProcName,

            IssueType,

            StepCode,

            Message,

            ErrNumber,

            ErrLine,

            ErrMessage,

            OrBitUserId,

            CreateDate

        )

        VALUES (

            N'TemperatureDeviceDeleteData',

            N'SQL_EXCEPTION',

            N'CATCH',

            N'温湿度设备台账删除异常',

            @ErrNum,

            @ErrLine,

            @ErrMsg,

            @I_OrBitUserId,

            GETDATE()

        );



        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();

        RETURN -1;

    END CATCH

END;

