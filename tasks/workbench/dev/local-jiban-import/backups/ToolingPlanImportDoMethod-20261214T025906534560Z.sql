
CREATE PROCEDURE [dbo].[ToolingPlanImportDoMethod]
    @I_ReturnMessage  NVARCHAR(MAX) = N'' OUTPUT,
    @I_OrBitUserId    NVARCHAR(12)  = N'',
    @I_ResourceId     NVARCHAR(12)  = N'',
    @BatchNo          NVARCHAR(50)  = N'',
    @DateFrom         DATE          = NULL,
    @DateTo           DATE          = NULL,
    @SheetName        NVARCHAR(100) = N'',
    @LineCount        NVARCHAR(50)  = N'',
    @XMlData          NVARCHAR(MAX) = N''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';

        IF LTRIM(ISNULL(@XMlData, N'')) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:没有收到 Excel 数据，请先选择文件';
            RETURN -1;
        END;

        IF LTRIM(ISNULL(@BatchNo, N'')) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:导入批次号不能为空';
            RETURN -1;
        END;

        DECLARE @Rows TABLE
        (
            RowNo         INT IDENTITY(1,1),
            PlanDate      DATE,
            WorkcenterName NVARCHAR(50),
            MOName        NVARCHAR(50),
            ProductName   NVARCHAR(50),
            ModelName     NVARCHAR(50),
            PlanQty       DECIMAL(18,4)
        );

        /* XML → 临时表
           ⚠️ 不要写 CAST(@XMlData AS XML)：字符串带 <?xml ... encoding="utf-8"?> 声明时
              SQL Server 直接报 "XML parsing: unable to switch the encoding"。
              这里用隐式赋值（与 ImportSMTToolDoMethod 写法一致），并先剥掉 XML 声明兜底。 */
        DECLARE @x XML;
        SET @x = REPLACE(@XMlData, N'<?xml version="1.0" encoding="utf-8"?>', N'');

        INSERT INTO @Rows (PlanDate, WorkcenterName, MOName, ProductName, ModelName, PlanQty)
        SELECT
            TRY_CONVERT(DATE,       n.t.value('(PlanDate)[1]',      'NVARCHAR(50)')),
            n.t.value('(WorkcenterName)[1]', 'NVARCHAR(50)'),
            n.t.value('(MOName)[1]',        'NVARCHAR(50)'),
            n.t.value('(ProductName)[1]',   'NVARCHAR(50)'),
            n.t.value('(ModelName)[1]',     'NVARCHAR(50)'),
            TRY_CONVERT(DECIMAL(18,4), n.t.value('(PlanQty)[1]',  'NVARCHAR(50)'))
        FROM @x.nodes('/NewDataSet/Table1') AS n(t);

        DECLARE @TotalRows INT = (SELECT COUNT(*) FROM @Rows);
        DECLARE @ValidRows INT = (SELECT COUNT(*) FROM @Rows
                                  WHERE PlanDate IS NOT NULL
                                    AND LTRIM(ISNULL(MOName, N'')) <> N''
                                    AND LTRIM(ISNULL(ProductName, N'')) <> N''
                                    AND PlanQty > 0);

        IF @ValidRows = 0
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:Excel 里没有可用的计划数据（需要计划日期、工单号、品号）';
            RETURN -1;
        END;

        /* 按本次导入覆盖的日期区间清旧数据
           口径（2026-12-04 用户确认）：PMC 每次给**全量** Excel（这份是 36 天）。
           所以新版 Excel 导入时，要把本次覆盖日期范围内的旧批次数据清掉 ——
           否则同一 PlanDate 会留着多个批次，而核对过程按 PlanDate 筛、不区分批次，
           需求套数会叠加翻倍。
           ⚠️ DELETE 的目标表不能带 NOLOCK / READUNCOMMITTED 锁提示，否则 SQL Server 直接报错 */
        IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL
            DELETE FROM dbo.DIPPlan
            WHERE PlanDate >= @DateFrom AND PlanDate <= @DateTo;
        ELSE
            DELETE FROM dbo.DIPPlan
            WHERE PlanDate IN (SELECT PlanDate FROM @Rows WHERE PlanDate IS NOT NULL);

        /* 落库：线体只取 DIP 车间（DIV1000000WF），品号按 prdname 关联 */
        INSERT INTO dbo.DIPPlan
        (
            DIPPlanId, PlanDate, WorkcenterId, WorkcenterName, MOName,
            ProductId, ModelName, PlanQty, PlanSource, BatchNo,
            CreateUserId, CreateDate, ModifyUserId, ModifyDate, IsCancel
        )
        SELECT
            dbo.Fn_GetObjectPKId(12, N'DIPPlan', NEXT VALUE FOR dbo.DIPPlan_PK),
            r.PlanDate,
            ISNULL(w.WorkcenterId, N''),
            r.WorkcenterName,
            r.MOName,
            ISNULL(p.ProductId, N''),
            r.ModelName,
            ISNULL(r.PlanQty, 0),
            N'PMC-Excel',
            @BatchNo,
            @I_OrBitUserId,
            GETDATE(),
            @I_OrBitUserId,
            GETDATE(),
            0
        FROM @Rows r
        LEFT JOIN dbo.Workcenter w WITH(NOLOCK)
               ON w.WorkcenterName = r.WorkcenterName
              AND w.DivisionId = N'DIV1000000WF'
        LEFT JOIN dbo.Product p WITH(NOLOCK)
               ON p.prdname = r.ProductName
        WHERE r.PlanDate IS NOT NULL
          AND LTRIM(ISNULL(r.MOName, N'')) <> N''
          AND LTRIM(ISNULL(r.ProductName, N'')) <> N''
          AND r.PlanQty > 0;   -- 制作产品为空或 0 的行不算计划

        DECLARE @Inserted INT = @@ROWCOUNT;

        SET @I_ReturnMessage = N'ServerMessage:导入完成，共读取 ' + CAST(@TotalRows AS NVARCHAR(20))
                             + N' 行，有效 ' + CAST(@ValidRows AS NVARCHAR(20))
                             + N' 行，落库 ' + CAST(@Inserted AS NVARCHAR(20)) + N' 行（批次 ' + @BatchNo + N'）';

        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
        (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES
        (
            N'ToolingPlanImportDoMethod', N'SQL_EXCEPTION', N'CATCH',
            N'DIP计划导入异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
