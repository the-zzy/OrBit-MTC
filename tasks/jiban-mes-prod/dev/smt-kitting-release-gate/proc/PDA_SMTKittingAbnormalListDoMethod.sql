-- =============================================
-- Description:	SMT 套料检查异常明细清单（只读）
-- Remark:		从 SMTKittingReleaseItem 读当前状态的异常清单，
--              结果集绑定到 PDA 表格（MobileObjectMethod.RefreshGridParameter = SLotNOList）
--              输出五列：机台编号 / 站位 / 工单号 / 正确料号 / 当前料号
-- 环境：基板 MES
-- =============================================

IF OBJECT_ID(N'dbo.PDA_SMTKittingAbnormalListDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.PDA_SMTKittingAbnormalListDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[PDA_SMTKittingAbnormalListDoMethod]
    @I_Sender NVARCHAR(200) = '' ,
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT ,
    @I_LanguageId CHAR(1) = '1' ,
    @I_PlugInCommand VARCHAR(5) = '' ,
    @I_OrBitUserId CHAR(12) = '' ,
    @I_OrBitUserName NVARCHAR(100) = '' ,
    @I_ResourceId CHAR(12) = '' ,
    @I_ResourceName NVARCHAR(100) = '' ,
    @I_PKid CHAR(12) = '' ,
    @I_ParentPKId CHAR(12) = '' ,
    @I_Parameter NVARCHAR(100) = '' ,
    @MOName       NVARCHAR(50) = '',
    @MachineNumber NVARCHAR(50) = '',
    @Side          NVARCHAR(10) = '',
    @KittingMachineNumber NVARCHAR(50) = ''    -- 隐藏字段：页面机台号已清空时用它
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        SET @MachineNumber = UPPER(LTRIM(RTRIM(@MachineNumber)));
        SET @Side = UPPER(LTRIM(RTRIM(@Side)));
        -- 机台号写法归一化（现场有 "S08 01" 空格写法，库里是 "S08_01" 下划线）
        SET @MachineNumber = REPLACE(REPLACE(@MachineNumber, ' ', '_'), '-', '_');
        SET @KittingMachineNumber = UPPER(LTRIM(RTRIM(@KittingMachineNumber)));
        SET @KittingMachineNumber = REPLACE(REPLACE(@KittingMachineNumber, ' ', '_'), '-', '_');
        -- 页面上的机台号在比对完成后已被清空 → 优先用隐藏字段
        IF ISNULL(@MachineNumber, '') = '' AND ISNULL(@KittingMachineNumber, '') <> ''
            SET @MachineNumber = @KittingMachineNumber;

        -- ⚠️ 按界面填的工单号解析 MOId，不信客户端传的 MOId（会残留上一次扫描的）
        DECLARE @MOId CHAR(12) = '';

        SELECT TOP 1
                @MOId = MO.MOId
        FROM    dbo.MO WITH ( NOLOCK )
        WHERE   MO.MOName = @MOName
        OR      MO.MOName = '00' + @MOName;

        IF ISNULL(@MOId, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:工单 [' + ISNULL(@MOName, '') + N'] 无效，请检查!';
            SET @I_ExceptionFieldName = 'MOName';
            RETURN -1;
        END;

        -- 兜底机台号：页面机台号已清空且隐藏字段没取到 → 用本工单+面别最近一次核对记录上的机台号
        IF ISNULL(@MachineNumber, '') = ''
        BEGIN
            SELECT TOP 1 @MachineNumber = R.MachineNumber
            FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
            WHERE   R.MOId = @MOId
            AND     R.Side = @Side
            AND     R.IsCancel = 0
            ORDER BY R.ModifyDate DESC;
        END;

        IF ISNULL(@MachineNumber, '') = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请先扫描机台号并完成核对!';
            RETURN -1;
        END;

        SELECT  @MachineNumber                     AS MachineNumber,
                I.SLotNO                           AS SLotNO,
                ISNULL(@MOName, '')                AS MOName,
                ISNULL(PB.prdname, N'')            AS BOMProductName,
                CASE WHEN ISNULL(I.LotProductId, '') = '' THEN N'未扫描'
                     ELSE ISNULL(PL.prdname, I.LotProductId) END AS LotProductName
        FROM    dbo.SMTKittingRelease R WITH ( NOLOCK )
        INNER JOIN dbo.SMTKittingReleaseItem I WITH ( NOLOCK )
                ON I.SMTKittingReleaseId = R.SMTKittingReleaseId
               AND I.IsCancel = 0
        LEFT JOIN dbo.Product PB WITH ( NOLOCK ) ON PB.ProductId = I.BOMProductId
        LEFT JOIN dbo.Product PL WITH ( NOLOCK ) ON PL.ProductId = I.LotProductId
        WHERE   R.MOId = @MOId
        AND     R.MachineNumber = @MachineNumber
        AND     R.Side = @Side
        AND     R.IsCancel = 0
        ORDER BY I.LineSequence;

        SET @I_ReturnMessage = N'ServerMessage:查询成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            'PDA_SMTKittingAbnormalListDoMethod', N'SQL_EXCEPTION', N'CATCH',
            N'SMT套料异常清单查询异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
GO
