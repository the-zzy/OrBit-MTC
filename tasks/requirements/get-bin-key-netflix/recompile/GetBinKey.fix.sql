
-- =============================================
-- Author:		<Billy>
-- Create date: <2019.03.04>
-- Description:	获取Bin Key 文件 / 更新 Bin Key文件状态

--declare @returnValue int=9,@ReturnMessage nvarchar(max)=''
--exec  @returnValue=[dbo].[GetBinKey] 
--    @ReturnMessage=@ReturnMessage output,
--	@flat =0,                    ---0=获取，1=提交结果
--	@Operator ='1001773',          --员工号
--	@LotSN ='222222',        
--	@keyName ='KEYMASTER',             --批号
--	@deviceId ='sandang'
--select @returnValue as returnValue,@ReturnMessage as ReturnMessage

--SELECT IsUse, KeyValue,KeyFileName,* FROM   BinKey
--update BinKey set IsUse=0

-- =============================================
ALTER PROCEDURE [dbo].[GetBinKey]
    @ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @flat INT = 9 ,                    ---0=获取，1=提交结果
    @Operator NVARCHAR(50) = '' ,          --员工号
    @LotSN NVARCHAR(50) = '' ,
    @keyName NVARCHAR(50) = '' ,             --批号
    @deviceId NVARCHAR(50) = '' ,
    @PID NVARCHAR(20) = '' ,    --PID add by 2019.11.26
    @DivisionType VARCHAR(20) = ''  -- DivisionType = @DivisionType AND  添加部门区分条件 Add by Wang AL 2020.03.06 
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	
    DECLARE @BinKeyId CHAR(12)= '';

    DECLARE @relLotSN NVARCHAR(50) = '';  --真实LotSN  --处理LotSN  原因此种机型在SN号中已经存在了MAC地址  例如：515C68860M06/1050014081-00023/8C:6D:50:F4:69:96  modify For 2019.08.28
    DECLARE @groupId NVARCHAR(100) = '';
    DECLARE @StrLike NVARCHAR(200) = '';
    DECLARE @StrSQL NVARCHAR(200) = '';
    DECLARE @OrderName NVARCHAR(50) = '';
    DECLARE @ProductName NVARCHAR(50) = '';
    DECLARE @MD5Code NVARCHAR(4000) = '';

    DECLARE @IsUse BIT = 0;

    DECLARE @BinkeyInfo TABLE
        (
          BinKeyId CHAR(12) ,
          KeyValue VARBINARY(MAX) ,
          KeyFileName NVARCHAR(50) ,
          MD5Code VARCHAR(150) ,
          SwVersion NVARCHAR(50) DEFAULT ''
        );

    IF ISNULL(@LotSN, '') = ''
    BEGIN
        SET @ReturnMessage = 'ServerMessage:SN号不可以为空,请检查!';
        RETURN -1;
    END;

    IF ISNULL(@DivisionType, '') = ''
    BEGIN
        SET @DivisionType = 'DIP'; 
    END; 

	---从SN上面区分是否为海尔机型 2020.01.02
    IF LEN(@LotSN) < 5
    BEGIN
        SET @ReturnMessage = 'ServerMessage:SN号长度不合法,请检查!';
        RETURN -1;
    END;

    IF ISNULL(@LotSN, '') = 'TEST20220808'
    BEGIN
  
        SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
        FROM    BinKey WITH ( NOLOCK )
        WHERE   BinKeyId = '0000007A-51D';

        SET @ReturnMessage = 'ServerMessage:SN111,请检查!';

        RETURN 9; 
    END; 

    IF LEFT(@LotSN, 5) = 'HAIER'
    BEGIN
		--海尔取key方式： 
		--declare @returnValue int=9,@ReturnMessage nvarchar(max)=''
		--exec  @returnValue=[dbo].[GetBinKey] 
		-- @ReturnMessage=@ReturnMessage output,
		--	@flat =0,                    ---0=获取，1=提交结果
		--	@Operator ='1001773',          --员工号
		--	@LotSN ='HAIER222222',         --HAIER+LOTSN
		--	@keyName ='WIDEVINE',             --KeyName
		--	@deviceId ='hanyang'
		--select @returnValue as returnValue,@ReturnMessage as ReturnMessage

        SET @relLotSN = SUBSTRING(@LotSN, 6, LEN(@LotSN) - 5);
		---取Key
        IF ISNULL(@flat, 0) = 0
        BEGIN
            IF ISNULL(@deviceId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:Device ID 不可以为空,请检查!';
                RETURN -1;
            END;

            IF ISNULL(@keyName, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:Key Name 不可以为空,请检查ABC!';
                RETURN -1;
            END;
			
            IF ISNULL(@keyName, '') NOT IN ( 'WIDEVINE', 'NETFLIX', 'NETFLIX_AES' )
            BEGIN
                SET @ReturnMessage = 'ServerMessage:Key Name 只能是[WIDEVINE][NETFLIX][NETFLIX_AES],请检查!';
                RETURN -1;
            END;

            IF ISNULL(@keyName, '') = 'WIDEVINE'
            BEGIN
                IF NOT EXISTS ( SELECT  1
                                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = @deviceId AND IsCancel = 0 AND IsUse = 0 AND ISNULL(LotSN,
                                                                                                        '') = '' )
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:服务器不存在Device ID[' + @deviceId + '] 的 Key Name [' + @keyName + ']bin文件,请检查E!';
                    RETURN -1;
                END;
                SELECT TOP 1
                        @BinKeyId = BinKeyId
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = @deviceId AND IsCancel = 0 AND IsUse = 0; 

                UPDATE  BinKey
                SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
                WHERE   BinKeyId = @BinKeyId;
				-- 返回结果
                SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
                FROM    BinKey WITH ( NOLOCK )
                WHERE   BinKeyId = @BinKeyId;
				
                SET @ReturnMessage = '获取文件成功!';

                RETURN 0;
            END;

            IF ISNULL(@keyName, '') IN ( 'NETFLIX', 'NETFLIX_AES' )
            BEGIN
				 --- NETFLIX 为一组，3个文件
                IF ISNULL(@deviceId, '') <> '' AND NOT EXISTS ( SELECT  1
                                                                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName )
                                                                                      NOLOCK )
                                                                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = @deviceId AND IsCancel = 0 AND IsUse = 0 AND ISNULL(LotSN,
                                                                                                        '') = '' )
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:服务器不存在Device ID[' + @deviceId + '] 的 Key Name [' + @keyName + ']bin文件,请检查A!';
                    RETURN -1;
                END;


                IF ISNULL(@PID, '') <> '' AND NOT EXISTS ( SELECT   1
                                                           FROM     BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName )
                                                                                  NOLOCK )
                                                           WHERE    DivisionType = @DivisionType AND KeyName = @keyName AND PID = @PID AND IsCancel = 0 AND IsUse = 0 AND ISNULL(LotSN,
                                                                                                        '') = '' )
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:服务器不存在PID[' + @PID + '] 的 Key Name [' + @keyName + ']bin文件,请检查!';
                    RETURN -1;
                END;
 
                SELECT  @groupId = ISNULL(GroupFlat, '')
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = @deviceId AND IsCancel = 0 AND IsUse = 0 AND ISNULL(LotSN,
                                                                                                        '') = '';
                UPDATE  BinKey
                SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
                WHERE   DivisionType = @DivisionType AND GroupFlat = @groupId AND IsCancel = 0;
					
                SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType  
                --AND KeyName = @keyName AND Device = @deviceId 
                        AND GroupFlat = @groupId AND IsCancel = 0 AND KeyFileName <> 'idfile';
				
                SET @ReturnMessage = 'ServerMessage:获取文件成功!';

                RETURN 0;
            END;

            RETURN 0;
        END;

		--更新
        IF ISNULL(@flat, 0) = 1
        BEGIN
            IF ISNULL(@keyName, '') = 'WIDEVINE'
            BEGIN
                SELECT  @BinKeyId = ISNULL(BinKeyId, '')
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = @deviceId AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;
                IF ISNULL(@BinKeyId, '') = ''
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的Device ID[' + @deviceId + ']的bin文件取用记录,请检查!';
                    RETURN -1;
                END;
                UPDATE  BinKey
                SET     IsUse = 1
                WHERE   BinKeyId = @BinKeyId;   --将文件标识为 已使用状态
                SET @ReturnMessage = 'ServerMessage:提交成功,请检查!';

                RETURN 0;
            END;

            IF ISNULL(@keyName, '') IN ( 'NETFLIX', 'NETFLIX_AES' )
            BEGIN
                SELECT  @groupId = ISNULL(GroupFlat, '')
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = @deviceId AND IsCancel = 0 AND IsUse = 2 AND ISNULL(LotSN,
                                                                                                        '') = @relLotSN; 
                IF ISNULL(@groupId, '') = ''
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的bin文件取用记录,请检查!';
                    RETURN -1;
                END;
                UPDATE  BinKey
                SET     IsUse = 1, UseOperator = @Operator, UseDateTime = GETDATE()
                WHERE   DivisionType = @DivisionType AND GroupFlat = @groupId;   --将文件标识为 已使用状态
                SET @ReturnMessage = 'ServerMessage:提交成功,请检查!';
                RETURN 0;
            END;
        END;
    END;

	--获取真实LotSN号
	-- 下面的方面获取太慢， 优化方法 Add by Wang AL 2020.03.27
    --SET @StrLike = @LotSN + '%';
    --SELECT  @relLotSN = LotSN
    --FROM    Lot(NOLOCK)
    --WHERE   LotSN LIKE @StrLike AND SUBSTRING(LotSN, 0, LEN(LotSN) - 17) = @LotSN;

    IF CHARINDEX('_', @LotSN) > 0
        SET @LotSN = REPLACE(@LotSN, '_', '/');

    IF ISNULL(@keyName, '') = ''
    BEGIN
        SET @ReturnMessage = 'ServerMessage:Key Name 不可以为空,请检查!';
        RETURN -1;
    END;

    IF @keyName IN ( 'T-CON', 'T-CON1', 'B-CON' )
    BEGIN
        SET @relLotSN = dbo.ConvertStrToClumn(@LotSN, '/', 1);
    END;
    ELSE
    BEGIN
        SET @StrLike = @LotSN;
        SET @StrSQL = 'SELECT  @relLotSN = LotSN FROM  Lot WITH (NOLOCK) WHERE LotSN LIKE ' + QUOTENAME(@StrLike, '''');

        EXEC sp_executesql
            @StrSQL ,
            N'@relLotSN NVARCHAR(100) OUT' ,
            @relLotSN OUTPUT;
    END;
	
    IF ISNULL(@relLotSN, '') = '' AND @keyName NOT IN ( 'GAMMA', 'WHITEBALANCE', 'ATV_Order_Test_Config', 'ATV_Order_GetSysKey_Config' )
    BEGIN
        SELECT  @relLotSN = CustSN, @IsUse = IsUse
        FROM    dbo.SyncTVMacInfoItem(NOLOCK)
        WHERE   CustSN = @LotSN;

        IF @IsUse = 1
        BEGIN 		   
            SET @ReturnMessage = 'ServerMessage:批号已使用， 请检查！';
            RETURN -1;
        END;

        IF ISNULL(@relLotSN, '') = ''
        BEGIN 		   
            SET @ReturnMessage = 'ServerMessage:批号在系统中不存在， 请检查！';
            RETURN -1;
        END;
        ELSE
            SET @DivisionType = 'TV';
    END;

    IF ISNULL(@flat, 9) NOT IN ( 0, 1 )
    BEGIN
        SET @ReturnMessage = 'ServerMessage:状态标识规则错误[0=获取,1=提交],请检查!';
        RETURN -1;
    END;

    IF ISNULL(@flat, 0) = 0
    BEGIN
		--- 如果是 KeyName=KEYMASTER 或 WIDEVINE = WIDEVINE   deviceId 则为必须传入值  NETFLIX 也必须传入 deviceId update For 2019.09.27
		--- 如果是CI Key也必须传入 DeviceId

		--- NETFLIX 后续不需要传入 DeviceId 直接用 2KODM,2KOEM,4KODM,4KOEM 进行获取  update 2019.11.26 

        IF ISNULL(@keyName,'') IN ( 'GAMMA', 'WHITEBALANCE', 'ATV_Order_Test_Config', 'ATV_Order_GetSysKey_Config' )
        BEGIN
            IF EXISTS ( SELECT  OrderFieldSettingId
                        FROM    dbo.OrderFieldSetting WITH ( NOLOCK )
                        WHERE   OrderName = @LotSN )
            BEGIN 
                SET @OrderName = LEFT(@LotSN, 10);
            END; 
            ELSE
            BEGIN 
                SELECT  @OrderName = LEFT(OrderName, 10)
                FROM    dbo.Lot WITH ( NOLOCK )
                WHERE   LotSN = @LotSN;
            END;
           
            IF ISNULL(@OrderName, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:订单 [' + @LotSN + ']无效,请检查!';
                RETURN -1;
            END;

            IF EXISTS ( SELECT  BinKeyId
                        FROM    BinKey WITH ( NOLOCK )
                        WHERE   DivisionType = @DivisionType AND OrderName = @OrderName AND KeyName = @keyName )
            BEGIN 
                SELECT TOP 1
                        @BinKeyId = BinKeyId
                FROM    BinKey WITH ( INDEX ( IX_Division_OrderName_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND OrderName = @OrderName AND KeyName = @keyName
                ORDER BY CreateDate DESC;
					-- modify For 2019.08.28  记录真实的LotSN号
         
					-- 返回结果
                SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
                FROM    BinKey WITH ( NOLOCK )
                WHERE   BinKeyId = @BinKeyId;
                SET @ReturnMessage = '获取文件成功!';

                RETURN 0;	
            END;
            ELSE
            BEGIN
                SET @ReturnMessage = 'ServerMessage:服务器不存在Key Name [' + @keyName + ']的文件,请检查AB!';
                RETURN -1;
            END;	
        END; 
       
	   -- 新增的KeyName，
	   /*
	    NOVATEK72696新方案试产在即，需要新增如下六种KeyName 信息如下:
		1、HDCP14 7269 439  
		2、HDCP22 7269 439  
		3、ULPK POTK HD 7269 0439  
        直接加在IN里面就好 
	   */
        IF ISNULL(@keyName, '') IN ( 'T950_CI+KEY', 'HDCP14_VIZIO', 'HDCP22_VIZIO', 'ULPK_POTK_2K_VIZIO',
                                     'ULPK_POTK_4K_VIZIO', 'HDCP14_5586', 'HDCP22_5586', 'ULPK_POTK_5586', 'HDCP14_9016',
                                     'HDCP22_9016', 'HDCP14_5586F', 'HDCP22_5586F', 'ULPK_POTK_5586F', 'TIVO_HDCP14',
                                     'TIVO_HDCP22', 'TIVO_SECURITY', 'ATV_5.0_CIKEY', 'ATV_5.0_CIECPKEY',
                                     'ULPK_POTK_5586_1359', 'ULPK_POTK_5586_1369', 'TIVO_T9508_HDCP14',
                                     'TIVO_T9508_SECURITY' ,'HDCP14_5586F_136C', 'HDCP22_5586F_136C','ULPK_POTK_5586_136C','ULPK_POTK_HD_7269_1439',
									 'HDCP14_7269_439','HDCP22_7269_439','ULPK_POTK_HD_7269_0439','ULPK_POTK_FHD_7269_0439','ULPK_POTK_FHD_7269_1439',
									 'ELEMENT_T966D5_HDCP14','ELEMENT_T966D5_HDCP22','ELEMENT_T966D5_SECURITY') 
									 OR @keyName LIKE 'Thomson%'
								 OR @keyName LIKE 'ULPK_POTK_HD%'
        BEGIN
	        /*BEGIN TRY
	        	INSERT  INTO dbo.locktable ( lockflag, locktime )
        		VALUES  ( @KeyName, GETDATE());
	        END TRY
    		BEGIN CATCH
    			INSERT InterfaceExecLog(ItemName, LogContent, RunId) 
            	VALUES ('GetBinKey_Lock', @KeyName, @relLotSN)
    		
		        SET @ReturnMessage = 'MES:此操作正在执行中,KeyName:' + @KeyName + '，已被锁定, 请重试!';
		        RETURN -1;
    		END CATCH;*/
	        
            IF EXISTS ( SELECT  1
                        FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                        WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN )
            BEGIN
                SELECT  @BinKeyId = BinKeyId
                FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN; 
            END;
            ELSE
            BEGIN
                SELECT TOP 1
                        @BinKeyId = BinKeyId
                FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0;          
            END;
           
            IF ISNULL(@BinKeyId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:服务器不存在 Key Name [' + @keyName + ']bin文件,请检查AB!';
                RETURN -1;
            END;           
            
            IF EXISTS ( SELECT  1
                        FROM    dbo.BinKey
                        WHERE   BinKeyId = @BinKeyId AND IsUse = 2 AND LotSN <> @relLotSN )
            BEGIN
                INSERT  InterfaceExecLog ( ItemName, LogContent, RunId )
                VALUES  ( 'GetBinKey_Lock2', @keyName, @relLotSN );
	            
                SET @ReturnMessage = 'ServerMessage:Key获取失败，请重试!';
                RETURN -1;
            END;           
            
            UPDATE  dbo.BinKey
            SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
            WHERE   BinKeyId = @BinKeyId AND ISNULL(LotSN, '') = '';
           
            IF NOT EXISTS ( SELECT  1
                            FROM    dbo.BinKey
                            WHERE   KeyName = @keyName AND LotSN = @relLotSN AND IsUse = 2 )
            BEGIN
                INSERT  InterfaceExecLog ( ItemName, LogContent, RunId )
                VALUES  ( 'GetBinKey_Lock3', @keyName, @relLotSN );
	            
                SET @ReturnMessage = 'ServerMessage:Key获取失败，请重试!';
                RETURN -1;
            END;

            --DELETE locktable WHERE lockflag = @KeyName;
	       
			-- 返回结果
            SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
            FROM    BinKey WITH ( NOLOCK )
            WHERE   BinKeyId = @BinKeyId;
           
            INSERT  InterfaceExecLog ( ItemName, LogContent, RunId )
            VALUES  ( @LotSN, @keyName, @BinKeyId );

            SET @ReturnMessage = 'ServerMessage:获取文件成功!';

            RETURN 0;
        END;

		IF ISNULL(@keyName,'') NOT IN ( 'NETFLIX', 'NETFLIX_AES' ) AND ISNULL(@keyName,'') LIKE '%NETFLIX' 
		BEGIN
            IF NOT EXISTS ( SELECT  1
                            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0 AND LotSN = '' AND KeyFileName <> 'idfile' )
            BEGIN
                SET @ReturnMessage = 'ServerMessage:服务器不存在Device ID[sadang]或[bangbae] 的 Key Name [' + @keyName + '/' + @DivisionType + '/' + @PID + ']bin文件,请检查D!';
                RETURN -1;
            END;

            IF EXISTS ( SELECT  1
                        FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                        WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse <> 0 AND LotSN = @relLotSN )
            BEGIN
                SELECT  @groupId = ISNULL(GroupFlat, '')
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse <> 0 AND LotSN = @relLotSN AND KeyFileName <> 'idfile';
            END;
            ELSE
            BEGIN
                SELECT  @groupId = ISNULL(GroupFlat, '')
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0 AND LotSN = '' AND KeyFileName <> 'idfile';
            END;
               
				-- modify For 2019.08.28  记录真实的LotSN号
            UPDATE  BinKey
            SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsUse = 0 AND GroupFlat = @groupId AND IsCancel = 0
            OPTION (RECOMPILE);
					
            PRINT 'AAA';

            SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
            FROM    dbo.BinKey WITH ( NOLOCK )
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND GroupFlat = @groupId AND IsCancel = 0 AND KeyFileName <> 'idfile';
            SET @ReturnMessage = 'ServerMessage:获取文件成功!';
                

            RETURN 0;
		END;

        IF ISNULL(@keyName, '') LIKE 'MTC_REF%'
        BEGIN
	        /*BEGIN TRY
	        	INSERT  INTO dbo.locktable ( lockflag, locktime )
        		VALUES  ( @KeyName, GETDATE());
	        END TRY
    		BEGIN CATCH
    			INSERT InterfaceExecLog(ItemName, LogContent, RunId) 
            	VALUES ('GetBinKey_Lock', @KeyName, @relLotSN)
    		
		        SET @ReturnMessage = 'MES:此操作正在执行中,KeyName:' + @KeyName + '，已被锁定, 请重试!';
		        RETURN -1;
    		END CATCH;*/
	        
            IF EXISTS ( SELECT  1
                        FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                        WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN )
            BEGIN
                SELECT  @BinKeyId = BinKeyId
                FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN; 
            END;
            ELSE
            BEGIN
                SELECT TOP 1
                        @BinKeyId = BinKeyId
                FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0;          
            END;
           
            IF ISNULL(@BinKeyId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:服务器不存在 Key Name [' + @keyName + ']bin文件,请检查AB!';
                RETURN -1;
            END;           
            
            IF EXISTS ( SELECT  1
                        FROM    dbo.BinKey
                        WHERE   BinKeyId = @BinKeyId AND IsUse = 2 AND LotSN <> @relLotSN )
            BEGIN
                INSERT  InterfaceExecLog ( ItemName, LogContent, RunId )
                VALUES  ( 'GetBinKey_Lock2', @keyName, @relLotSN );
	            
                SET @ReturnMessage = 'ServerMessage:Key获取失败，请重试!';
                RETURN -1;
            END;           
            
            UPDATE  dbo.BinKey
            SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
            WHERE   BinKeyId = @BinKeyId AND ISNULL(LotSN, '') = '';
           
            IF NOT EXISTS ( SELECT  1
                            FROM    dbo.BinKey
                            WHERE   KeyName = @keyName AND LotSN = @relLotSN AND IsUse = 2 )
            BEGIN
                INSERT  InterfaceExecLog ( ItemName, LogContent, RunId )
                VALUES  ( 'GetBinKey_Lock3', @keyName, @relLotSN );
	            
                SET @ReturnMessage = 'ServerMessage:Key获取失败，请重试!';
                RETURN -1;
            END;

            --DELETE locktable WHERE lockflag = @KeyName;
	       
			-- 返回结果
            SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
            FROM    BinKey WITH ( NOLOCK )
            WHERE   BinKeyId = @BinKeyId;
           
            INSERT  InterfaceExecLog ( ItemName, LogContent, RunId )
            VALUES  ( @LotSN, @keyName, @BinKeyId );

            SET @ReturnMessage = 'ServerMessage:获取文件成功!';

            RETURN 0;
        END;

		-- 增加五种CI KEY
        IF ISNULL(@keyName, '') IN ( 'CI_PLUS_1.4_ATV_A', 'CI_PLUS_2.0_ATV', 'CI_PLUS_ECP_2.0_ATV', 'CI_PLUS_2.0_ATV_A',
                                     'CI_PLUS_ECP_2.0_ATV_A' )
        BEGIN
            IF NOT EXISTS ( SELECT  1
                            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0 )
            BEGIN
                SET @ReturnMessage = 'ServerMessage:服务器不存在 Key Name [' + @keyName + ']bin文件,请检查AB!';
                RETURN -1;
            END;

            SELECT TOP 1
                    @BinKeyId = BinKeyId
            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0; 
					-- modify For 2019.08.28  记录真实的LotSN号
            UPDATE  BinKey
            SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
            WHERE   BinKeyId = @BinKeyId;
					-- 返回结果
            SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
            FROM    BinKey WITH ( NOLOCK )
            WHERE   BinKeyId = @BinKeyId;

            SET @ReturnMessage = 'ServerMessage:获取文件成功!';

            RETURN 0;
        END;
       
        IF ISNULL(@keyName, '') IN ( 'T-CON', 'T-CON1', 'B-CON' )
        BEGIN
            SELECT  @ProductName = dbo.[ConvertStrToClumn](@relLotSN, '/', 1);

            IF EXISTS ( SELECT  1
                        FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                        WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Product = @ProductName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN )
            BEGIN
                SELECT  @groupId = ISNULL(GroupFlat, '')
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Product = @ProductName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;	           
            END;
            ELSE
            BEGIN
                SELECT  @groupId = ISNULL(GroupFlat, '')
                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Product = @ProductName AND IsCancel = 0 AND IsUse = 0;	        
            END;

            IF ISNULL(@groupId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:服务器不存在 Key Name [' + @keyName + '/' + @ProductName + ']bin文件,请检查AB!';
                RETURN -1;
            END;
            
            UPDATE  BinKey
            SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
            WHERE   KeyName = @keyName AND Product = @ProductName AND GroupFlat = @groupId AND IsCancel = 0; 

            INSERT  INTO @BinkeyInfo ( BinKeyId, KeyValue, KeyFileName, MD5Code, SwVersion )
                    SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code, SwVersion
                    FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_KeyName_DivisionType ) NOLOCK )
                    WHERE   KeyName = @keyName AND Product = @ProductName AND GroupFlat = @groupId AND IsCancel = 0
                    ORDER BY BinKeyId;

            SELECT  @MD5Code = ISNULL(@MD5Code, '') + MD5Code + ';'
            FROM    @BinkeyInfo
            ORDER BY BinKeyId;
            
            SET @MD5Code = LEFT(@MD5Code, LEN(@MD5Code) - 1);
	       
			-- 返回结果
            SELECT  BinKeyId, KeyValue, KeyFileName, @MD5Code AS MD5Code, SwVersion
            FROM    @BinkeyInfo
            ORDER BY BinKeyId;
            PRINT 'HHH' + CONVERT(VARCHAR(20), GETDATE(), 120);
            SET @ReturnMessage = 'ServerMessage:获取文件成功!';

            RETURN 0;
        END;

        -- 增加VIZIO Key
        /*IF ISNULL(@keyName, '') IN ( )
        BEGIN
            IF NOT EXISTS ( SELECT  1
                            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0 )
            BEGIN
                SET @ReturnMessage = '服务器不存在 Key Name [' + @keyName + ']bin文件,请检查AB!';
                RETURN -1;
            END;
           
            IF EXISTS ( SELECT  1
                        FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
             WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 1 AND LotSN = @relLotSN )
            BEGIN
                SET @ReturnMessage = '该批号已经完成 [' + @keyName + ']烧录,请检查!';
                RETURN -1;
 END;
           
            -- 将之前获取的置为无效
            UPDATE  dbo.BinKey
            SET     IsCancel = 1
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN; 

            SELECT TOP 1
                    @BinKeyId = BinKeyId
            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE  DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0; 
           
            UPDATE  BinKey
      SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
            WHERE   BinKeyId = @BinKeyId;
           
			-- 返回结果
            SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
            FROM    BinKey WITH ( NOLOCK )
            WHERE   BinKeyId = @BinKeyId;

            SET @ReturnMessage = '获取文件成功!';

            RETURN 0;
        END;*/

        IF ISNULL(@keyName, '') IN ( 'HDCP14_9010', 'HDCP22_9010', 'HDCP14_9011', 'HDCP14_T950', 'HDCP14_T964',
                                     'HDCP22_T964', 'CI_PLUS_ECP_T9646', 'CI_T9646' )
        BEGIN
            IF EXISTS ( SELECT  BinKeyId
                        FROM    BinKey WITH ( NOLOCK )
                        WHERE   LotSN = @relLotSN AND KeyName = @keyName )
            BEGIN 
                SELECT TOP 1
                        @BinKeyId = BinKeyId
                FROM    BinKey WITH ( NOLOCK )
                WHERE   LotSN = @relLotSN AND KeyName = @keyName; 
            END;
            ELSE
            BEGIN 
                SELECT TOP 1
                        @BinKeyId = BinKeyId
                FROM    BinKey WITH ( NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0
                OPTION  ( RECOMPILE ); 
            END; 

            --IF NOT EXISTS ( SELECT  1
            --                FROM    BinKey WITH ( NOLOCK )
            --                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0 )
            --BEGIN
            --    SET @ReturnMessage = '服务器不存在 Key Name [' + @keyName + ']bin文件,请检查AB!';
            --    RETURN -1;
            --END;

            IF ISNULL(@BinKeyId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的bin文件,请检查!';
                RETURN -1;
            END;

			-- modify For 2019.08.28  记录真实的LotSN号
            UPDATE  BinKey
            SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE(), @MD5Code = MD5Code
            WHERE   BinKeyId = @BinKeyId;

					-- 返回结果
            SELECT  '[' + @keyName + '/' + MD5Code + ']' AS BinKeyId, KeyValue, KeyFileName, MD5Code
            FROM    BinKey WITH ( NOLOCK )
            WHERE   BinKeyId = @BinKeyId;

            SET @ReturnMessage = 'ServerMessage:获取文件成功!MD5Code[' + ISNULL(@MD5Code, '') + ']';
           

            RETURN 0;
        END;
		
        IF @keyName IN ( 'KEYMASTER', 'WIDEVINE', 'CI' )
        BEGIN
            IF ISNULL(@deviceId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:KEY MASTER,WIDEVINE,NETFLIX,NETFLIX_AES,CI 时 Device ID 不可以为空,请检查!';
                RETURN -1;
            END;

			---- add by 2019.11.23
            IF ISNULL(@keyName, '') = 'CI'
            BEGIN
				---sadang 和 bangbae为同一种类型
				---komagome 和 tabata 为同一种类型
                IF ISNULL(@deviceId, '') IN ( 'sadang', 'bangbae', 'bruno', 'shilin' )
                BEGIN
                    IF NOT EXISTS ( SELECT  1
                                    FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                                    WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device IN ( 'sadang',
                                                                                                        'bangbae',
                                                                                                        'bruno',
                                                                                                        'shilin' ) AND IsCancel = 0 AND IsUse = 0 AND LotSN = '' )
                    BEGIN
                        SET @ReturnMessage = 'ServerMessage:服务器不存在Device ID[' + @deviceId + '] 的 Key Name [' + @keyName + ']bin文件,请检查B!';
                        RETURN -1;
                    END;
			
                    SELECT TOP 1
                            @BinKeyId = BinKeyId
                    FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                    WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device IN ( 'sadang', 'bangbae',
                                                                                                'bruno', 'shilin' ) AND IsCancel = 0 AND IsUse = 0; 
					-- modify For 2019.08.28  记录真实的LotSN号
                    UPDATE  BinKey
                    SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
                    WHERE   BinKeyId = @BinKeyId;
					-- 返回结果
                    SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
                    FROM    BinKey WITH ( NOLOCK )
                    WHERE   BinKeyId = @BinKeyId;
                    SET @ReturnMessage = 'ServerMessage:获取文件成功!';

                    RETURN 0;
                END;
                ELSE
                    IF ISNULL(@deviceId, '') IN ( 'komagome', 'tabata', 'expo', 'tennoji', 'kaitak' )
                    BEGIN
                        IF NOT EXISTS ( SELECT  1
                                        FROM    BinKey WITH ( NOLOCK )
                                        WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device IN (
                                                'komagome', 'tabata' ) AND IsCancel = 0 AND IsUse = 0 AND LotSN = '' )
                        BEGIN
                            SET @ReturnMessage = 'ServerMessage:服务器不存在Device ID[' + @deviceId + '] 的 Key Name [' + @keyName + ']bin文件,请检查C!';
                            RETURN -1;
                        END;
                    
                        SELECT TOP 1
                                @BinKeyId = BinKeyId
                        FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                        WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device IN ( 'komagome', 'tabata',
                                                                                                    'expo', 'tennoji',
                                                                                                    'kaitak' ) AND IsCancel = 0 AND IsUse = 0; 
                        UPDATE  BinKey
                        SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
                        WHERE   BinKeyId = @BinKeyId;
                        
						-- 返回结果
                        SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
                        FROM    BinKey WITH ( NOLOCK )
                        WHERE   BinKeyId = @BinKeyId;
                        SET @ReturnMessage = 'ServerMessage:获取文件成功!';                   


                        RETURN 0;			
                    END; 
                    ELSE
                    BEGIN
                        SET @ReturnMessage = 'ServerMessage:请求的Device ID[' + @deviceId + '] 不正确,请检查!';
                        RETURN -1;
                    END;

       
            END;

			--NETFLIX 也必须传入 deviceId update For 2019.09.27 
			--if ISNULL(@keyName,'')='NETFLIX'  ---须要按组返回文件    
			--begin
			--	-- sadang 和 bangbae 为同一种类型
			--	-- komagome 和 tabata 为同一种类型
			--	-- seocho 为一种类型
			--	-- sugamo 为一种类型
			--	if ISNULL(@deviceId,'') in ('sadang','bangbae')
			--	begin
			--		if not exists(select 1 from BinKey where KeyName=@keyName and Device in ('sadang','bangbae') and IsCancel=0 and IsUse=0 and ISNULL(LotSN,'')='' and lower(KeyFileName)<>'idfile')
			--		begin
			--			set @ReturnMessage='服务器不存在Device ID[sadang]或[bangbae] 的 Key Name ['+@keyName+']bin文件,请检查!'
			--			return -1
			--		end

			--		select @groupId=ISNULL(GroupFlat,'') from BinKey where  KeyName=@keyName and Device in ('sadang','bangbae') and IsCancel=0 and IsUse=0 and ISNULL(LotSN,'')='' and lower(KeyFileName)<>'idfile'
			--		-- modify For 2019.08.28  记录真实的LotSN号
			--		update BinKey set IsUse=2,LotSN=@relLotSN,UseOperator=@Operator,UseDateTime=GETDATE() where GroupFlat=@groupId and IsCancel=0
					
			--		SELECT BinKeyId,KeyValue,KeyFileName FROM  BinKey where GroupFlat=@groupId and IsCancel=0 and lower(KeyFileName)<>'idfile'
			--		set @ReturnMessage='获取文件成功!'

			--		return 0
			--	end
			--	else if ISNULL(@deviceId,'') in ('komagome','tabata')
			--	begin
			--		if not exists(select 1 from BinKey where KeyName=@keyName and Device in ('komagome','tabata') and IsCancel=0 and IsUse=0 and ISNULL(LotSN,'')='' and lower(KeyFileName)<>'idfile')
			--		begin
			--			set @ReturnMessage='服务器不存在Device ID[komagome]或[tabata] 的 Key Name ['+@keyName+']bin文件,请检查!'
			--			return -1
			--		end

			--		select @groupId=ISNULL(GroupFlat,'') from BinKey where  KeyName=@keyName and Device in ('komagome','tabata') and IsCancel=0 and IsUse=0 and ISNULL(LotSN,'')='' and lower(KeyFileName)<>'idfile'
			--		-- modify For 2019.08.28  记录真实的LotSN号
			--		update BinKey set IsUse=2,LotSN=@relLotSN,UseOperator=@Operator,UseDateTime=GETDATE() where GroupFlat=@groupId and IsCancel=0
					
			--		SELECT BinKeyId,KeyValue,KeyFileName FROM  BinKey where GroupFlat=@groupId and IsCancel=0 and lower(KeyFileName)<>'idfile'
			--		set @ReturnMessage='获取文件成功!'

			--		return 0
			--	end
			--	else
			--	begin
			--		if not exists(select 1 from BinKey where KeyName=@keyName and Device=@deviceId and IsCancel=0 and IsUse=0 and ISNULL(LotSN,'')='' and lower(KeyFileName)<>'idfile')
			--		begin
			--			set @ReturnMessage='服务器不存在Device ID['+@deviceId+'] 的 Key Name ['+@keyName+']bin文件,请检查!'
			--			return -1
			--		end

			--		select @groupId=ISNULL(GroupFlat,'') from BinKey where  KeyName=@keyName and Device=@deviceId and IsCancel=0 and IsUse=0 and ISNULL(LotSN,'')='' and lower(KeyFileName)<>'idfile'
			--		-- modify For 2019.08.28  记录真实的LotSN号
			--		update BinKey set IsUse=2,LotSN=@relLotSN,UseOperator=@Operator,UseDateTime=GETDATE() where GroupFlat=@groupId and IsCancel=0
					
			--		SELECT BinKeyId,KeyValue,KeyFileName FROM  BinKey where GroupFlat=@groupId and IsCancel=0 and lower(KeyFileName)<>'idfile'
			--		set @ReturnMessage='获取文件成功!'

			--		return 0
			--	end
			--end

			--获取 Bin二进制文件数据，及文件名称
            IF NOT EXISTS ( SELECT  1
                            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = @deviceId AND IsCancel = 0 AND IsUse = 0 )
            BEGIN
                SET @ReturnMessage = 'ServerMessage:服务器不存在Key Name [' + @keyName + ']的Device ID[' + @deviceId + ']的bin文件,请检查!';
                RETURN -1;
            END;

            SELECT TOP 1
                    @BinKeyId = BinKeyId
            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = @deviceId AND IsCancel = 0 AND IsUse = 0; 
			-- modify For 2019.08.28  记录真实的LotSN号
            UPDATE  BinKey
            SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
            WHERE   BinKeyId = @BinKeyId;
			-- 返回结果
            SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
            FROM    BinKey WITH ( NOLOCK )
            WHERE   BinKeyId = @BinKeyId;
            SET @ReturnMessage = '获取文件成功!';

            RETURN 0;
        END;
        ELSE
            IF @keyName IN ( 'NETFLIX', 'NETFLIX_AES' )
            BEGIN
		     	--- NETFLIX 后续不需要传入 DeviceId 直接用 2KODM,2KOEM,4KODM,4KOEM 进行获取  update 2019.11.26 
                IF ISNULL(@PID, '') = ''
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:获取 [' + @keyName + ']  时 PID 不可以为空,请检查!';
                    RETURN -1;
                END;

                IF NOT EXISTS ( SELECT  1
                                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND PID = @PID AND IsCancel = 0 AND IsUse = 0 AND LotSN = '' AND KeyFileName <> 'idfile' )
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:服务器不存在Device ID[sadang]或[bangbae] 的 Key Name [' + @keyName + '/' + @DivisionType + '/' + @PID + ']bin文件,请检查D!';
                    RETURN -1;
                END;
                
                IF EXISTS ( SELECT  1
                            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND PID = @PID AND IsCancel = 0 AND IsUse <> 0 AND LotSN = @relLotSN )
                BEGIN
                    SELECT  @groupId = ISNULL(GroupFlat, '')
                    FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                    WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND PID = @PID AND IsCancel = 0 AND IsUse <> 0 AND LotSN = @relLotSN AND KeyFileName <> 'idfile';
                END;
                ELSE
                BEGIN
                    SELECT  @groupId = ISNULL(GroupFlat, '')
                    FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                    WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND PID = @PID AND IsCancel = 0 AND IsUse = 0 AND LotSN = '' AND KeyFileName <> 'idfile';
                END;
               
				-- modify For 2019.08.28  记录真实的LotSN号
                UPDATE  BinKey
                SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND PID = @PID AND IsUse = 0 AND GroupFlat = @groupId AND IsCancel = 0;
					
				PRINT 'AAA'

                SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
                FROM    dbo.BinKey WITH ( NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND PID = @PID AND GroupFlat = @groupId AND IsCancel = 0 AND KeyFileName <> 'idfile';
                SET @ReturnMessage = 'ServerMessage:获取文件成功!';
               
                DELETE  locktable
                WHERE   lockflag = @keyName;

                RETURN 0;
            END;
            ELSE
            BEGIN
                IF ISNULL(@keyName, '') = 'HDCP14MI'
                BEGIN
				--获取 Bin二进制文件数据，及文件名称
                    IF EXISTS ( SELECT  1
                                FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND Device = 'mits58' AND IsCancel = 0 AND IsUse = 0 )
                    BEGIN
			 --   if ISNULL(@keyName,'')='NETFLIX'  ---须要按组返回文件    --NETFLIX 也必须传入，所以这里取消 deviceId update For 2019.09.27 
				--begin
				--	select @groupId=ISNULL(GroupFlat,'') from BinKey where  KeyName=@keyName and IsCancel=0 and IsUse=0 and ISNULL(LotSN,'')='' and lower(KeyFileName)<>'idfile'
				--	-- modify For 2019.08.28  记录真实的LotSN号
				--	update BinKey set IsUse=2,LotSN=@relLotSN,UseOperator=@Operator,UseDateTime=GETDATE() where GroupFlat=@groupId and IsCancel=0
				--	SELECT BinKeyId,KeyValue,KeyFileName FROM  BinKey where GroupFlat=@groupId and IsCancel=0 and lower(KeyFileName)<>'idfile'
				--	set @ReturnMessage='获取文件成功!'
				--	return 0
				--end
				--else
				--begin  
                        SELECT TOP 1
                                @BinKeyId = BinKeyId
                        FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                        WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0;
						-- modify For 2019.08.28  记录真实的LotSN号
                        UPDATE  BinKey
                        SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
                        WHERE   BinKeyId = @BinKeyId;
						-- 返回结果
                        SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
                        FROM    BinKey WITH ( NOLOCK )
                        WHERE   BinKeyId = @BinKeyId;
                        SET @ReturnMessage = 'ServerMessage:获取文件成功!';

                        RETURN 0;
				--end
                    END;
                    ELSE
                    BEGIN
                        SET @ReturnMessage = 'ServerMessage:服务器不存在Key Name [' + @keyName + ']的bin文件,请检查!';
                        RETURN -1;
                    END;		
                END; 
                ELSE
                BEGIN
					PRINT 'MTC_REF_3.0_EXPO_NETFLIX'
                    PRINT 'AAA' + '/' + @DivisionType + '/' + @keyName;
					--获取 Bin二进制文件数据，及文件名称
                    IF EXISTS ( SELECT TOP 1
                                        BinKeyId
                                FROM    BinKey WITH ( INDEX ( IX_BinKey_KeyName_DivisionType ) NOLOCK )
                                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0 )
                    BEGIN
						
								 --   if ISNULL(@keyName,'')='NETFLIX'  ---须要按组返回文件    --NETFLIX 也必须传入，所以这里取消 deviceId update For 2019.09.27 
								--begin
								--	select @groupId=ISNULL(GroupFlat,'') from BinKey where  KeyName=@keyName and IsCancel=0 and IsUse=0 and ISNULL(LotSN,'')='' and lower(KeyFileName)<>'idfile'
								--	-- modify For 2019.08.28  记录真实的LotSN号
								--	update BinKey set IsUse=2,LotSN=@relLotSN,UseOperator=@Operator,UseDateTime=GETDATE() where GroupFlat=@groupId and IsCancel=0
								--	SELECT BinKeyId,KeyValue,KeyFileName FROM  BinKey where GroupFlat=@groupId and IsCancel=0 and lower(KeyFileName)<>'idfile'
								--	set @ReturnMessage='获取文件成功!'
								--	return 0
								--end
								--else
								--begin   

                        SELECT TOP 1
                                @BinKeyId = BinKeyId
                        FROM    BinKey WITH ( INDEX ( IX_BinKey_KeyName_DivisionType ) NOLOCK )
                        WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 0;
					-- modify For 2019.08.28  记录真实的LotSN号
                        UPDATE  BinKey
                        SET     IsUse = 2, LotSN = @relLotSN, UseOperator = @Operator, UseDateTime = GETDATE()
                        WHERE   BinKeyId = @BinKeyId;
						PRINT 'AAB'
					-- 返回结果
                        SELECT  BinKeyId, KeyValue, KeyFileName, MD5Code
                        FROM    BinKey WITH ( NOLOCK )
                        WHERE   BinKeyId = @BinKeyId;
                        SET @ReturnMessage = '获取文件成功!';


                        RETURN 0;
				--end
                    END;
                    ELSE
                    BEGIN
                        SET @ReturnMessage = 'ServerMessage:服务器不存在Key Name [' + @keyName + ']的bin文件,请检查!';
                        RETURN -1;
                    END;		
                END; 
            END;
    END;

    IF ISNULL(@flat, 0) = 1
    BEGIN
        IF ISNULL(@keyName, '') IN ( 'CI_PLUS_1.4_ATV_A', 'CI_PLUS_2.0_ATV', 'CI_PLUS_ECP_2.0_ATV', 'CI_PLUS_2.0_ATV_A',
                                     'CI_PLUS_ECP_2.0_ATV_A', 'HDCP14_VIZIO', 'HDCP22_VIZIO', 'ULPK_POTK_2K_VIZIO',
                                     'ULPK_POTK_4K_VIZIO', 'T950_CI+KEY', 'HDCP14_9016', 'HDCP22_9016',
                                     'TIVO_T9508_HDCP14', 'TIVO_T9508_SECURITY' )
        BEGIN
            SELECT  @BinKeyId = ISNULL(BinKeyId, '')
            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;

            IF ISNULL(@BinKeyId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的bin文件取用记录,请检查!';
                RETURN -1;
            END;

            UPDATE  BinKey
            SET     IsUse = 1
            WHERE   BinKeyId = @BinKeyId;   --将文件标识为 已使用状态

            SET @ReturnMessage = 'ServerMessage:使用状态已提交成功!';
            RETURN 0;

        END; 

		IF ISNULL(@keyName,'') NOT IN ( 'NETFLIX', 'NETFLIX_AES' ) AND ISNULL(@keyName,'') LIKE '%NETFLIX' 
		BEGIN
            SELECT  @groupId = ISNULL(GroupFlat, '')
            FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;
			 
            IF ISNULL(@groupId, '') = ''
            BEGIN
                SELECT  @BinKeyId = ISNULL(BinKeyId, '')
                FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;

                IF ISNULL(@BinKeyId, '') = ''
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的bin文件取用记录,请检查!';
                    RETURN -1;
                END;

                UPDATE  dbo.BinKey
                SET     IsUse = 1, UseOperator = @Operator, UseDateTime = GETDATE()
                WHERE   BinKeyId = @BinKeyId;   --将文件标识为 已使用状态
            END;
            ELSE
            BEGIN
                UPDATE  dbo.BinKey
                SET     IsUse = 1, UseOperator = @Operator, UseDateTime = GETDATE()
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND GroupFlat = @groupId;   --将文件标识为 已使用状态
            END;
		END;

		IF ISNULL(@keyName, '') LIKE 'MTC_REF_%'
        BEGIN
            SELECT  @BinKeyId = ISNULL(BinKeyId, '')
            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;

            IF ISNULL(@BinKeyId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的bin文件取用记录,请检查!';
                RETURN -1;
            END;

            UPDATE  BinKey
            SET     IsUse = 1
            WHERE   BinKeyId = @BinKeyId;   --将文件标识为 已使用状态

            SET @ReturnMessage = 'ServerMessage:使用状态已提交成功!';
            RETURN 0;

        END; 

        IF ISNULL(@keyName, '') IN ( 'HDCP14_9010', 'HDCP22_9010', 'HDCP14_9011', 'HDCP14_T950', 'HDCP14_T964',
                                     'HDCP22_T964' )
        BEGIN

            SELECT  @BinKeyId = ISNULL(BinKeyId, '')
            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE   LotSN = @relLotSN AND KeyName = @keyName AND DivisionType = @DivisionType AND IsCancel = 0 AND IsUse = 2;


            IF ISNULL(@BinKeyId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的bin文件取用记录,请检查!';
                RETURN -1;
            END;

            UPDATE  BinKey
            SET     IsUse = 1
            WHERE   BinKeyId = @BinKeyId;   --将文件标识为 已使用状态

            SET @ReturnMessage = 'ServerMessage:使用状态已提交成功!';
            RETURN 0;

        END; 

	    --更新 bin的使用状态
        IF @keyName IN ( 'KEYMASTER', 'WIDEVINE' )
        BEGIN
            IF ISNULL(@deviceId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:KEY MASTER,WIDEVINE时 Device ID 不可以为空,请检查!';
                RETURN -1;
            END;
		    ---判断文件是否存在
            SELECT  @BinKeyId = ISNULL(BinKeyId, '')
            FROM    BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;
            IF ISNULL(@BinKeyId, '') = ''
            BEGIN
                SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的Device ID[' + @deviceId + ']的bin文件取用记录,请检查!';
                RETURN -1;
            END;
            UPDATE  BinKey
            SET     IsUse = 1
            WHERE   BinKeyId = @BinKeyId;   --将文件标识为 已使用状态
        END;
        ELSE
        BEGIN
            SELECT  @groupId = ISNULL(GroupFlat, '')
            FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
            WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;
			 
            IF ISNULL(@groupId, '') = ''
            BEGIN
                SELECT  @BinKeyId = ISNULL(BinKeyId, '')
                FROM    dbo.BinKey WITH ( INDEX ( IX_BinKey_Dvision_KeyName ) NOLOCK )
                WHERE   DivisionType = @DivisionType AND KeyName = @keyName AND IsCancel = 0 AND IsUse = 2 AND LotSN = @relLotSN;

                IF ISNULL(@BinKeyId, '') = ''
                BEGIN
                    SET @ReturnMessage = 'ServerMessage:不存在Key Name [' + @keyName + ']的bin文件取用记录,请检查!';
                    RETURN -1;
                END;

                UPDATE  BinKey
                SET     IsUse = 1, UseOperator = @Operator, UseDateTime = GETDATE()
                WHERE   BinKeyId = @BinKeyId;   --将文件标识为 已使用状态
            END;
            ELSE
            BEGIN
                UPDATE  BinKey
                SET     IsUse = 1, UseOperator = @Operator, UseDateTime = GETDATE()
                WHERE   DivisionType = @DivisionType AND GroupFlat = @groupId;   --将文件标识为 已使用状态
            END;
        END;

        SET @ReturnMessage = 'ServerMessage:使用状态已提交成功!';
        RETURN 0;
    END;

    SET @ReturnMessage = 'ServerMessage:参数有不符合规则，请联系管理员!';
    RETURN -1;
END;





