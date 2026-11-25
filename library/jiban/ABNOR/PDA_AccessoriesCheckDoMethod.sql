-- =============================================
-- Author：		<LZH>
-- Create date：<2024.11.13>
-- Description：	物料核对(辅料)
-- =============================================
CREATE PROCEDURE [dbo].[PDA_AccessoriesCheckDoMethod]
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
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @PersonNumber NVARCHAR(30) = '' , --员工工号
    @MOName NVARCHAR(50) = '' ,
    @ScanSN NVARCHAR(200) = '',
    @MachineNumber NVARCHAR(50) = '',
    @WorkcenterName NVARCHAR(50) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
   
    DECLARE @MOId CHAR(12);
    DECLARE @WorkcenterId CHAR(12);
    DECLARE @ProductId CHAR(12);
    DECLARE @ProductName NVARCHAR(50);
   	DECLARE @ProductDescription NVARCHAR(500);
    DECLARE @DIPQCCheckId CHAR(12);
   
    IF EXISTS (
    	SELECT 1
    	FROM Workcenter_Machine
    	WHERE MachineNumber = @ScanSN
    )
    BEGIN
	    SELECT TOP 1
                @MOName = RIGHT(b.MOName, 10), @WorkcenterName = c.WorkcenterName
        FROM    dbo.AccessoryFeeding a ( NOLOCK )
        LEFT JOIN dbo.MO b ( NOLOCK ) ON a.MOId = b.MOId
        LEFT JOIN dbo.Workcenter c ON a.WorkcenterId = c.WorkcenterId
        LEFT JOIN dbo.Workcenter_Machine d ON c.WorkcenterId = d.WorkcenterId
        WHERE   a.CreateDate > GETDATE() -1
		AND d.MachineNumber = @MachineNumber
        ORDER BY a.CreateDate DESC;

        SELECT  @MOName AS MOName, @WorkcenterName AS WorkcenterName, @ScanSN AS MachineNumber,  '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:获取工单成功！';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN 0;
	END
	
	IF LEN(@MOName) = 10
		SET @MOName = '00'  + @MOName;

    IF @I_Sender = 'Tab'
    BEGIN
        SELECT  @MachineNumber AS MachineNumber, @MOName AS MOName, '' AS ProductName;
        SET @I_ExceptionFieldName = 'SlotNO';
        RETURN 0;
    END;

    IF NOT EXISTS ( 
    	SELECT  1
        FROM    dbo.PersonInfo WITH(NOLOCK)
        WHERE   PersonNumber = @PersonNumber 
    )
    BEGIN
        SELECT  '' AS PersonNumber;
        SET @I_ReturnMessage = 'ServerMessage:工号[' + ISNULL(@PersonNumber, '') + ']无效，请输入有效操作员工号！';
        SET @I_ExceptionFieldName = 'PersonNumber';
        RETURN -1;
    END; 

    IF NOT EXISTS ( 
    	SELECT  1
	    FROM    dbo.MO WITH(NOLOCK)
	    WHERE   MOName = @MOName 
    )
    BEGIN
        SELECT  '' AS MOName;
        SET @I_ReturnMessage = 'ServerMessage:输入有效工单号！请检查';
        SET @I_ExceptionFieldName = 'MOName';
        RETURN -1;
    END; 
   
    IF NOT EXISTS (
    	SELECT 1
    	FROM WW_RMInventory WITH (NOLOCK)
    	WHERE LotSN = @ScanSN
    )
    BEGIN
	    SELECT '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:扫描非物料批号，请检查!' + @ScanSN;
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
	END
   
    SELECT @MOId = MOId FROM MO WHERE MOName = @MOName;

	--获取工作中心编号
    SELECT  @WorkcenterId = WorkcenterId
    FROM    dbo.Workcenter_Machine WITH ( NOLOCK )
    WHERE   MachineNumber = @MachineNumber;
   
    SELECT @ProductId = b.ProductId, @ProductName = b.prdname, @ProductDescription = b.ProductDescription
    FROM WW_RMInventory a WITH (NOLOCK)
    INNER JOIN Product b WITH (NOLOCK) ON a.ProductId = b.ProductId
    WHERE a.LotSN = @ScanSN; 
	
	IF NOT EXISTS (
		SELECT 1 
		FROM AccessoryFeeding
		WHERE MOId = @MOId
		AND WorkcenterId = @WorkcenterId
		AND AccessoryBarcodeScan = @ScanSN
		AND IsCancel = 0
	)
	BEGIN
		SELECT '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:物料【未上料】, 检查不通过！';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
	END 
		

	EXEC SysGetObjectPKId
        '' ,
   		'DIPQCCheck' ,
        @DIPQCCheckId OUTPUT; --申请主键
        
    INSERT  INTO DIPQCCheck ( DIPQCCheckId, MOId, LotSN, ProductId, MachineNumber, SLotNO, WorkcenterId, QCCheckFlag,
                              QCCheckUser, QCCheckDate )
    VALUES  ( @DIPQCCheckId, @MOId, @ScanSN, @ProductId, @MachineNumber, '', @WorkcenterId, 1, @PersonNumber, GETDATE() );

    SELECT  '' AS ScanSN, @ProductName AS ProductName;
    SET @I_ReturnMessage = 'ServerMessage:辅料核对正确!请继续扫描!';
    SET @I_ExceptionFieldName = 'ScanSN';
    RETURN 0;
END;
