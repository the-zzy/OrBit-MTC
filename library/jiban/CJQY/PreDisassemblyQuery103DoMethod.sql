-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
CREATE PROCEDURE [dbo].[PreDisassemblyQuery103DoMethod] 
	-- Add the parameters for the stored procedure here
	@I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,      --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
	
	
    @FromDate DATETIME = NULL,
	--@PersonName NVARCHAR(30)='',
    @ToDate DATETIME = NULL,
	@personnumber NVARCHAR(50) ='',	
	--@ScanSN NVARCHAR(100) = '' ,
	@PREname NVARCHAR(50) ='',
	@soname NVARCHAR(50) =''
    --@ScanJMBSN NVARCHAR(100) = '' ,
    --@ScanDYBSN NVARCHAR(100) = '' ,
    --@ScanCOFSN NVARCHAR(100) = '' ,
    --@ScanYTBSN NVARCHAR(100) = '' 
AS
BEGIN

	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	 DECLARE 
		@CharEnter NVARCHAR(50)	= CHAR(13) + CHAR(10),
		@sql VARCHAR(4000)= '' ,
		--@CreateDate DATETIME,
        @EnterChar VARCHAR(5)= CHAR(10) + CHAR(13);

        SET @sql = @sql + '	SELECT  personnumber,prename,remakeqty,soname,palletsn,boxsn,lotsn,createdate
							 FROM  dbo.PreDisassemblyInfoCJ (NOLOCK)	WHERE 1=1 ';

        IF @PREname IS NOT NULL AND @PREname <>''
        SET @sql = @sql + ' AND PREname= ' + QUOTENAME(@PREname, '''') + @EnterChar;

		IF @personnumber IS NOT NULL AND @personnumber <>''
        SET @sql = @sql + ' AND personnumber= ' + QUOTENAME(@personnumber, '''') + @EnterChar;

		IF @soname IS NOT NULL AND @soname <>''
            SET @sql = @sql + ' AND soname= ' + QUOTENAME(@soname, '''') + @EnterChar;

        --IF @ScanSN IS NOT NULL AND @ScanSN <>''
        --    SET @sql = @sql + ' AND ScanSN= ' + QUOTENAME(@ScanSN, '''') + @EnterChar;

        IF @FromDate IS NOT NULL
            SET @sql = @sql + ' AND CreateDate>= ''' + CONVERT(VARCHAR(10), @FromDate, 120) + ''''+ @EnterChar;

        IF @ToDate IS NOT NULL
            SET @sql = @sql + ' AND CreateDate< ''' + CONVERT(VARCHAR(10), DATEADD(DAY, 1, @ToDate), 120) +'''' + @EnterChar;
	
		PRINT ( @sql );
        EXEC (@sql);

        RETURN 0;
END



