
CREATE PROCEDURE [dbo].[TemperatureDeviceDataGetRealTime]
	@I_ReturnMessage NVARCHAR(max)='' OUTPUT
AS
BEGIN  
	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	DECLARE @ReqJson NVARCHAR(max)='',
			@ClientId NVARCHAR(50)='',
			@ClientName NVARCHAR(100)='' 

	DECLARE @ReturnJson NVARCHAR(MAX)='';
	
	DECLARE @Code INT,  -- 接口返回码（0=成功；106=操作失败（其他失败原因查看接口返回））
			@Msg NVARCHAR(100),  -- 接口返回信息
			@state BIT,
			@errcode INT 
	

	CREATE TABLE  #ResultData
	(
		sn VARCHAR(50),
		ClientId VARCHAR(50),
		deviceName VARCHAR(100),
		status INT ,
		deviceTypes VARCHAR(50),
		electricity INT ,
		temperature VARCHAR(20) ,
		StdTemperature VARCHAR(20) ,
		humidity VARCHAR(20),
		StdHumidity VARCHAR(20),
		formaldehyde VARCHAR(20),  -- 数组中无该字段，自动返回NULL
		tvoc VARCHAR(20) ,
		pm25 VARCHAR(20) ,
		pm10 VARCHAR(20) ,
		pm100 VARCHAR(20) ,
		carbonDioxide VARCHAR(20),
		ammonia VARCHAR(20) ,
		light VARCHAR(20),
		pressure VARCHAR(20),
		ph VARCHAR(20) ,
		do1 INT ,
		do2 INT ,
		warning NVARCHAR(50)  ,
		di1 VARCHAR(100),
		di2 VARCHAR(100) ,
		RecordDate DATETIME
	)

	--游标
    SELECT UserCodeName AS ClientId, UserCodeDescription
	INTO #AccountData 
    FROM dbo.UserCode 
    WHERE ParentUserCodeId = 'URC1000002X3';
	-- 校验数据
    IF NOT EXISTS (SELECT 1 FROM #AccountData)
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:未查询到有效账号列表，终止执行';
        RETURN -1;
    END

	DECLARE ClientCursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT ClientId, UserCodeDescription FROM #AccountData;
    OPEN ClientCursor;
    FETCH NEXT FROM ClientCursor INTO @ClientId, @ClientName;

    WHILE @@FETCH_STATUS = 0
    BEGIN
		SET @ReqJson=N'{"clientId": "'+@ClientId+'", "page": 0,"rows": 10}'

		SELECT @ReqJson 
		EXEC dbo.Interface_CallAPIService @I_ReturnMessage = @I_ReturnMessage OUTPUT, -- nvarchar(max)
										  @SystemType = 1,                            -- int
										  @Url = N'http://172.16.8.220:8021/api/thirdparty/mes/mtInterface/realTime/getRealTime',                                 -- nvarchar(200)
										  @Auth = N'token',                                -- nvarchar(10)
										  @Headers = N'',                             -- nvarchar(500)
										  @DataSourceId = N'20006',                        -- nvarchar(10)
										  @ReqMethod = N'POST',                           -- nvarchar(10)
										  @Json =@ReqJson ,                                -- nvarchar(max)
										  @ReturnJson = @ReturnJson OUTPUT            -- nvarchar(max)
		PRINT  @ReturnJson 
		 
		-- ========== 步骤1：验证JSON格式并提取接口状态 ==========
		BEGIN TRY
			-- 解析根节点的code和msg，判断接口是否调用成功
			SELECT @state=JSON_VALUE(@ReturnJson, '$.state'),
				@errcode = JSON_VALUE(@ReturnJson, '$.errcode'),
				@Msg = JSON_VALUE(@ReturnJson, '$.msg');
			 
                 
			-- 校验JSON有效性（避免格式错误）
			IF ISJSON(@ReturnJson) = 0
			BEGIN
				RAISERROR('JSON格式无效', 16, 1);
			END 
			-- ========== 步骤2：接口返回成功时，解析dataList并插入数据 ==========
			IF @errcode = 200  AND @state=1
			BEGIN 
				SET @Code=  JSON_VALUE(@ReturnJson, '$.data.code');
				IF @Code=0
				BEGIN  
                 
					-- 使用OPENJSON解析dataList数组，指定列映射（SQL Server 2016特性）
					INSERT INTO #ResultData
					(
						sn,
						ClientId,
						deviceName,
						status,
						deviceTypes,
						electricity,
						StdTemperature,
						temperature,
						StdHumidity,
						humidity,
						formaldehyde,
						tvoc,
						pm25,
						pm10,
						pm100,
						carbonDioxide,
						ammonia,
						light,
						pressure,
						ph,
						do1,
						do2,
						warning,
						di1,
						di2,
						RecordDate
					) 
					SELECT 
						j.sn,
						@ClientId,
						j.deviceName,
						j.status,
						j.deviceTypes,
						j.electricity,
						CASE WHEN j.deviceName LIKE '%冰箱%' THEN '2-10℃' ELSE  '18-28℃'  END  AS StdTemperature,
						j.temperature,
						CASE WHEN j.deviceName LIKE '%冰箱%' THEN '/' ELSE  '40-70%'  END  AS StdHumidity,
						j.humidity,
						j.formaldehyde,  -- 无数据时返回NULL
						j.tvoc,
						j.pm25,
						j.pm10,
						j.pm100,
						j.carbonDioxide,
						j.ammonia,
						j.light,
						j.pressure,
						j.ph,
						j.do1,
						j.do2,
						j.warning,
						j.di1,
						j.di2,
						j.RecordDate AS  RecordDate -- 转换为DATETIME类型（兼容yyyy-MM-dd HH:mm:ss）
					FROM OPENJSON(@ReturnJson, '$.data.data.dataList')  -- 指定JSON数组路径
					WITH (
						sn VARCHAR(50) '$.sn',
						deviceName VARCHAR(100) '$.deviceName',
						status INT '$.status',
						deviceTypes VARCHAR(50) '$.deviceTypes',
						electricity INT '$.electricity',
						temperature VARCHAR(20) '$.temperature',
						humidity VARCHAR(20) '$.humidity',
						formaldehyde VARCHAR(20) '$.formaldehyde',  -- 数组中无该字段，自动返回NULL
						tvoc VARCHAR(20) '$.tvoc',
						pm25 VARCHAR(20) '$.pm25',
						pm10 VARCHAR(20) '$.pm10',
						pm100 VARCHAR(20) '$.pm100',
						carbonDioxide VARCHAR(20) '$.carbonDioxide',
						ammonia VARCHAR(20) '$.ammonia',
						light VARCHAR(20) '$.light',
						pressure VARCHAR(20) '$.pressure',
						ph VARCHAR(20) '$.ph',
						do1 INT '$.do1',
						do2 INT '$.do2',
						warning NVARCHAR(50)  '$.warning',
						di1 VARCHAR(100) '$.di1',
						di2 VARCHAR(100) '$.di2',
						RecordDate DATETIME '$.date'
					) AS j;
					 
		 
					IF NOT EXISTS(SELECT 1 FROM #ResultData)
					BEGIN  
						SET @I_ReturnMessage= 'ServerMessage:暂无温湿度记录数据';
						DROP TABLE #ResultData; 
						RETURN -1 ;
					END    
					INSERT INTO dbo.TemperatureDeviceData (
					TemperatureDeviceDataId,sn, ClientId,deviceName, status, deviceTypes, electricity,StdTemperature,  
					temperature, StdHumidity,humidity, formaldehyde, tvoc, pm25,
					pm10, pm100, carbonDioxide, ammonia, light,
					pressure, ph, do1, do2, warning, di1, di2, RecordDate
				) 
				SELECT dbo.Fn_GetObjectPKId(12,'TemperatureDeviceData',NEXT VALUE FOR dbo.TemperatureDeviceData_PK) TemperatureDeviceDataId,sn,@ClientId,
				deviceName, status, deviceTypes, electricity,StdTemperature, temperature, StdHumidity,humidity,  formaldehyde, tvoc, pm25,
				pm10, pm100, carbonDioxide, ammonia, light, pressure, ph, do1, do2, warning, di1, di2, RecordDate  
				FROM #ResultData a 
				WHERE NOT EXISTS (
					SELECT 1  
					FROM TemperatureDeviceData b 
					WHERE b.sn = a.sn 
					  AND b.RecordDate = a.RecordDate
				);
				END 
			END
			ELSE
			BEGIN
				RAISERROR('接口返回失败，错误信息：%s', 16, 1, @Msg);
			END
		END TRY
		BEGIN CATCH
			-- 捕获异常并输出错误信息
			SET @I_ReturnMessage= 'ServerMessage:数据解析/插入失败：' + ERROR_MESSAGE();
			RETURN -1 
		END CATCH  

	    -- 获取下一个客户端
        FETCH NEXT FROM ClientCursor INTO @ClientId, @ClientName;
    END

    CLOSE ClientCursor;
    DEALLOCATE ClientCursor;

	
	SET @I_ReturnMessage= 'ServerMessage:数据插入成功！';
	IF OBJECT_ID('tempdb..#ResultData') IS NOT NULL  DROP TABLE #ResultData;
	RETURN 0;

END 
 
