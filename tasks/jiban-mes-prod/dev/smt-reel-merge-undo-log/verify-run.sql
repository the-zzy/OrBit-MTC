IF OBJECT_ID(N'dbo.SMTReelMergeUndoLog', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SMTReelMergeUndoLog (
        SMTReelMergeItemId CHAR(12) NOT NULL,
        SMTReelMergeId CHAR(12) NOT NULL,
        MergeSN NVARCHAR(50) NOT NULL,
        LotSN NVARCHAR(50) NOT NULL,
        LotQty DECIMAL(18,4) NOT NULL,
        UndoDate DATETIME NOT NULL,
        UndoUserId CHAR(12) NOT NULL,
        UndoUserName NVARCHAR(100) NOT NULL,
        UndoOperator NVARCHAR(20) NOT NULL,
        CONSTRAINT PK_SMTReelMergeUndoLog PRIMARY KEY (SMTReelMergeItemId)
    );

    CREATE INDEX IX_SMTReelMergeUndoLog_MergeSN
        ON dbo.SMTReelMergeUndoLog (MergeSN, UndoDate);
END;
GO

ALTER PROCEDURE dbo.Txn_SMTReelMergeReprintTxn
    @I_Sender NVARCHAR(200) = '',
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKid CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = '',
    @Operator NVARCHAR(20) = '',
    @MergeSN NVARCHAR(50) = '',
    @ScanList NVARCHAR(MAX) = '',
    @ScanSN NVARCHAR(50) = '',
    @Password NVARCHAR(50) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;

        SET @I_ReturnMessage = N'';
        SET @I_ExceptionFieldName = N'';
        SET @MergeSN = LTRIM(RTRIM(ISNULL(@MergeSN, N'')));
        SET @ScanSN  = LTRIM(RTRIM(ISNULL(@ScanSN,  N'')));

        DECLARE @MergeId    CHAR(12);
        DECLARE @TotalQty   DECIMAL(18,4) = 0;
        DECLARE @ReelCount  INT = 0;
        DECLARE @ProductId  CHAR(12);
        DECLARE @Msg        NVARCHAR(MAX) = N'';
        DECLARE @Exc        NVARCHAR(100) = N'';
        DECLARE @RC         INT = 0;
        DECLARE @ExpectPwd  NVARCHAR(50) = N'';

        SELECT @ExpectPwd = ISNULL(ParameterValue, N'')
        FROM dbo.SysParameter WITH (NOLOCK)
        WHERE ParameterName = N'SMTReelMergeReprintPwd';

        SET @Password = LTRIM(RTRIM(ISNULL(@Password, N'')));

        /* ---------------- Scan：扫大盘带出网格 ---------------- */
        IF @I_Sender = 'Scan'
        BEGIN
            IF @MergeSN = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:请扫描合盘大盘号!';
                SET @I_ExceptionFieldName = N'MergeSN';
                RETURN -1;
            END

            SELECT @MergeId   = SMTReelMergeId,
                   @TotalQty  = TotalQty,
                   @ReelCount = ReelCount,
                   @ProductId = ProductId
            FROM dbo.SMTReelMerge WITH(NOLOCK)
            WHERE MergeSN = @MergeSN AND ISNULL(IsCancel, 0) = 0;

            IF ISNULL(@MergeId, '') = ''
               AND NOT EXISTS (SELECT 1 FROM dbo.SMTReelMerge WITH(NOLOCK) WHERE MergeSN = @MergeSN)
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:合盘大盘号不存在:' + @MergeSN;
                SET @I_ExceptionFieldName = N'MergeSN';
                SELECT N'' AS MergeSN;
                RETURN -1;
            END

            SELECT i.LotSN,
                   CAST(i.LotQty AS int) AS LotQty,
                   CASE WHEN i.IsCancel = 1 THEN N'已作废' ELSE N'有效' END AS Status,
                   i.CreateDate
            FROM dbo.SMTReelMergeItem i WITH(NOLOCK)
            WHERE ISNULL(@MergeId, '') <> '' AND i.SMTReelMergeId = @MergeId
            ORDER BY i.CreateDate, i.LotSN;

            SELECT @MergeSN AS MergeSN,
                   ISNULL(pr.ProductName, N'') AS ProductName,
                   ISNULL(p.ProductDescription, N'') AS ProductDescription,
                   CONVERT(NVARCHAR(10), ISNULL(@ReelCount, 0)) AS ReelCount,
                   CONVERT(NVARCHAR(30), CAST(ISNULL(@TotalQty, 0) AS DECIMAL(18,4))) AS TotalQty
            FROM (SELECT 1 AS x) d
            LEFT JOIN dbo.Product p WITH(NOLOCK) ON p.ProductId = @ProductId
            LEFT JOIN dbo.ProductRoot pr WITH(NOLOCK) ON pr.ProductRootId = p.ProductRootId;

            IF ISNULL(@MergeId, '') = ''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:该合盘单已撤销!';
                SET @I_ExceptionFieldName = N'MergeSN';
                RETURN -1;
            END

            SET @I_ReturnMessage = N'ServerMessage:共 ' + CONVERT(NVARCHAR(10), @ReelCount) +
                                   N' 盘，合计 ' + CONVERT(NVARCHAR(30), CAST(@TotalQty AS DECIMAL(18,4))) + N' PCS';
            RETURN 0;
        END

        /* ---------------- OK：扫完直接打印（不预览） ---------------- */
        IF @I_Sender IN ('OK', 'ScanOK')
        BEGIN
            IF @ScanSN <> N''
                SET @MergeSN = @ScanSN;

            IF @ExpectPwd = N''
               OR CONVERT(VARBINARY(200), @Password) <> CONVERT(VARBINARY(200), @ExpectPwd)
            BEGIN
                IF @ExpectPwd = N''
                    SET @I_ReturnMessage = N'ServerMessage:补印密码未配置，请联系管理员!';
                ELSE
                    SET @I_ReturnMessage = N'ServerMessage:密码错误，请检查!';
                SET @I_ExceptionFieldName = N'Password';
                SELECT N'' AS Password;
                RETURN -1;
            END

            IF @MergeSN = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:请扫描合盘大盘号!';
                SET @I_ExceptionFieldName = N'ScanSN';
                SELECT N'' AS Password;
                RETURN -1;
            END

            EXEC @RC = dbo.Txn_SMTReelMergeReprint
                 @I_Sender = N'Reprint',
                 @I_ReturnMessage = @Msg OUTPUT,
                 @I_OrBitUserId = @I_OrBitUserId,
                 @I_OrBitUserName = @I_OrBitUserName,
                 @Operator = @Operator,
                 @MergeSN = @MergeSN;

            SET @I_ReturnMessage = ISNULL(@Msg, N'');

            IF @RC <> 0
            BEGIN
                SET @I_ExceptionFieldName = N'ScanSN';
                IF @I_ReturnMessage LIKE N'ServerMessage:合盘大盘号不存在%'
                    SELECT N'' AS ScanSN, N'' AS MergeSN, N'' AS Password;
                ELSE
                    SELECT N'' AS Password;
                RETURN -1;
            END

            SELECT N'' AS ScanSN, N'' AS Password;
            RETURN 0;
        END

        /* ---------------- Reprint：补印 ---------------- */
        IF @I_Sender = 'Reprint'
        BEGIN
            IF @ExpectPwd = N''
               OR CONVERT(VARBINARY(200), @Password) <> CONVERT(VARBINARY(200), @ExpectPwd)
            BEGIN
                IF @ExpectPwd = N''
                    SET @I_ReturnMessage = N'ServerMessage:补印密码未配置，请联系管理员!';
                ELSE
                    SET @I_ReturnMessage = N'ServerMessage:密码错误，请检查!';
                SET @I_ExceptionFieldName = N'Password';
                SELECT N'' AS Password;
                RETURN -1;
            END

            IF @MergeSN = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:请先扫描合盘大盘号!';
                SET @I_ExceptionFieldName = N'MergeSN';
                SELECT N'' AS Password;
                RETURN -1;
            END

            EXEC @RC = dbo.Txn_SMTReelMergeReprint
                 @I_Sender = N'Reprint',
                 @I_ReturnMessage = @Msg OUTPUT,
                 @I_OrBitUserId = @I_OrBitUserId,
                 @I_OrBitUserName = @I_OrBitUserName,
                 @Operator = @Operator,
                 @MergeSN = @MergeSN;

            SET @I_ReturnMessage = ISNULL(@Msg, N'');
            IF @RC <> 0 AND @I_ReturnMessage LIKE N'ServerMessage:合盘大盘号不存在%'
                SELECT N'' AS MergeSN, N'' AS Password;
            ELSE
                SELECT N'' AS Password;
            IF @RC <> 0
            BEGIN
                SET @I_ExceptionFieldName = N'MergeSN';
                RETURN -1;
            END
            RETURN 0;
        END

        /* ---------------- Undo：撤销合盘 ---------------- */
        IF @I_Sender = 'Undo'
        BEGIN
            IF @ExpectPwd = N''
               OR CONVERT(VARBINARY(200), @Password) <> CONVERT(VARBINARY(200), @ExpectPwd)
            BEGIN
                IF @ExpectPwd = N''
                    SET @I_ReturnMessage = N'ServerMessage:补印密码未配置，请联系管理员!';
                ELSE
                    SET @I_ReturnMessage = N'ServerMessage:密码错误，请检查!';
                SET @I_ExceptionFieldName = N'Password';
                SELECT N'' AS Password;
                RETURN -1;
            END

            IF @MergeSN = N''
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:请先扫描合盘大盘号!';
                SET @I_ExceptionFieldName = N'MergeSN';
                SELECT N'' AS Password;
                RETURN -1;
            END

            DECLARE @NowQty   DECIMAL(18,4);
            DECLARE @SubCount INT;

            SELECT @MergeId  = SMTReelMergeId,
                   @TotalQty = TotalQty
            FROM dbo.SMTReelMerge WITH (UPDLOCK, HOLDLOCK)
            WHERE MergeSN = @MergeSN AND ISNULL(IsCancel, 0) = 0;

            IF ISNULL(@MergeId, '') = ''
            BEGIN
                IF EXISTS (SELECT 1 FROM dbo.SMTReelMerge WITH (NOLOCK) WHERE MergeSN = @MergeSN)
                BEGIN
                    SET @I_ReturnMessage = N'ServerMessage:该合盘单已撤销，无需重复操作!';
                    SET @I_ExceptionFieldName = N'MergeSN';
                    SELECT N'' AS Password;
                END
                ELSE
                BEGIN
                    SET @I_ReturnMessage = N'ServerMessage:合盘大盘号不存在:' + @MergeSN;
                    SET @I_ExceptionFieldName = N'MergeSN';
                    SELECT N'' AS MergeSN, N'' AS Password;
                END
                RETURN -1;
            END

            SELECT @NowQty = LotQty
            FROM dbo.WW_RMInventory WITH (UPDLOCK, HOLDLOCK)
            WHERE LotSN = @MergeSN AND ISNULL(IsCancel, 0) = 0;

            IF ISNULL(@NowQty, 0) <> @TotalQty
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:合盘批号已被使用（当前数量 ' +
                    CONVERT(NVARCHAR(20), ISNULL(@NowQty, 0)) + N'，合盘数量 ' +
                    CONVERT(NVARCHAR(20), @TotalQty) + N'），不能撤销!';
                SET @I_ExceptionFieldName = N'MergeSN';
                SELECT N'' AS Password;
                RETURN -1;
            END

            UPDATE dbo.WW_RMInventory
            SET LotQty     = InventoryQty,
                IsCancel   = 0,
                ModifyDate = GETDATE()
            WHERE LotSN IN (
                    SELECT i.LotSN
                    FROM dbo.SMTReelMergeItem i WITH (NOLOCK)
                    WHERE i.SMTReelMergeId = @MergeId
                  )
              AND IsCancel = 1
              AND LotQty = 0
              AND InventoryQty > 0;

            SET @SubCount = @@ROWCOUNT;

            DECLARE @UndoDate DATETIME = GETDATE();

            DELETE FROM dbo.SMTReelMergeItem
            OUTPUT DELETED.SMTReelMergeItemId, DELETED.SMTReelMergeId,
                   @MergeSN, DELETED.LotSN, DELETED.LotQty,
                   @UndoDate, ISNULL(@I_OrBitUserId, ''),
                   ISNULL(@I_OrBitUserName, N''), ISNULL(@Operator, N'')
            INTO dbo.SMTReelMergeUndoLog
                (SMTReelMergeItemId, SMTReelMergeId, MergeSN, LotSN, LotQty,
                 UndoDate, UndoUserId, UndoUserName, UndoOperator)
            WHERE SMTReelMergeId = @MergeId;

            DELETE FROM dbo.WW_RMInventory
            WHERE LotSN = @MergeSN
              AND ISNULL(IsCancel, 0) = 0
              AND LotQty = @TotalQty
              AND ISNULL(Remark, N'') = N'SMT合盘';

            DELETE FROM dbo.SMTReelMerge
            WHERE SMTReelMergeId = @MergeId;

            SELECT TOP 0
                   CAST('' AS NVARCHAR(50)) AS LotSN,
                   CAST(0 AS int) AS LotQty,
                   CAST('' AS NVARCHAR(10)) AS Status,
                   CAST(NULL AS DATETIME) AS CreateDate;

            SELECT N'' AS MergeSN,
                   N'' AS ProductName,
                   N'' AS ProductDescription,
                   N'0' AS ReelCount,
                   N'0.0000' AS TotalQty,
                   N'' AS Password;

            SET @I_ReturnMessage = N'ServerMessage:已删除合盘，还原 ' +
                CONVERT(NVARCHAR(10), @SubCount) + N' 盘，批号 ' + @MergeSN + N' 已删除';
            RETURN 0;
        END

        SET @I_ReturnMessage = N'ServerMessage:未知操作:' + ISNULL(@I_Sender, N'');
        RETURN -1;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            N'Txn_SMTReelMergeReprintTxn', N'SQL_EXCEPTION', N'CATCH', N'补印/撤销异常',
            ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        SET @I_ExceptionFieldName = N'ScanSN';
        IF @I_Sender IN (N'Reprint', N'Undo', N'OK', N'ScanOK')
            SELECT N'' AS Password;
        RETURN -1;
    END CATCH
END

GO
DECLARE @MergeId CHAR(12) = 'SRMG000000SN';
DECLARE @MergeSN NVARCHAR(50) = N'RDTC010000131854';
DECLARE @Password NVARCHAR(50);
DECLARE @RC INT;
DECLARE @Message NVARCHAR(MAX);
DECLARE @Expected TABLE (ItemId CHAR(12), LotSN NVARCHAR(50), LotQty DECIMAL(18,4));

SELECT @Password = LTRIM(RTRIM(ParameterValue))
FROM dbo.SysParameter
WHERE ParameterName = N'SMTReelMergeReprintPwd';

INSERT INTO @Expected
SELECT SMTReelMergeItemId, LotSN, LotQty
FROM dbo.SMTReelMergeItem
WHERE SMTReelMergeId = @MergeId;

IF (SELECT COUNT(*) FROM @Expected) <> 2 OR ISNULL(@Password, N'') = N''
    THROW 51000, 'Undo fixture missing or changed', 1;

EXEC @RC = dbo.Txn_SMTReelMergeReprintTxn
    @I_Sender='Undo', @MergeSN=@MergeSN, @Password=N'', @I_ReturnMessage=@Message OUTPUT;
IF @RC <> -1 OR EXISTS (SELECT 1 FROM dbo.SMTReelMergeUndoLog WHERE MergeSN=@MergeSN)
    THROW 51000, 'Wrong password should leave no undo log', 1;

EXEC @RC = dbo.Txn_SMTReelMergeReprintTxn
    @I_Sender='Undo', @MergeSN=@MergeSN, @Password=@Password, @I_ReturnMessage=@Message OUTPUT,
    @I_OrBitUserId='TESTUNDO0001', @I_OrBitUserName=N'Undo test', @Operator=N'TEST';
IF @RC <> 0
    THROW 51000, @Message, 1;

IF (SELECT COUNT(*) FROM dbo.SMTReelMergeUndoLog WHERE MergeSN=@MergeSN) <> 2
   OR EXISTS (
       SELECT ItemId, LotSN, LotQty FROM @Expected
       EXCEPT
       SELECT SMTReelMergeItemId, LotSN, LotQty FROM dbo.SMTReelMergeUndoLog
       WHERE MergeSN=@MergeSN AND SMTReelMergeId=@MergeId
         AND UndoUserId='TESTUNDO0001' AND UndoUserName=N'Undo test' AND UndoOperator=N'TEST'
   )
   OR EXISTS (SELECT 1 FROM dbo.SMTReelMerge WHERE SMTReelMergeId=@MergeId)
   OR EXISTS (SELECT 1 FROM dbo.SMTReelMergeItem WHERE SMTReelMergeId=@MergeId)
   OR EXISTS (SELECT 1 FROM dbo.WW_RMInventory WHERE LotSN=@MergeSN)
   OR EXISTS (
       SELECT 1 FROM @Expected e WHERE NOT EXISTS (
           SELECT 1 FROM dbo.WW_RMInventory w WHERE w.LotSN=e.LotSN AND w.IsCancel=0 AND w.LotQty=e.LotQty
       )
   )
    THROW 51000, 'Undo log, deletion or stock restoration mismatch', 1;

EXEC @RC = dbo.Txn_SMTReelMergeReprintTxn
    @I_Sender='Undo', @MergeSN=@MergeSN, @Password=@Password, @I_ReturnMessage=@Message OUTPUT;
IF @RC <> -1 OR (SELECT COUNT(*) FROM dbo.SMTReelMergeUndoLog WHERE MergeSN=@MergeSN) <> 2
    THROW 51000, 'Repeated undo must not add audit rows', 1;
