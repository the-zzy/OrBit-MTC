-- PDOT 移动盘点 PDA 网关入口过程（数码正式库 shuma-mes-prod）
-- 由 tasks/shuma-mes-prod/dev/pdot-pda-api/APIBP_PDOT_Gateway.sql 拆分而来，过程体未改。
-- 首次部署用 CREATE；对象已存在时把首行 CREATE 改为 ALTER。

SET NOCOUNT ON;
GO
CREATE PROCEDURE dbo.APIBP_PDOTInitQuery
    @Action         VARCHAR(10),
    @PDOperator     VARCHAR(20) = '',
    @QueryType      VARCHAR(20) = '',
    @StocktakeId    VARCHAR(12) = '',
    @DepartName     NVARCHAR(50) = '',
    @AssetsJson     NVARCHAR(MAX) = N'',
    @ReturnMessage  NVARCHAR(MAX) = '' OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @OperatorName    NVARCHAR(30) = N'';
    DECLARE @PlansJson       NVARCHAR(MAX) = N'[]';
    DECLARE @PDTypesJson     NVARCHAR(MAX) = N'[]';
    DECLARE @DepartmentsJson NVARCHAR(MAX) = N'[]';
    DECLARE @ListJson        NVARCHAR(MAX) = N'[]';
    DECLARE @ErrorMessage    NVARCHAR(4000);
    -- 工号在职校验开关：0=校验工号是否在职（正式环境口径）；1=联调临时跳过
    DECLARE @SkipOperatorCheck BIT = 0;

    BEGIN TRY
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        SET @Action = LOWER(LTRIM(RTRIM(ISNULL(@Action, ''))));
        SET @QueryType = LOWER(LTRIM(RTRIM(ISNULL(@QueryType, ''))));
        SET @PDOperator = LTRIM(RTRIM(ISNULL(@PDOperator, '')));
        SET @StocktakeId = LTRIM(RTRIM(ISNULL(@StocktakeId, '')));
        SET @DepartName = LTRIM(RTRIM(ISNULL(@DepartName, N'')));

        IF @Action = 'init'
        BEGIN
            IF @SkipOperatorCheck = 0
            BEGIN
                IF @PDOperator = ''
                BEGIN
                    SET @ErrorMessage = N'请输入盘点工号';
                    THROW 50001, @ErrorMessage, 1;
                END

                SELECT @OperatorName = PersonName
                FROM dbo.PersonInfo WITH (NOLOCK)
                WHERE PersonNumber = @PDOperator
                  AND IsActivity = 1;

                IF ISNULL(@OperatorName, N'') = N''
                BEGIN
                    SET @ErrorMessage = N'请输入有效的在职人员';
                    THROW 50002, @ErrorMessage, 1;
                END
            END

            SET @PlansJson = ISNULL((
                SELECT StocktakeId AS stocktakeId,
                       StocktakeDescription AS stocktakeDescription,
                       StocktakeName AS stocktakeName
                FROM dbo.Stocktake WITH (NOLOCK)
                WHERE StocktakeStatus IN ('10', '20')
                ORDER BY StocktakeId
                FOR JSON PATH), N'[]');

            SET @PDTypesJson = ISNULL((
                SELECT PdType AS pdType
                FROM (VALUES (N'自盘'), (N'复盘')) AS t(PdType)
                FOR JSON PATH), N'[]');

            SET @DepartmentsJson = ISNULL((
                SELECT IsSoftAsset AS departName
                FROM dbo.AssetDetail WITH (NOLOCK)
                WHERE Activer = 1
                  AND ISNULL(IsSoftAsset, N'') <> N''
                GROUP BY IsSoftAsset
                ORDER BY IsSoftAsset
                FOR JSON PATH), N'[]');

            SET @ReturnMessage = N'ServerMessage:初始化成功';
            SELECT @OperatorName AS operatorName,
                   @PlansJson AS plansJson,
                   @PDTypesJson AS pdTypesJson,
                   @DepartmentsJson AS departmentsJson,
                   @ListJson AS listJson,
                   @ReturnMessage AS returnMessage,
                   0 AS returnValue;
            RETURN 0;
        END

        IF @Action = 'query'
        BEGIN
            IF @QueryType NOT IN ('checked', 'unchecked', 'location', 'assets', 'operators')
            BEGIN
                SET @ErrorMessage = N'queryType 仅支持 checked、unchecked、location、assets、operators';
                THROW 50003, @ErrorMessage, 1;
            END

            IF @QueryType IN ('checked', 'unchecked', 'assets') AND @StocktakeId = ''
            BEGIN
                SET @ErrorMessage = N'请选择盘点计划';
                THROW 50004, @ErrorMessage, 1;
            END

            IF @QueryType = 'operators'
            BEGIN
                -- 人员下拉：pdOperator 作为搜索词；空搜索返回前 50 人
                SET @ListJson = ISNULL((
                    SELECT TOP 50 p.PersonNumber AS personNumber,
                           p.PersonName AS personName
                    FROM dbo.PersonInfo p WITH (NOLOCK)
                    WHERE p.IsActivity = 1
                      AND (@PDOperator = ''
                           OR p.PersonNumber LIKE @PDOperator + '%'
                           OR p.PersonName LIKE N'%' + @PDOperator + N'%')
                    ORDER BY p.PersonNumber
                    FOR JSON PATH), N'[]');
            END
            ELSE IF @QueryType = 'assets'
            BEGIN
                IF ISJSON(@AssetsJson) <> 1
                BEGIN
                    SET @ErrorMessage = N'assets 必须是 JSON 数组';
                    THROW 50030, @ErrorMessage, 1;
                END

                DECLARE @Requested TABLE
                (
                    RowNo      INT PRIMARY KEY,
                    AssetLotSN NVARCHAR(50),
                    Normalized NVARCHAR(50)
                );

                -- 设备码可能带前导 0；先去掉左侧 0，再参与“公司码+资产编号”归一
                INSERT INTO @Requested (RowNo, AssetLotSN, Normalized)
                SELECT TRY_CAST(j.[key] AS INT) + 1,
                       c.Code,
                       SUBSTRING(c.Code, PATINDEX('%[^0]%', c.Code + N'X'), 50)
                FROM OPENJSON(@AssetsJson) j
                CROSS APPLY (
                    SELECT UPPER(LTRIM(RTRIM(ISNULL(JSON_VALUE(j.value, '$.assetLotSN'), N'')))) AS Code
                ) c;

                IF NOT EXISTS (SELECT 1 FROM @Requested)
                BEGIN
                    SET @ErrorMessage = N'assets 至少包含一条资产条码';
                    THROW 50031, @ErrorMessage, 1;
                END
                IF (SELECT COUNT(*) FROM @Requested) > 100
                BEGIN
                    SET @ErrorMessage = N'assets 单次最多 100 条';
                    THROW 50032, @ErrorMessage, 1;
                END

                DECLARE @QueryFactoryName VARCHAR(100) = '';
                SELECT @QueryFactoryName = f.FactoryName
                FROM dbo.Stocktake s WITH (NOLOCK)
                INNER JOIN dbo.Factory f WITH (NOLOCK) ON f.FactoryId = s.FactoryId
                WHERE s.StocktakeId = @StocktakeId
                  AND s.StocktakeStatus IN ('10', '20');

                IF ISNULL(@QueryFactoryName, '') = ''
                BEGIN
                    SET @ErrorMessage = N'盘点计划不存在或已关闭';
                    THROW 50033, @ErrorMessage, 1;
                END

                SET @ListJson = ISNULL((
                    SELECT ISNULL(a.AssetNum, r.AssetLotSN) AS assetNum,
                           r.AssetLotSN AS assetLotSN,
                           a.Descriptionx AS description,
                           CASE
                               WHEN a.AssetNum IS NULL OR r.AssetLotSN = N'' THEN N'未匹配'
                               WHEN ISNULL(a.StocktakeId, '') = @StocktakeId THEN N'已盘点'
                               ELSE N'未盘点'
                           END AS status,
                           a.Roomer AS roomer,
                           a.IsSoftAsset AS isSoftAsset,
                           a.RunStauts AS runStatus,
                           b.LocationDescription AS location,
                           CAST(NULL AS NVARCHAR(50)) AS locationName,
                           CAST(NULL AS NVARCHAR(100)) AS locationDescription,
                           CAST(CASE WHEN a.AssetNum IS NOT NULL AND r.AssetLotSN <> N'' THEN 1 ELSE 0 END AS BIT) AS success,
                           CASE
                               WHEN r.AssetLotSN = N'' THEN N'资产条码不能为空'
                               WHEN a.AssetNum IS NULL THEN N'找不到有效资产编号[' + r.AssetLotSN + N']'
                               ELSE N''
                           END AS message
                    FROM @Requested r
                    OUTER APPLY (
                        SELECT TOP 1 d.AssetNum, d.Descriptionx, d.StocktakeId, d.Roomer,
                                     d.IsSoftAsset, d.RunStauts, d.ZoneCode
                        FROM dbo.AssetDetail d WITH (NOLOCK)
                        WHERE d.Activer = 1
                          AND d.Company = @QueryFactoryName
                          AND (
                                d.AssetNum = r.AssetLotSN
                             OR d.EquipmentNumber = r.AssetLotSN
                             OR d.AssetNum = r.Normalized
                             OR d.AssetNum = CASE
                                    WHEN r.Normalized LIKE @QueryFactoryName + '%'
                                    THEN SUBSTRING(r.Normalized, LEN(@QueryFactoryName) + 1, 50)
                                END
                          )
                        ORDER BY CASE
                                     WHEN d.AssetNum = r.AssetLotSN THEN 0
                                     WHEN d.EquipmentNumber = r.AssetLotSN THEN 1
                                     WHEN d.AssetNum = r.Normalized THEN 2
                                     ELSE 3
                                 END,
                                 d.AssetNum
                    ) a
                    LEFT JOIN dbo.Location b WITH (NOLOCK) ON b.LocationName = a.ZoneCode
                    ORDER BY r.RowNo
                    FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]');
            END
            ELSE IF @QueryType = 'checked'
            BEGIN
                SET @ListJson = ISNULL((
                    SELECT a.AssetNum AS assetNum,
                           a.Descriptionx AS description,
                           N'已盘点' AS status,
                           a.Roomer AS roomer,
                           a.IsSoftAsset AS isSoftAsset,
                           a.RunStauts AS runStatus,
                           b.LocationDescription AS location,
                           CAST(NULL AS NVARCHAR(50)) AS locationName,
                           CAST(NULL AS NVARCHAR(100)) AS locationDescription
                    FROM dbo.AssetDetail a WITH (NOLOCK)
                    LEFT JOIN dbo.Location b WITH (NOLOCK)
                      ON b.LocationName = a.ZoneCode
                    WHERE a.Activer = 1
                      AND ISNULL(a.StocktakeId, '') = @StocktakeId
                      AND (@DepartName = N'' OR a.IsSoftAsset = @DepartName)
                      AND (@PDOperator = '' OR ISNULL(a.Operator, '') = @PDOperator)
                    ORDER BY a.AssetNum
                    FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]');
            END
            ELSE IF @QueryType = 'unchecked'
            BEGIN
                SET @ListJson = ISNULL((
                    SELECT a.AssetNum AS assetNum,
                           a.Descriptionx AS description,
                           N'未盘点' AS status,
                           a.Roomer AS roomer,
                           a.IsSoftAsset AS isSoftAsset,
                           a.RunStauts AS runStatus,
                           b.LocationDescription AS location,
                           CAST(NULL AS NVARCHAR(50)) AS locationName,
                           CAST(NULL AS NVARCHAR(100)) AS locationDescription
                    FROM dbo.AssetDetail a WITH (NOLOCK)
                    LEFT JOIN dbo.Location b WITH (NOLOCK)
                      ON b.LocationName = a.ZoneCode
                    WHERE a.Activer = 1
                      AND ISNULL(a.StocktakeId, '') <> @StocktakeId
                      AND (@DepartName = N'' OR a.IsSoftAsset = @DepartName)
                    ORDER BY a.AssetNum
                    FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]');
            END
            ELSE
            BEGIN
                SET @ListJson = ISNULL((
                    SELECT CAST(NULL AS NVARCHAR(50)) AS assetNum,
                           CAST(NULL AS NVARCHAR(100)) AS description,
                           CAST(NULL AS NVARCHAR(10)) AS status,
                           CAST(NULL AS NVARCHAR(30)) AS roomer,
                           CAST(NULL AS NVARCHAR(50)) AS isSoftAsset,
                           CAST(NULL AS NVARCHAR(50)) AS runStatus,
                           CAST(NULL AS NVARCHAR(100)) AS location,
                           l.LocationName AS locationName,
                           l.LocationDescription AS locationDescription
                    FROM dbo.Location l WITH (NOLOCK)
                    WHERE l.DivisionId IN ('DIV10000000K', 'DIV10000000P', 'DIV1000000SX')
                    ORDER BY l.LocationName
                    FOR JSON PATH, INCLUDE_NULL_VALUES), N'[]');
            END

            SET @ReturnMessage = N'ServerMessage:查询成功';
            SELECT N'' AS operatorName,
                   N'[]' AS plansJson,
                   N'[]' AS pdTypesJson,
                   N'[]' AS departmentsJson,
                   @ListJson AS listJson,
                   @ReturnMessage AS returnMessage,
                   0 AS returnValue;
            RETURN 0;
        END

        SET @ErrorMessage = N'action 仅支持 init、query';
        THROW 50005, @ErrorMessage, 1;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        IF @ErrNum < 50000
        BEGIN
            INSERT INTO dbo.SqlProcedureIssueLog (
                ProcName, IssueType, StepCode, Message,
                ErrNumber, ErrLine, ErrMessage, OrBitUserId
            )
            VALUES (
                N'APIBP_PDOTInitQuery', N'SQL_EXCEPTION', N'CATCH',
                N'PDOT初始化查询异常', @ErrNum, @ErrLine, @ErrMsg, ''
            );
        END

        SET @ReturnMessage = N'ServerMessage:' + @ErrMsg;
        SELECT N'' AS operatorName,
               N'[]' AS plansJson,
               N'[]' AS pdTypesJson,
               N'[]' AS departmentsJson,
               N'[]' AS listJson,
               @ReturnMessage AS returnMessage,
               -1 AS returnValue;
        RETURN -1;
    END CATCH
END
GO
