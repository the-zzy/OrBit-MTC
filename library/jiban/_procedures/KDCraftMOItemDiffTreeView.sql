-- =============================================
-- Author:		<Wang RT>
-- Create date: <2023-10-11>
-- Description:	<获取_SampleProject导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[KDCraftMOItemDiffTreeView]
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @MOId CHAR(12) = '';

    DECLARE @MOName NVARCHAR(50) = '';
	DECLARE @MONameStr NVARCHAR(200) = '';

    DECLARE @MOQtyRequired DECIMAL(18, 4) = 0;

	DECLARE @TempMOName TABLE
	(
		MOId CHAR(12) DEFAULT '',
		MOName NVARCHAR(50) DEFAULT ''
	)

    DECLARE @TempMOItem TABLE
        (
          MOName NVARCHAR(50) DEFAULT '' ,
          MOItemId CHAR(12) DEFAULT '' ,
          ProductId CHAR(12) DEFAULT '' ,
          ItemQtyRequired DECIMAL(18, 4) DEFAULT 0 ,
          ProductName NVARCHAR(50) DEFAULT '' ,
          ProductDescription NVARCHAR(200) DEFAULT '' ,
          MOItemQtyRequired DECIMAL(18, 4) DEFAULT 0 ,
          MOProductName NVARCHAR(50) DEFAULT '' ,
          MOProductDescription NVARCHAR(200) DEFAULT ''
        );

    IF EXISTS ( SELECT  1
                FROM    dbo.KDCraftMOItem
                WHERE   KDCraftMOSettingId = @I_ParentPKId )
    BEGIN
        SELECT  @MOId = MOId, @MOQtyRequired = MOQtyRequired, @MONameStr = MONameStr
        FROM    dbo.KDCraftMOSetting
        WHERE   KDCraftMOSettingId = @I_ParentPKId;

        SELECT  @MOName = MOName
        FROM    dbo.MO
        WHERE   MOId = @MOId;

		INSERT INTO @TempMOName ( MOId, MOName )
		VALUES  ( @MOId, @MOName )

        INSERT  INTO @TempMOName ( MOId, MOName )
                SELECT  b.MOId, b.MOName
                FROM    dbo.ConvertParameterToTable(@MONameStr, ',') a
                INNER JOIN dbo.MO b ON b.MOName = '00' + a.parameter_Value
                LEFT JOIN @TempMOName c ON c.MOName = b.MOName
                WHERE   a.parameter_Value <> '' AND c.MOName IS NULL;

		INSERT  INTO @TempMOItem ( MOName, MOItemId, ProductId, ItemQtyRequired, ProductName, ProductDescription )
                SELECT  c.MOName, a.MOItemId, a.ProductId, a.ItemQtyRequired, b.prdname, b.ProductDescription
                FROM    dbo.KDCraftMOItem a
                INNER JOIN dbo.Product b ON b.ProductId = a.ProductId
				INNER JOIN dbo.MO c ON c.MOId = a.MOId
                WHERE   KDCraftMOSettingId = @I_ParentPKId;

        DECLARE cursor1 CURSOR
        FOR
        SELECT  MOId, MOName
        FROM    @TempMOName;
        OPEN cursor1;
        FETCH NEXT FROM cursor1
		INTO @MOId, @MOName;
        WHILE @@FETCH_STATUS = 0
        BEGIN 
	
            EXEC dbo.Sync_GetMOAndMOItem
                @MOName = @MOName;

			INSERT  INTO @TempMOItem ( MOName, MOItemId, ProductId, ItemQtyRequired, ProductName )
                SELECT  d.MOName, a.MOItemId, '', NULL, ''
                FROM    dbo.MOItem a
                LEFT JOIN @TempMOItem b ON b.MOItemId = a.MOItemId
                INNER JOIN dbo.Product c ON c.ProductId = a.ProductId
				INNER JOIN dbo.MO d ON d.MOId = a.MOId
                WHERE   a.MOId = @MOId AND a.LineSequence <> '0000' AND b.MOItemId IS NULL;
	
            FETCH NEXT FROM cursor1 
		INTO @MOId, @MOName;
        END;
        CLOSE cursor1;
        DEALLOCATE cursor1;

        UPDATE  a
        SET     a.MOItemQtyRequired = b.ItemQtyRequired, a.MOProductName = c.prdname,
                a.MOProductDescription = c.ProductDescription
        FROM    @TempMOItem a
        INNER JOIN dbo.MOItem b ON b.MOItemId = a.MOItemId
        INNER JOIN dbo.Product c ON c.ProductId = b.ProductId;

        UPDATE  a
        SET     a.MOProductName = c.prdname, a.MOItemQtyRequired = @MOQtyRequired * b.ItemQtyRequired
        FROM    @TempMOItem a
        INNER JOIN dbo.MOItem b ON b.MOItemId = a.MOItemId
        INNER JOIN dbo.Product c ON c.prdname = LEFT(b.MOItemText, 11)
        WHERE   b.ProductId = '';
    END;

    SELECT  MOName, IIF(ProductName <> MOProductName OR ItemQtyRequired <> MOItemQtyRequired, '有差异', '无差异') AS '差异', ProductName,
            ItemQtyRequired, ProductDescription, MOProductName AS '工单物料品号', MOItemQtyRequired AS '工单需求数量',
            MOProductDescription AS '工单物料描述',
            IIF(ProductName <> MOProductName OR ItemQtyRequired <> MOItemQtyRequired, '[RowColor:Y4Z]', '[RowColor:YDZ]')
            AS ColorControlId
    FROM    @TempMOItem
    ORDER BY 差异 DESC, MOItemId ASC;

    RETURN 0;

END;


