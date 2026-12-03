CREATE PROCEDURE [dbo].[BurningVehicleInfoQueryDoMethod] 
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数

 
    @SoName NVARCHAR(50) = '',
    @MoName NVARCHAR(50) = '',
    @PrdName NVARCHAR(50) = '',
    @LotSN NVARCHAR(50) = '',
    @BurnNO NVARCHAR(50) = '',
    @StartDate DATE = NULL,
    @EndDate DATE = NULL

AS 
BEGIN
    SET NOCOUNT ON;
    
    -- Check if at least one parameter has a value
    IF (COALESCE(@SoName, '') = '' 
        AND COALESCE(@MoName, '') = '' 
        AND COALESCE(@PrdName, '') = '' 
        AND COALESCE(@LotSN, '') = '' 
        AND COALESCE(@BurnNO, '') = '' 
        AND @StartDate IS NULL 
        AND @EndDate IS NULL)
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请输入至少一个查询参数！';
        RETURN -1;
    END
    
    DECLARE @SQL NVARCHAR(MAX);
    DECLARE @WhereClause NVARCHAR(MAX) = '';
    
    -- Build the WHERE clause based on provided parameters
    IF COALESCE(@SoName, '') <> ''
        SET @WhereClause = @WhereClause + ' AND mo.SoName LIKE ''%' + REPLACE(@SoName, '''', '''''') + '%''';
    
    IF COALESCE(@MoName, '') <> ''
        SET @WhereClause = @WhereClause + ' AND mo.MoName LIKE ''%' + REPLACE(@MoName, '''', '''''') + '%''';
    
    IF COALESCE(@PrdName, '') <> ''
        SET @WhereClause = @WhereClause + ' AND p.PrdName LIKE ''%' + REPLACE(@PrdName, '''', '''''') + '%''';
    
    IF COALESCE(@LotSN, '') <> ''
        SET @WhereClause = @WhereClause + ' AND bvi.LotSN LIKE ''%' + REPLACE(@LotSN, '''', '''''') + '%''';
    
    IF COALESCE(@BurnNO, '') <> ''
        SET @WhereClause = @WhereClause + ' AND bvi.BurnNo LIKE ''%' + REPLACE(@BurnNO, '''', '''''') + '%''';
    
    IF @StartDate IS NOT NULL
        SET @WhereClause = @WhereClause + ' AND bvi.BindDate >= @StartDate';
    
    IF @EndDate IS NOT NULL
        SET @WhereClause = @WhereClause + ' AND bvi.BindDate <= @EndDate';
    
    -- Remove the initial ' AND ' if WHERE clause exists
    IF LEN(@WhereClause) > 0
        SET @WhereClause = ' WHERE ' + SUBSTRING(@WhereClause, 6, LEN(@WhereClause));
    
    -- Build the complete SQL query
    SET @SQL = N'
    SELECT  
        p.PrdName,
        mo.SoName, 
        mo.MoName,
        bvi.BurnNo,
        bvi.LotSN,
        bvi.BindDate as [绑定时间],
        bvi.ReleaseDate as [解绑时间],
        bvi.PersonNumber
    FROM 
        BurningVehicleInfo bvi
        INNER JOIN Lot l ON bvi.LotSN = l.LotSN
        INNER JOIN Mo mo ON l.MoId = mo.MoId
        INNER JOIN Product p ON mo.ProductId = p.ProductId
    ' + @WhereClause;
    
    -- Execute the dynamic SQL with parameters
    EXEC sp_executesql @SQL, 
        N'@SoName NVARCHAR(50), @MoName NVARCHAR(50), @PrdName NVARCHAR(50), @LotSN NVARCHAR(50), @BurnNO NVARCHAR(50), @StartDate DATE, @EndDate DATE',
        @SoName, @MoName, @PrdName, @LotSN, @BurnNO, @StartDate, @EndDate;
END
