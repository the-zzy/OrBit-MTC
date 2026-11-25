

-- =============================================
-- Author:		<MrTan>
-- Create date: <2022.02.22>
-- Description:	基板中兴首件前后管控
-- =============================================
CREATE PROCEDURE [dbo].[PDA_FirstToConfirmSoNameScan]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_SourcePKId CHAR(12) = '' ,			--执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数	
    @InputNumber NVARCHAR(50) = '' ,
    @WorkShop NVARCHAR(50) = ''
	--@MoId CHAR(12) =''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

		

    IF ISNULL(@WorkShop, '') NOT IN ( 'SMT', 'DIP' )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:	生产车间必须是SMT或者DIP' + @WorkShop;
        SET @I_ExceptionFieldName = 'InputNumber';
        RETURN -1;
    END;


    DECLARE @ConfirmStuas NVARCHAR(50) = '' ,
        @FirstToConfirmId CHAR(12)= '' ,
        @MOId CHAR(12) = '' ,
        @SoName NVARCHAR(50) = '0' ,
        @MoName NVARCHAR(50) = '' ,
        @MOQtyRequired DECIMAL(18, 3)= 0 ,
        @prdname NVARCHAR(50) = '' ,
        @WorkcenterName NVARCHAR(50) = '' ,
        @SiteName NVARCHAR(50) = '';
    IF ISNULL(@WorkShop, '') = 'SMT'
    BEGIN
        SET @SiteName = 'SMT';
        DECLARE @STR1 NVARCHAR(50) = '' ,
            @STR2 NVARCHAR(50) = '';
        SET @STR1 = [dbo].[fn_GetSplitOfIndex](@InputNumber, '/', 1);
        SET @MoName = '00' + [dbo].[fn_GetSplitOfIndex](@STR1, '-', 0);


        SELECT TOP 1
                @SoName = SOName, @MOId = MOId
        FROM    dbo.MO m WITH ( NOLOCK )
        INNER JOIN dbo.Product p WITH ( NOLOCK ) ON p.ProductId = m.ProductId
        WHERE   MOName = @MoName;

    END;
    ELSE
    BEGIN
        SELECT  @MoName = m.MOName, @SoName = m.SOName
        FROM    dbo.Lot l WITH ( NOLOCK )
        INNER JOIN dbo.MO m WITH ( NOLOCK ) ON m.MOId = l.MOId
        WHERE   LotSN = @InputNumber;

        SELECT TOP 1
                @MoName = MOName, @MOQtyRequired = m.MOQtyRequired, @prdname = p.prdname, @SiteName = s.SiteName,
                @WorkcenterName = WorkcenterName
        FROM    dbo.Lot l WITH ( NOLOCK )
        INNER JOIN dbo.Workcenter w WITH ( NOLOCK ) ON w.WorkcenterId = l.WorkcenterId
        INNER JOIN dbo.Site s WITH ( NOLOCK ) ON s.SiteId = w.SiteId
        INNER JOIN dbo.MO m WITH ( NOLOCK ) ON m.MOId = l.MOId
        INNER JOIN dbo.Product p WITH ( NOLOCK ) ON p.ProductId = m.ProductId
        WHERE   l.LotSN = @InputNumber;

    END;

    SELECT TOP 1
            @ConfirmStuas = ConfirmStuas, @FirstToConfirmId = FirstToConfirmId
    FROM    FirstToConfirm WITH ( NOLOCK )
    WHERE   MoName = @MoName; 
	    
		

		--SELECT * FROM dbo.Customer WHERE CustomerDescription LIKE'%中兴%'
		
    IF NOT EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.SO WITH ( NOLOCK )
                    WHERE   SOName = @SoName AND CustomerId IN ( 'CUS1000002LM', 'CUS1000002MI' ) )
    BEGIN
        SELECT  '' InputNumber;
        SET @I_ReturnMessage = 'ServerMessage:该批号非中兴客户' + @MoName;
        RETURN -1;
    END;
		
    IF ISNULL(@FirstToConfirmId, '') = ''
    BEGIN
			
        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.Lot WITH ( NOLOCK )
                    WHERE   LotSN = @InputNumber )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:当前扫描条码对应工单号【' + ISNULL(@MoName, '') + '】在首件确认功能上线前已启动，若要做首件，请重新启动批号';
            RETURN -1;
        END;
    END;

					
    IF ISNULL(@ConfirmStuas, '') = '30'
    BEGIN
        SELECT  '' InputNumber;
        SET @I_ReturnMessage = 'ServerMessage:该批号用户已检查确认，请勿重复操作!';
        RETURN -1;
    END;



    IF ISNULL(@ConfirmStuas, '') = '20'
    BEGIN
        UPDATE  FirstToConfirm
        SET     ConfirmStuas = '30', Operator = @I_OrBitUserName, OperatorConfirmTime = GETDATE()
        WHERE   MoName = @MoName;
    END;
    ELSE
    BEGIN
						
        SELECT  '' InputNumber;
        SET @I_ReturnMessage = 'ServerMessage:该批号未启动，请先启动批号!';
        RETURN -1;
    END;

    SELECT  '' AS InputNumber, @MoName AS MOName, ISNULL(@MOQtyRequired, 0) AS LotQty, @prdname AS ProductName,
            @SiteName AS WorkShop, @WorkcenterName AS WorkcenterName, @I_OrBitUserName AS PersonNumber;
		

    SET @I_ReturnMessage = 'ServerMessage:批号首件确认成功，请继续!';
		

    RETURN 0;    
END;














