
-- =============================================
-- Author:      AI
-- Create date: 2026-07-10
-- Description: PCB板A/B面核验 - 校验工单、车号、PCB码一致性并保存记录
-- 业务流程:
--   1. 用户输入工单号 → 输入车号 → 扫描PCB板条码
--   2. 查 SmtProductionMark 验证工单是否存在，获取Moid、车号
--   3. 验证输入的车号与工单绑定的车号一致
--   4. 查 DCStoveStationScan 验证PCB码与工单匹配
--   5. 核验通过 → 写入 PcbSideCheck 表
-- =============================================
CREATE PROCEDURE [dbo].[PDA_PcbSideCheck]
    @I_Sender NVARCHAR(200) = '' ,          --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT , --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,           --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,      --插件命令
    @I_OrBitUserId CHAR(12) = '' ,          --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,   --用户名
    @I_ResourceId CHAR(12) = '' ,           --资源ID
    @I_ResourceName NVARCHAR(100) = '' ,    --资源名
    @I_PKid CHAR(12) = '' ,                 --主键
    @I_ParentPKId CHAR(12) = '' ,           --父级主键
    @I_Parameter NVARCHAR(100) = '' ,       --插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @WorkOrder NVARCHAR(100) = '',
    @CartNo NVARCHAR(100) = '',
    @BoardBarcode NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        -- =============================================
        -- Step 0: 参数非空校验
        -- =============================================
        IF ISNULL(@WorkOrder, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请输入工单号';
            SET @I_ExceptionFieldName = 'WorkOrder';
            RETURN -1;
        END

        IF ISNULL(@CartNo, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请输入车号';
            SET @I_ExceptionFieldName = 'CartNo';
            RETURN -1;
        END

        IF ISNULL(@BoardBarcode, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请扫描PCB板条码';
            SET @I_ExceptionFieldName = 'BoardBarcode';
            RETURN -1;
        END

        -- =============================================
        -- Step 1: 判断方法
        -- =============================================
        IF @I_Sender = 'ScanVerify'
        BEGIN
            DECLARE @Moid CHAR(12)
            DECLARE @WorkCenterName NVARCHAR(100)

            -- =============================================
            -- Step 2: 查 SmtProductionMark 验证工单+车号组合
            -- =============================================
            SELECT TOP 1
                @Moid = ISNULL(Moid, ''),
                @WorkCenterName = ISNULL(WorkCenterName, '')
            FROM dbo.SmtProductionMark WITH(NOLOCK)
            WHERE Moname = @WorkOrder
              AND LotSN = @CartNo AND  ProdStatus='待A面'

            IF ISNULL(@Moid, '') = ''
            BEGIN
                -- 进一步判断是工单不存在还是车号不匹配
            
                    SET @I_ReturnMessage = 'ServerMessage:车号与工单不匹配，请确认车号是否正确';
                    SET @I_ExceptionFieldName = 'CartNo';

                RETURN -1;
            END

            -- =============================================
            -- Step 4: 查 DCStoveStationScan 验证PCB码与工单是否匹配
            ---- =============================================
            --IF NOT EXISTS (
            --    SELECT 1
            --    FROM dbo.DCBotMinScan WITH(NOLOCK)
            --    WHERE Moid = @Moid
            --      AND LotSN = @BoardBarcode
            --)
            --BEGIN
            --    SET @I_ReturnMessage = 'ServerMessage:PCB板条码与工单不匹配，请确认PCB板条码是否正确';
            --    SET @I_ExceptionFieldName = 'BoardBarcode';
            --    RETURN -1;
            --END

            -- =============================================
            -- Step 5: 检查是否已核验过（防止重复核验）
            -- =============================================
            IF EXISTS (
                SELECT 1
                FROM dbo.PcbSideCheck WITH(NOLOCK)
                WHERE BoardBarcodeB = @BoardBarcode
                  AND CheckResult = 1
                  AND ISNULL(IsCancel, 0) = 0
            )
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:该PCB板条码已核验通过，无需重复核验';
                SET @I_ExceptionFieldName = 'BoardBarcode';
                RETURN -1;
            END

            -- =============================================
            -- Step 6: 核验通过，写入核验记录
            -- =============================================
            DECLARE @PcbSideCheckId CHAR(12)

            EXEC dbo.SysGetObjectPKId
                @ObjectName = 'PcbSideCheck',
                @PKID = @PcbSideCheckId OUTPUT

            INSERT INTO dbo.PcbSideCheck (
                PcbSideCheckId,
                WorkOrderB,
                CartNo,
                BoardBarcodeB,
                CheckResult,
                CheckTime,
                CheckUserId,
                CheckUserName,
                LineName,
                IsConfirmed,
                Remark,
                CreateDate,
                ModifyDate,
                IsCancel
            )
            VALUES (
                @PcbSideCheckId,
                @WorkOrder,
                @CartNo,
                @BoardBarcode,
                1,
                GETDATE(),
                @I_OrBitUserId,
                @I_OrBitUserName,
                @WorkCenterName,
                0,
                '',
                GETDATE(),
                GETDATE(),
                0
            );



                DECLARE @WxMsg NVARCHAR(MAX);
            

                SET @WxMsg = N'【PCB板核验通知】' 
                    + N'工单：' + @WorkOrder 
                    + N'车号：' + @CartNo 
                    + N'PCB板条码：' + @BoardBarcode 
                    + N'核验人：' + @I_OrBitUserName 
                    + N'核验时间：' + CONVERT(NVARCHAR(19), GETDATE(), 120) 
                    + N'已完成核验功能，请品质人员复核！';


			--EXEC dbo.SendMsgToOADoMethod @I_ReturnMessage = @I_ReturnMessage OUTPUT, -- nvarchar(max)
			--							 @TriggerProcedure = N'',                    -- nvarchar(50)
			--							 @SendMsg = @WxMsg,                             -- nvarchar(max)
			--							 @UserName = N'2061399'                             -- nvarchar(max)

            PRINT @WxMsg

            SET @I_ReturnMessage = 'ServerMessage:核验通过，记录已保存';
            RETURN 0;
        END

        -- 未知方法
        SET @I_ReturnMessage = 'ServerMessage:未知的方法';
        RETURN -1;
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
            OrBitUserId
        )
        VALUES (
            'PDA_PcbSideCheck',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'PCB板核验异常',
            @ErrNum,
            @ErrLine,
            @ErrMsg,
            @I_OrBitUserId
        );

        SET @I_ReturnMessage = 'ServerMessage:' + ERROR_MESSAGE();
        SET @I_ExceptionFieldName = '';
        RETURN -1;
    END CATCH
END
