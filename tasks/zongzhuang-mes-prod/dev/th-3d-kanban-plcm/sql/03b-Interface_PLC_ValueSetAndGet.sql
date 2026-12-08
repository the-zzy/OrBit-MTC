

-- =============================================

-- Author:		<MrTan>

-- Create date: <2023.08.07>

-- Description:	<光学车间效率看板-->PLC数据读写>

-- Rev: 1.00

-- Update: 2020.02.13 by billy  增加插件位置

-- =============================================

ALTER PROCEDURE [dbo].[Interface_PLC_ValueSetAndGet]

@I_ReturnMessage NVARCHAR(MAX)='' OUTPUT,  --返回的信息,支持多语言

@ItemId CHAR(12)='',

@ItemName NVARCHAR(50)='', --项目名称

@JSONStr NVARCHAR(MAX)='', --返回的json字符串

@IsSingle BIT=0,       --是否单一单号下载

@ItemValue NVARCHAR(50)='',

@TypeId CHAR(1) = '0',

@EquipmentNumber NVARCHAR(50)='',

@Moname NVARCHAR(50)=''



AS

BEGIN

	--RETURN 0;

	DECLARE @previousMoname NVARCHAR(50);

	DECLARE @prdname NVARCHAR(50);

	DECLARE @DeductTime INT;

	DECLARE @EquipmentType NVARCHAR(50);

	DECLARE @DMPH1 NVARCHAR(50);

	DECLARE @DMPH2 NVARCHAR(50);

	DECLARE @XS INT=1;----刀模穴数

	DECLARE @size INT ;	

	DECLARE @EquipmentValueId CHAR(12)='';

	DECLARE @productid1 NVARCHAR(50);

	DECLARE @productid2 NVARCHAR(50)

	DECLARE @AddressRW NVARCHAR(10) = ''

	-- SET NOCOUNT ON added to prevent extra result sets from

	-- interfering with SELECT statements.

	SET NOCOUNT ON;

	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED



	DECLARE @Port NVARCHAR(50)=''
	DECLARE @PlcType NVARCHAR(50)=''
	DECLARE @varType NVARCHAR(50)=''
	DECLARE @JsonStrX NVARCHAR(MAX)=''

		

	DECLARE @userId NVARCHAR(100)='1002731'

	DECLARE @MethodName NVARCHAR(50)=''

	DECLARE @SystemMethodLockId CHAR(12)='';

	DECLARE @PKID CHAR(12);



	INSERT INTO dbo.T_Download_Log

	(

	    ItemId,

	    ItemName,

	    JSONStr,

	    IsSingle,

	    ItemValue,

	    TypeId,

	    EquipmentNumber,

	    Moname,

	    CreateTime

	)

	VALUES

	(   @ItemId,       -- ItemId - char(12)

	    @ItemName,      -- ItemName - nvarchar(50)

	    @JSONStr,      -- JSONStr - nvarchar(max)

	    @IsSingle,     -- IsSingle - bit

	    @ItemValue,      -- ItemValue - nvarchar(50)

	    @TypeId,       -- TypeId - char(1)

	    @EquipmentNumber,      -- EquipmentNumber - nvarchar(50)

	    @Moname,      -- Moname - nvarchar(50)

	    GETDATE() -- CreateTime - datetime

	    )



	

	BEGIN TRY

		DECLARE @IP NVARCHAR(50)=''

		--获取PLC配置

		IF @TypeId = '1'

		BEGIN

			

			SELECT  EquipmentNumber,PlcType,Ip,Port,AddressRW,varType,AddressLeng,IsDT,PLC_ReadAndWriteId

			FROM dbo.PLC_ReadAndWrite 

			WHERE IsStart=1 AND SeqNo=1 AND IsCancel=0 

			--AND Ip IN ('172.16.63.10','172.16.63.10','172.16.13.231')

			--AND ip='172.16.21.15'



			SELECT  a.EquipmentNumber,a.PlcType,a.Ip,a.Port,b.AddressRW,b.VarType AS varType,b.AddressLeng,b.IsPL,a.PLC_ReadAndWriteId

			FROM dbo.PLC_ReadAndWrite a

			INNER JOIN dbo.PLC_ReadAndWriteItem b ON b.PLC_ReadAndWriteId = a.PLC_ReadAndWriteId

			WHERE IsStart=1 AND a.SeqNo=1 AND a.IsCancel=0 

			AND b.IsStarteAddress=1

			AND b.IsCancel=0

			--AND a.Ip IN  ('172.16.63.16','172.16.11.190','172.16.13.231')

			--AND ip='172.16.21.15'



			SET @I_ReturnMessage='配置读取成功'

		END



		--数据上传

		IF @TypeId = '2'

		BEGIN

			

			SET @MethodName = 'PLC数据上传解析锁'



			IF EXISTS ( SELECT  1 FROM    dbo.SystemMethodLock

						WHERE   MethodName = @MethodName AND CreateDate < DATEADD(MINUTE, -15, GETDATE()) )

			BEGIN

				DELETE  FROM dbo.SystemMethodLock

				WHERE   MethodName = @MethodName AND CreateDate < DATEADD(MINUTE, -15, GETDATE());

			END;



			--检查事务是否被锁定

			IF EXISTS ( SELECT  1

						FROM    SystemMethodLock

						WHERE   MethodName = @MethodName )

			BEGIN

				SET @I_ReturnMessage = 'ServerMessage:此操作 ' + ISNULL(@userId,'') + ' 正在执行中，已被锁定，不允许重复操作!';

				RETURN -1;

			END;



			--创建方法事务锁记录

			EXEC dbo.SysGetObjectPKId @ObjectId = '',      -- char(12)

										@ObjectName = N'SystemMethodLock',   -- nvarchar(100)

										@PKID = @SystemMethodLockId OUTPUT -- char(12)

	

			INSERT  INTO SystemMethodLock ( SystemMethodLockId, MethodName, FlagName, IsLock, LockDate, UserId )

			VALUES  ( @SystemMethodLockId, @MethodName, '', 1, GETDATE(), @userId );



			CREATE TABLE #EpValue

			(

				EquipmentNumber NVARCHAR(50),

				upValue NVARCHAR(50),

				IsPL BIT,

				PLC_ReadAndWriteId CHAR(12),

				ReadAndWriteAddress NVARCHAR(500),

				AddressRWId CHAR(12),

				plcConfigItems NVARCHAR(MAX),

				IsDT BIT,

				EquipmentType NVARCHAR(10),

				IP NVARCHAR(20)

			)



			DECLARE @EpValue2 TABLE

			(

				Ip NVARCHAR(50),

				upValue NVARCHAR(50)

				

			)

			DECLARE @EpValue3 TABLE

			(

				SeqNo INT IDENTITY(1,1),

				Ip NVARCHAR(50),

				upValue NVARCHAR(50),

				varType NVARCHAR(50)

				

			)



			DECLARE @upValue NVARCHAR(500)=''

			DECLARE @ReadAndWriteAddress NVARCHAR(50)=''

			DECLARE @PLC_ReadAndWriteId CHAR(12)=''

			DECLARE @AddressRWId CHAR(12)=''

			DECLARE @plcConfigItems NVARCHAR(MAX)=''

			DECLARE @IsDT BIT = 0

			





			DECLARE @PLC_ReadAndWriteItem TABLE(

					SeqId INT ,

					ReadValue NVARCHAR(MAX),

					PLC_ReadAndWriteId CHAR(12),

					AddressRWId CHAR(12),

					AddressRW NVARCHAR(10)

					--IsWritePLC_ReadAndWriteItemLog BIT,

					--WritePLC_ReadAndWriteItemLogTime DATETIME

			)



			DECLARE @ReadValue NVARCHAR(500)

			DECLARE @ReadOkOrNg NVARCHAR(10)=''

			DECLARE @ValueStr NVARCHAR(MAX)=''

			DECLARE @plcConfigItemsStr NVARCHAR(MAX)=''

			DECLARE @IsWritePLC_ReadAndWriteItemLog BIT = 0

			DECLARE @CountNumber INT = 0

			DECLARE @WritePLC_ReadAndWriteItemLogTime DATETIME = NULL

			DECLARE @WritePLC_ReadAndWriteItemLog TABLE 

			(	 

				SeqId INT IDENTITY(1,1)

				,PLC_ReadAndWriteId CHAR(12)

				,PLC_ReadAndWriteItemId CHAR(12)

				,AddressRW NVARCHAR(20)

				,AddressDesc  NVARCHAR(50)

				,ReadValue  NVARCHAR(20)

				,WritePLC_ReadAndWriteItemLogTime DATETIME

			)

			DECLARE @SeqNo TABLE(SeqId INT , WritePLC_ReadAndWriteItemLog CHAR(12))



			IF CURSOR_STATUS('global', 'mycusor0111') >= -1

			BEGIN

				CLOSE mycusor0111; -- 关闭游标

				DEALLOCATE mycusor0111; -- 释放游标占用的资源

			END

			IF CURSOR_STATUS('global', 'mycusor2') >= -1

			BEGIN

				CLOSE mycusor2; -- 关闭游标

				DEALLOCATE mycusor2; -- 释放游标占用的资源

			END

			IF CURSOR_STATUS('global', 'mycusor3') >= -1

			BEGIN

				CLOSE mycusor3; -- 关闭游标

				DEALLOCATE mycusor3; -- 释放游标占用的资源

			END

			IF CURSOR_STATUS('global', 'mycusor451211') >= -1

			BEGIN

				CLOSE mycusor451211; -- 关闭游标

				DEALLOCATE mycusor451211; -- 释放游标占用的资源

			END





			DECLARE mycusor0111 CURSOR

			FOR

			SELECT Value FROM OPENJSON(@JSONStr)

			OPEN mycusor0111; 

			FETCH NEXT FROM mycusor0111 INTO @ValueStr;

			WHILE @@fetch_status = 0

			BEGIN  	

					

					SELECT @plcConfigItemsStr = @plcConfigItemsStr + Value + ','

					FROM OPENJSON(@ValueStr,'$.plcConfigItems')

					--WITH(

					--		ReadValue NVARCHAR(MAX),

					--		AddressRW NVARCHAR(50),

					--		ReadOkOrNg NVARCHAR(10)

					--)FOR JSON PATH 



				   SELECT @plcConfigItemsStr = SUBSTRING(@plcConfigItemsStr,1,LEN(@plcConfigItemsStr)-1)

				   SET @plcConfigItemsStr = '['+@plcConfigItemsStr+']'

				   --SELECT @plcConfigItemsStr



					INSERT INTO #EpValue ( EquipmentNumber ,ReadAndWriteAddress,IP,plcConfigItems)

					SELECT EquipmentNumber,address,Ip,@plcConfigItemsStr

					FROM OPENJSON(@ValueStr)

					WITH(

						EquipmentNumber NVARCHAR(50),

						varType NVARCHAR(50),

						address NVARCHAR(500),

						Ip NVARCHAR(50)

					);

					SET @plcConfigItemsStr = ''

					

				FETCH NEXT FROM mycusor0111 INTO @ValueStr;

			END;

			CLOSE mycusor0111;

			DEALLOCATE mycusor0111;



			UPDATE a SET a.IsPL=c.IsPL,a.PLC_ReadAndWriteId=b.PLC_ReadAndWriteId,a.AddressRWId=c.AddressRWId,a.IsDT=b.IsDT,a.EquipmentType=b.EquipmentType  

			FROM #EpValue a

			INNER JOIN dbo.PLC_ReadAndWrite b WITH(NOLOCK)ON  b.EquipmentNumber = a.EquipmentNumber

			INNER JOIN dbo.PLC_ReadAndWriteItem c WITH(NOLOCK)ON c.AddressRW = b.AddressRW AND c.PLC_ReadAndWriteId = b.PLC_ReadAndWriteId 

			WHERE c.IsStarteAddress=1 

	

			

			--SELECT COUNT(*) FROM #EpValue

			--RETURN 0



			--单个PLC的每个地址非批量读取

			DECLARE mycusor1 CURSOR

			FOR

			SELECT  EquipmentNumber,PLC_ReadAndWriteId,AddressRWId,plcConfigItems,IsDT,EquipmentNumber FROM #EpValue WHERE IsPL=0 AND IsDT=0

			OPEN mycusor1; 

			FETCH NEXT FROM mycusor1 INTO @EquipmentNumber,@PLC_ReadAndWriteId,@AddressRWId,@plcConfigItems,@IsDT,@EquipmentType

			WHILE @@fetch_status = 0

			BEGIN  	

				INSERT INTO @PLC_ReadAndWriteItem

				(

					SeqId,ReadValue,PLC_ReadAndWriteId,AddressRWId,AddressRW

				)

				SELECT 1,upValue,@PLC_ReadAndWriteId,@AddressRWId,address

				FROM OPENJSON(@plcConfigItems,'$')

				WITH

				(

					upValue NVARCHAR(MAX),

					address NVARCHAR(50),

					ReadOkOrNg NVARCHAR(10)

				) WHERE ISNULL(ReadOkOrNg,'')='true'



				SET @IsDT=0

				SET @EquipmentType=''

				

				FETCH NEXT FROM mycusor1 INTO @EquipmentNumber,@PLC_ReadAndWriteId,@AddressRWId,@plcConfigItems,@IsDT,@EquipmentType;

			END;

			CLOSE mycusor1;

			DEALLOCATE mycusor1;





			--单个PLC的地址批量读取

			DECLARE mycusor2 CURSOR

			FOR

			SELECT  EquipmentNumber,PLC_ReadAndWriteId,AddressRWId,plcConfigItems,IsDT,EquipmentType FROM #EpValue WHERE IsPL=1 OR IsDT=1

			OPEN mycusor2; 

			FETCH NEXT FROM mycusor2 INTO @EquipmentNumber,@PLC_ReadAndWriteId,@AddressRWId,@plcConfigItems,@IsDT,@EquipmentType;

			WHILE @@fetch_status = 0

			BEGIN  	

				IF ISNULL(@IsDT,0) = 1

				BEGIN

					

					DECLARE mycusor3 CURSOR

					FOR

					SELECT upValue,address,ReadOkOrNg FROM OPENJSON(@plcConfigItems,'$') 

					WITH

					(

						upValue NVARCHAR(MAX),

						address NVARCHAR(50),

						ReadOkOrNg NVARCHAR(10)

					) WHERE ISNULL(ReadOkOrNg,'')='True'

					OPEN mycusor3; 

					FETCH NEXT FROM mycusor3 INTO @ReadValue,@AddressRW,@ReadOkOrNg;

					WHILE @@fetch_status = 0

					BEGIN  	



						INSERT INTO @PLC_ReadAndWriteItem

						(

							SeqId,ReadValue,PLC_ReadAndWriteId,AddressRWId,AddressRW

						)

						SELECT c.SeqNo,CAST(CAST(ISNULL(parameter_Value,'') AS FLOAT) AS NVARCHAR(50)) ,b.PLC_ReadAndWriteId,b.PLC_ReadAndWriteId,b.AddressRW

						FROM dbo.ConvertSplitStrToTable(@ReadValue,' ') a

						INNER JOIN dbo.PLC_ReadAndWrite b WITH(NOLOCK)ON a.Seq=b.SeqNo

						INNER JOIN dbo.PLC_ReadAndWriteItem c WITH(NOLOCK)ON c.PLC_ReadAndWriteId = b.PLC_ReadAndWriteId --AND c.VarType=@VarType

						WHERE b.EquipmentType=@EquipmentType AND b.IsDT=1



						FETCH NEXT FROM mycusor3 INTO @ReadValue,@AddressRW,@ReadOkOrNg;

					END;

					CLOSE mycusor3;

					DEALLOCATE mycusor3;

				END

				ELSE

				BEGIN

					DECLARE mycusor451211 CURSOR

					FOR

					SELECT upValue,address,ReadOkOrNg FROM OPENJSON(@plcConfigItems,'$') 

					WITH

					(

						upValue NVARCHAR(MAX),

						address NVARCHAR(50),

						ReadOkOrNg NVARCHAR(10)

					) WHERE ISNULL(ReadOkOrNg,'')='True'

					OPEN mycusor451211; 

					FETCH NEXT FROM mycusor451211 INTO @ReadValue,@AddressRW,@ReadOkOrNg;

					WHILE @@fetch_status = 0

					BEGIN  	

						

						SELECT @AddressRWId=AddressRWId

						FROM dbo.PLC_ReadAndWriteItem WITH(NOLOCK)

						WHERE PLC_ReadAndWriteId=@PLC_ReadAndWriteId AND AddressRW=@AddressRW AND IsStarteAddress=1



						INSERT INTO @PLC_ReadAndWriteItem

						(

							SeqId,ReadValue,PLC_ReadAndWriteId,AddressRWId,AddressRW--,IsWritePLC_ReadAndWriteItemLog,WritePLC_ReadAndWriteItemLogTime

						)

						SELECT Seq,CAST(CAST(ISNULL(parameter_Value,'0') AS FLOAT) AS NVARCHAR(50)) ,c.PLC_ReadAndWriteId,c.AddressRWId,c.AddressRW

							--,c.IsWritePLC_ReadAndWriteItemLog,c.WritePLC_ReadAndWriteItemLogTime

						FROM dbo.ConvertSplitStrToTable(@ReadValue,' ') a

						INNER JOIN dbo.PLC_ReadAndWriteItem c WITH(NOLOCK)ON c.SeqNo = a.Seq AND c.AddressRWId=@AddressRWId

						WHERE c.PLC_ReadAndWriteId=@PLC_ReadAndWriteId AND c.AddressRWId=@AddressRWId



						FETCH NEXT FROM mycusor451211 INTO @ReadValue,@AddressRW,@ReadOkOrNg;

					END;

					CLOSE mycusor451211;

					DEALLOCATE mycusor451211;



				END 



				FETCH NEXT FROM mycusor2 INTO @EquipmentNumber,@PLC_ReadAndWriteId,@AddressRWId,@plcConfigItems,@IsDT,@EquipmentType;

			END;

			CLOSE mycusor2;

			DEALLOCATE mycusor2;





			--SELECT * FROM @PLC_ReadAndWriteItem



			--SELECT  CAST(IIF( ISNUMERIC(a.ReadValue)=1,CONVERT(INT,a.ReadValue)* CASE WHEN ISNULL(e.Rhythm,1)<1 THEN 1 ELSE ISNULL(e.Rhythm,1) END ,0)  AS INT), a.*,c.* 

			--FROM @PLC_ReadAndWriteItem a

			--INNER JOIN dbo.PLC_ReadAndWrite b ON   b.PLC_ReadAndWriteId = a.PLC_ReadAndWriteId

			--INNER JOIN dbo.PLC_ReadAndWriteItem c ON  c.PLC_ReadAndWriteId = b.PLC_ReadAndWriteId AND c.AddressRWId = a.AddressRWId AND c.SeqNo = a.SeqId

			--LEFT JOIN dbo.MO d ON d.MoName=b.MOName  

			--LEFT JOIN  dbo.ProductCapacity e ON e.ProductId=d.ProductId  AND b.EquipmentType=e.CapacityName

			--WHERE b.IsStart=1 AND c.IsCancel=0 AND b.IsCancel=0



			--SELECT * FROM #EpValue



			--SELECT b.*

			--FROM @PLC_ReadAndWriteItem a

			--INNER JOIN dbo.PLC_ReadAndWrite b ON  b.PLC_ReadAndWriteId = a.PLC_ReadAndWriteId AND b.AddressRW = a.AddressRW 

			--LEFT JOIN dbo.MO d ON d.MoName=b.MOName  

			--LEFT JOIN  dbo.ProductCapacity e ON e.ProductId=d.ProductId  AND b.EquipmentType=e.CapacityName

			--WHERE b.IsStart=1 AND b.IsCancel=0



			



			UPDATE c 

			SET  c.ReadValue= CAST(IIF( ISNUMERIC(a.ReadValue)=1,CONVERT(FLOAT,a.ReadValue)* CASE WHEN ISNULL(e.Rhythm,1)<1 THEN 1 ELSE ISNULL(e.Rhythm,1) END ,0)  AS FLOAT) * c.PYL

				,c.UpdateTime=GETDATE()

			FROM @PLC_ReadAndWriteItem a

			INNER JOIN dbo.PLC_ReadAndWrite b WITH(NOLOCK) ON   b.PLC_ReadAndWriteId = a.PLC_ReadAndWriteId

			INNER JOIN dbo.PLC_ReadAndWriteItem c WITH(NOLOCK) ON  c.PLC_ReadAndWriteId = b.PLC_ReadAndWriteId AND c.AddressRWId = a.AddressRWId AND c.SeqNo = a.SeqId

			LEFT JOIN dbo.MO d WITH(NOLOCK) ON d.MOName=b.MoName  

			LEFT JOIN  dbo.ProductCapacity e WITH(NOLOCK) ON e.ProductId=d.ProductId  AND b.EquipmentType=e.CapacityName

			WHERE b.IsStart=1 AND c.IsCancel=0 AND b.IsCancel=0



			UPDATE b

			SET	 b.ReadValue= IIF( ISNUMERIC(a.ReadValue)=1,CONVERT(FLOAT,a.ReadValue)* CASE WHEN ISNULL(e.Rhythm,1)<1 THEN 1 ELSE ISNULL(e.Rhythm,1) END ,0)

				,b.UpdateTime=GETDATE()

			FROM @PLC_ReadAndWriteItem a

			INNER JOIN dbo.PLC_ReadAndWrite b WITH(NOLOCK) ON  b.PLC_ReadAndWriteId = a.PLC_ReadAndWriteId AND b.AddressRW = a.AddressRW 

			LEFT JOIN dbo.MO d WITH(NOLOCK)ON d.MOName=b.MoName  

			LEFT JOIN  dbo.ProductCapacity e WITH(NOLOCK) ON e.ProductId=d.ProductId  AND b.EquipmentType=e.CapacityName

			WHERE b.IsStart=1 AND b.IsCancel=0





			--UPDATE PLC_ReadAndWriteItem SET ReadValue=CAST(CAST(ReadValue AS FLOAT) * 0.1 AS NVARCHAR(50))

			--WHERE IsWritePLC_ReadAndWriteItemLog=1



			INSERT INTO @WritePLC_ReadAndWriteItemLog

			SELECT a.PLC_ReadAndWriteId,b.PLC_ReadAndWriteItemId,b.AddressRW,b.AddressDesc,a.ReadValue,b.WritePLC_ReadAndWriteItemLogTime

			FROM @PLC_ReadAndWriteItem a

			INNER JOIN dbo.PLC_ReadAndWriteItem b WITH(NOLOCK) ON  b.PLC_ReadAndWriteId = a.PLC_ReadAndWriteId AND b.AddressRW = a.AddressRW

			WHERE b.IsWritePLC_ReadAndWriteItemLog=1



			SELECT @CountNumber=COUNT(*) FROM @WritePLC_ReadAndWriteItemLog



			INSERT INTO @SeqNo

			EXEC dbo.SysGetBatchObjectPKId @ObjectId = '',    -- char(12)

			                               @ObjectName = N'PLC_ReadAndWriteItemLog', -- nvarchar(100)

			                               @RowCount = @CountNumber      -- int

			



			SELECT TOP 1 @WritePLC_ReadAndWriteItemLogTime=WritePLC_ReadAndWriteItemLogTime FROM @WritePLC_ReadAndWriteItemLog  



			IF ISNULL(@WritePLC_ReadAndWriteItemLogTime,'')='' OR  DATEDIFF( SECOND,@WritePLC_ReadAndWriteItemLogTime,GETDATE()) > 5*60

			BEGIN

				INSERT INTO dbo.PLC_ReadAndWriteItemLog

				(

				    PLC_ReadAndWriteItemLogId,PLC_ReadAndWriteId,PLC_ReadAndWriteItemId,AddressRW,AddressDesc,

				    ReadValue,CreateDate

				)

				SELECT a.WritePLC_ReadAndWriteItemLog,b.PLC_ReadAndWriteId,b.PLC_ReadAndWriteItemId,b.AddressRW,b.AddressDesc,CAST(b.ReadValue AS FLOAT) * 0.1 ,GETDATE() 

				FROM @SeqNo a

				INNER JOIN @WritePLC_ReadAndWriteItemLog b ON b.SeqId = a.SeqId



				UPDATE PLC_ReadAndWriteItem SET WritePLC_ReadAndWriteItemLogTime=GETDATE() 

				FROM @WritePLC_ReadAndWriteItemLog a 

				INNER JOIN dbo.PLC_ReadAndWriteItem b WITH(NOLOCK) ON b.PLC_ReadAndWriteItemId = a.PLC_ReadAndWriteItemId

			END



			--SELECT * FROM @WritePLC_ReadAndWriteItemLog

			--RETURN 0



		

			-- <<PLCM-PLUGIN-INSERT-BEGIN>> 新增段起点（回滚脚本按这一对标记切除）
			-- ===================================================================
			-- 新增：PLC 温湿度写入 TPDD 插件明细表（看板取数源）
			-- ===================================================================
			-- 位置：@TypeId='2' 分支内，点位表与 PLC 日志表都写完之后。
			--       看板 dbo.WebAPI_THKanbanFlash 按 dbo.TemperatureDevice 挂点、
			--       按 dbo.TemperatureDeviceData 取最新一条，所以这里把 PLCM 的
			--       D12/D14 落到插件明细表即可被看板查到。
			--
			-- 与采集主流程的隔离（2026-12-08 复核后加固）：
			--   1) 只取「台账里登记为 Platform='PLC'」且本次上传涉及的设备号，
			--      列表长度可控（最多几台），不会被 NVARCHAR(1000) 截断；
			--      别的设备上传时整段直接跳过，与采集主流程零耦合。
			--   2) 只取当前读数（@I_HistoryMode=0），历史回填另行手工执行。
			--   3) 整段包在 TRY/CATCH 里，失败只记 dbo.SqlProcedureIssueLog，
			--      不改 @I_ReturnMessage、不改 RETURN 值、不影响主流程。
			--   4) 日志写入再包一层 TRY/CATCH，日志表本身出问题也不影响主流程。
			--   5) 不动 @I_ReturnMessage，也不产生任何结果集（EXEC 的返回码走变量），
			--      所以采集接口对外的返回形状与发布前完全一致。
			DECLARE @PlcEndTime DATETIME = GETDATE();
			DECLARE @PlcDevList NVARCHAR(1000) = N'';
			DECLARE @PlcEnvMsg  NVARCHAR(MAX) = N'';
			DECLARE @PlcRet     INT = 0;

			BEGIN TRY
				-- 只列台账登记为 PLC 的设备（与 #EpValue 求交集）
				SELECT @PlcDevList = STUFF((
				    SELECT N',' + RTRIM(t.SN)
				    FROM   #EpValue e WITH (NOLOCK)
				    INNER JOIN dbo.TemperatureDevice t WITH (NOLOCK)
				            ON RTRIM(t.SN) = RTRIM(e.EquipmentNumber)
				    WHERE  t.IsActivity = 1
				      AND  ISNULL(t.IsCancel, 0) = 0
				      AND  ISNULL(t.Platform, N'1weilian') = N'PLC'
				    GROUP BY t.SN
				    FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(1000)'), 1, 1, N'');

				-- 有交集才调用；没有就整段跳过，不产生任何副作用
				IF ISNULL(@PlcDevList, N'') <> N''
					EXEC @PlcRet = dbo.APIBP_PLCEnvPull
						@I_EndTime       = @PlcEndTime,
						@I_HistoryMode   = 0,
						@I_DeviceList    = @PlcDevList,
						@I_ReturnMessage = @PlcEnvMsg OUTPUT;
				ELSE
					SET @PlcRet = 0;   -- 本次上传没有登记为 PLC 的设备，属正常情况
			END TRY
			BEGIN CATCH
				SET @PlcRet = -1;
				SET @PlcEnvMsg = N'异常：' + ERROR_MESSAGE();
			END CATCH;

			IF ISNULL(@PlcRet, 0) <> 0
			BEGIN
				BEGIN TRY
					INSERT INTO dbo.SqlProcedureIssueLog
						  (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
					VALUES (N'Interface_PLC_ValueSetAndGet', N'SQL_EXCEPTION', N'CATCH',
							N'PLC 温湿度写入插件明细表失败：' + LEFT(ISNULL(@PlcEnvMsg, N''), 300),
							NULL, NULL, LEFT(ISNULL(@PlcEnvMsg, N''), 1000), NULL);
				END TRY
				BEGIN CATCH
					-- 日志表本身写不进去，也不允许影响 PLC 采集主流程
				END CATCH;
			END;
			-- <<PLCM-PLUGIN-INSERT-END>> 新增段终点
			UPDATE dbo.EquipmentValue SET ReadValue=b.ReadValue ,EquipmentType=b.EquipmentType,UpdateTime=GETDATE()

			FROM dbo.EquipmentValue a 

			INNER JOIN PLC_ReadAndWrite b ON b.EquipmentNumber = a.EquipmentNumber AND b.MoName = a.MoName 

			WHERE a.Status=0 AND b.UpdateTime>DATEADD(MINUTE,-3,GETDATE())





			-- ===================================================================

			-- 新增：白夜班生产数据记录逻辑（优化版）

			-- ===================================================================

				-- 白夜班相关变量

			DECLARE @CurrentShiftType CHAR(1);

			DECLARE @CurrentShiftDate DATE;

			DECLARE @CurrentTime TIME;

			DECLARE @CurrentDateTime DATETIME = GETDATE();

			DECLARE @NewRecordCount INT;

			-- 判断当前班次类型

			SET @CurrentTime = CAST(@CurrentDateTime AS TIME);

			DECLARE @WorkDayTime TIME;

			DECLARE @WorkNightTime TIME



			SELECT @WorkDayTime = WorkStartTime FROM dbo.WorkTimeSet WHERE WorkTimeGroup LIKE 'GXM%' AND AMPM='AM';

			SELECT @WorkNightTime = WorkStartTime FROM dbo.WorkTimeSet WHERE WorkTimeGroup LIKE 'GXM%' AND AMPM='OT';

			 





			-- 白班: 07:30:00 ~ 19:29:59 / 夜班: 19:30:00 ~ 次日07:29:59

			IF @CurrentTime >= @WorkDayTime AND @CurrentTime <@WorkNightTime

			BEGIN

				SET @CurrentShiftType = 'D';  -- 白班

				SET @CurrentShiftDate = CAST(@CurrentDateTime AS DATE);

			END 

			ELSE

			BEGIN

				SET @CurrentShiftType = 'N';  -- 夜班

				-- 凌晨00:00~07:29属于前一天的夜班

				IF @CurrentTime < '07:30:00'

					SET @CurrentShiftDate = CAST(DATEADD(DAY, -1, @CurrentDateTime) AS DATE);

				ELSE

					SET @CurrentShiftDate = CAST(@CurrentDateTime AS DATE);

			END;



			-- 创建活跃设备临时表

			CREATE TABLE #ActiveEquipment

			(

				EquipmentNumber NVARCHAR(50),

				MoName NVARCHAR(50),

				ReadValue DECIMAL(18,2),

				EquipmentType NVARCHAR(50),

				DeductTime INT

			);



			-- 一次性查询所有活跃设备数据

			INSERT INTO #ActiveEquipment

			SELECT DISTINCT

				a.EquipmentNumber,

				a.MoName,

				a.ReadValue,

				a.EquipmentType,

				a.DeductTime

			FROM dbo.EquipmentValue a WITH(NOLOCK)

			WHERE a.Status = 0;



			-- 创建需要生成主键的记录临时表

			CREATE TABLE #NewShiftRecords

			(

				RowId INT IDENTITY(1,1),

				EquipmentNumber NVARCHAR(50),

				MoName NVARCHAR(50),

				ReadValue DECIMAL(18,2),

				EquipmentType NVARCHAR(50),

				DeductTime INT 

			);



			-- 找出需要创建新班次记录的设备

			INSERT INTO #NewShiftRecords(EquipmentNumber, MoName, ReadValue, EquipmentType, DeductTime)

			SELECT

				a.EquipmentNumber,

				a.MoName,

				a.ReadValue,

				a.EquipmentType,

				a.DeductTime

			FROM #ActiveEquipment a

			WHERE NOT EXISTS (

				SELECT 1

				FROM dbo.EquipmentValueShiftRecords b WITH(NOLOCK, INDEX(IX_EquipmentValueShiftRecords_Equipment))

				WHERE b.EquipmentNumber = a.EquipmentNumber

					AND b.MoName = a.MoName

					AND b.ShiftType = @CurrentShiftType

					AND b.ShiftDate = @CurrentShiftDate

					AND b.Status = '0'

			);



			-- 批量生成主键

			SELECT @NewRecordCount = COUNT(*) FROM #NewShiftRecords;



			IF @NewRecordCount > 0

			BEGIN 

			 

				-- 批量插入新班次记录

				INSERT INTO dbo.EquipmentValueShiftRecords

				(

					EquipmentNumber, MoName, ShiftType, ShiftDate,

					ShiftStartTime, StartReadValue, DeductTime, EquipmentType,

					Status, CreateDate, UpdateDate

				)

				SELECT 

					EquipmentNumber,

					MoName,

					@CurrentShiftType,

					@CurrentShiftDate,

					@CurrentDateTime,

					ReadValue,

					DeductTime,

					EquipmentType,

					'0',

					@CurrentDateTime,

					@CurrentDateTime

				FROM #NewShiftRecords

			END;



			-- 批量更新已存在的班次记录

			UPDATE t

			SET

				t.EndReadValue = s.ReadValue,

				t.TotalProduction = s.ReadValue - t.StartReadValue,

				t.UpdateDate = @CurrentDateTime

			FROM dbo.EquipmentValueShiftRecords t WITH(INDEX(IX_EquipmentValueShiftRecords_Equipment))

			INNER JOIN #ActiveEquipment s

				ON t.EquipmentNumber = s.EquipmentNumber

				AND t.MoName = s.MoName

			WHERE t.ShiftType = @CurrentShiftType

				AND t.ShiftDate = @CurrentShiftDate

				AND t.Status = '0';



			-- 完结非当前班次的记录（批量操作）

			UPDATE dbo.EquipmentValueShiftRecords

			SET

				Status = '1',

				ShiftEndTime = @CurrentDateTime,

				UpdateDate = @CurrentDateTime

			WHERE Status = '0'

				AND NOT (ShiftType = @CurrentShiftType AND ShiftDate = @CurrentShiftDate);



			-- 清理临时表

			DROP TABLE #ActiveEquipment;

			DROP TABLE #NewShiftRecords;



			-- ===================================================================

			-- 白夜班逻辑结束

			-- ===================================================================





			DECLARE @Count1 INT = 0

			SELECT @Count1=COUNT(*) FROM @PLC_ReadAndWriteItem 



			SET @I_ReturnMessage='成功同步 '+CAST(ISNULL(@Count1,0) AS NVARCHAR(50))+' 行数据...'

			DELETE dbo.SystemMethodLock WHERE SystemMethodLockId=@SystemMethodLockId

			--SELECT @JsonStr AS JsonStr

		END



		IF @TypeId = '3'

		BEGIN

			

			SELECT @EquipmentType=EquipmentType,@EquipmentNumber=EquipmentNumber FROM dbo.PLC_ReadAndWrite WHERE EquipmentNumber=@EquipmentNumber OR MachineName=@EquipmentNumber

			IF ISNULL(@EquipmentType,'')=''

			BEGIN

			

				SET @I_ReturnMessage='设备编号不存在，请检查：'+ISNULL(@EquipmentNumber,'')

				RETURN -1

			END



			



			--UPDATE PLC_ReadAndWrite SET MoName=@Moname WHERE EquipmentNumber=@EquipmentNumber



			IF NOT EXISTS(SELECT TOP 1 1 FROM dbo.EquipmentValue WHERE EquipmentNumber=@EquipmentNumber AND MoName=@Moname AND Status=0)

			BEGIN



			IF	ISNULL(@Moname,'')<>'' AND LEN(@Moname)=12

			BEGIN

			--获取上一个工单

				SELECT TOP 1 @previousMoname=A.MoName,@DMPH2=C.Remarks,@productid1=B.ProductId FROM dbo.EquipmentValue A INNER JOIN dbo.MO B ON A.MoName=B.MOName INNER JOIN dbo.ProductCapacity C ON C.ProductId=B.ProductId   WHERE EquipmentNumber =@EquipmentNumber AND A.EquipmentType= @EquipmentType ORDER BY A.CreateDate DESC

				IF ISNULL(@previousMoname,'') <>@Moname

				BEGIN

				--当前工单 品号		 





			        SELECT @prdname=b.prdname,@DMPH1=c.Remarks,@productid2=a.ProductId FROM dbo.MO a

					INNER JOIN dbo.Product b ON a.ProductId=b.ProductId 

					INNER JOIN dbo.ProductCapacity c ON c.ProductId=a.ProductId WHERE a.MOName=@Moname AND  c.CapacityName=@EquipmentType

					--图纸不一样需要扣时，品号一样不需要扣时

					IF (@DMPH2<>@DMPH1 OR ISNULL(@DMPH2,'')='') AND @productid1<>@productid2

					BEGIN

						IF EXISTS(SELECT TOP 1 1 FROM dbo.EquipmentValue  WHERE ISNULL(DeductTime,0)>0 AND CreateDate>DATEADD(MINUTE,-50,GETDATE())  AND EquipmentNumber=@EquipmentNumber)

						BEGIN

							SET @I_ReturnMessage='距离工单上次转拉扣时未超过50分钟，不允许上线扫描！'

							RETURN -1

						END

						IF ISNULL(@prdname,'') LIKE '531A%'

						BEGIN

							SELECT  @size= CONVERT(INT,SUBSTRING(@prdname,5,2) )

							--50寸以上扣减90 以下扣减60

							IF @size>50

								SET @DeductTime=70/2

							ELSE

								SET @DeductTime=50/2

							END

						ELSE

							SET @DeductTime=50/2

						IF @EquipmentNumber LIKE 'Y%'

							SET @DeductTime=30/2

					END

                END

			END

				EXEC SysGetObjectPKId '' ,'EquipmentValue' ,@EquipmentValueId OUTPUT;

				SELECT @EquipmentValueId,@EquipmentNumber,@Moname,@DeductTime,@EquipmentType,@EquipmentNumber

				

				INSERT INTO dbo.EquipmentValue

				        ( EquipmentValueId ,

				          EquipmentNumber ,

				          MoName ,

				          ReadValue ,

				          Operator ,

				          Status ,

				          CreateDate,

						  UpdateTime,

						  DeductTime,

						  EquipmentType,

						  OEquipmentNumber

				        )

				VALUES  ( @EquipmentValueId , -- EquipmentValueId - char(12)

				          @EquipmentNumber , -- EquipmentNumber - nvarchar(50)

				          @Moname , -- MoName - nvarchar(50)

				          0 , -- ReadValue - decimal

				          N'' , -- Operator - nvarchar(50)

				          '0' , -- Status - char(1)

				          GETDATE(),  -- CreateDate - datetime

						  GETDATE(),

						  @DeductTime,

						  @EquipmentType,

						  @EquipmentNumber

				        )

			END





			--开始执行接口

			DECLARE @Return_Msg NVARCHAR(MAX)=''

			

			--DECLARE @Url_1 NVARCHAR(MAX) = 'http://172.16.8.126:8030/api/rest/core/auth/login';

			--DECLARE @Url_2 NVARCHAR(MAX) = 'https://172.16.8.126:8020/api/system/setplcvalue';

			--DECLARE @reqData NVARCHAR(100) = '{"userName":"1002731", "password":"Tzy..201314+"}' 

			DECLARE @Url_1 NVARCHAR(MAX) = 'http://172.16.8.220:8021/api/rest/core/auth/login';

			DECLARE @Url_2 NVARCHAR(MAX) = 'http://172.16.8.220:8021/api/system/setplcvalue'; 

			DECLARE @reqData NVARCHAR(100) = '{"userName":"admin01", "password":"Admin_01"}'

			

			DECLARE @identitytoken NVARCHAR(300)=''

			DECLARE @Str NVARCHAR(MAX)=''



			EXEC @Return_Msg = dbo.MESCallHelperHttp_ExecRequest
			@url = @Url_1 , -- nvarchar(500)
			@reqData = @reqData , -- nvarchar(max)
			@headers = N'' , -- nvarchar(max)
			@reqMethod = N'POST';-- nvarchar(50)

			SELECT @Return_Msg



			SELECT  @identitytoken = StringValue
			FROM    dbo.ParseJSON(@Return_Msg)
			WHERE   NAME = 'identitytoken';
			SET @Url_2 = @Url_2 + '?identitytoken=' + @identitytoken
			
			SELECT @IP=Ip,@Port=Port,@PlcType=PlcType,@AddressRW=AddressRW,@varType=varType 
			FROM dbo.PLC_ReadAndWrite WHERE EquipmentNumber=@EquipmentNumber
			
			SET @JsonStrX='{

							"EquipmentNumber": "'+@EquipmentNumber+'",

							"IP": "'+@IP+'",

							"Port": "'+@Port+'",

							"PlcType": "'+@PlcType+'",

							"plcConfigItems": [{

								"Ip": "'+@IP+'",

								"port": "'+@Port+'",

								"PlcType": "'+@PlcType+'",

								"EquipmentNumber": "'+@EquipmentNumber+'",

								"varType": "'+@varType+'",

								"Address": "'+@AddressRW+'",

								"addressLeng": "1",

								"setValue": "0",

								"upValue": "",

								"ReadOkOrNg": true,

								"ReadMsg": ""

							}]

						}'
			
			--SELECT @JsonStrX
			--SELECT @Url_2
			--RETURN 0

			EXEC @Str = dbo.MESCallHelperHttp_ExecRequest 
			 @url = @Url_2 ,
				@reqData = @JsonStrX , -- nvarchar(max)
				@headers = N'' , -- nvarchar(max)
				@reqMethod = N'POST';-- nvarchar(50)



			DECLARE @state NVARCHAR(50)=''

			DECLARE @errcode NVARCHAR(50)=''

			DECLARE @status NVARCHAR(50)=''

			DECLARE @msg NVARCHAR(MAX)=''



			SELECT @Str



			SELECT  @state=StringValue FROM dbo.ParseJSON(@Str) WHERE NAME = 'state';

			SELECT  @errcode=StringValue FROM dbo.ParseJSON(@Str) WHERE NAME = 'errcode';

			SELECT  @status=StringValue FROM dbo.ParseJSON(@Str) WHERE NAME = 'status';

			SELECT  @msg=StringValue FROM dbo.ParseJSON(@Str) WHERE NAME = 'msg' ORDER BY element_id ASC;

			--IF ISNULL(@state,'') !='true'

			--BEGIN

			--	SELECT  TOP 1 @msg=StringValue FROM dbo.ParseJSON(@Str) WHERE NAME = 'msg' ORDER BY element_id DESC;

			--	SET @I_ReturnMessage = 'ServerMessage:指令下发异常1： '+ISNULL(@msg,'');

			--	RETURN -1; 

			--END





			--IF ISNULL(@errcode,'') !='200'

			--BEGIN

			--	SELECT  TOP 1 @msg=StringValue FROM dbo.ParseJSON(@Str) WHERE NAME = 'msg' ORDER BY element_id DESC;

			--	SET @I_ReturnMessage = 'ServerMessage:指令下发异常2： '+ISNULL(@msg,'');

			--	RETURN -1; 

			--END



			--IF ISNULL(@status,'') !='0'

			--BEGIN

			--	SELECT  TOP 1 @msg=StringValue FROM dbo.ParseJSON(@Str) WHERE NAME = 'msg' ORDER BY element_id ASC;

			--	SET @I_ReturnMessage = 'ServerMessage:指令下发异常： '+ISNULL(@msg,'');

			--	RETURN -1; 

			--END





			--指令下发成功，将当前机台绑定的工单号更新为完成状态，同时更新新的工单号

            UPDATE  dbo.EquipmentValue

            SET     ReadValue = b.ReadValue, Status = 2, DeductTime = a.DeductTime * 2

            FROM    dbo.EquipmentValue a

            INNER JOIN PLC_ReadAndWrite b ON b.EquipmentNumber = a.EquipmentNumber AND b.MoName = a.MoName --AND b.DeductTime=@DeductTime

            WHERE   b.EquipmentNumber = @EquipmentNumber AND EquipmentValueId <> @EquipmentValueId AND a.Status = 0;

			

			UPDATE dbo.PLC_ReadAndWrite SET MoName=@Moname,ReadValue=0 WHERE EquipmentNumber=@EquipmentNumber

			



			SET @I_ReturnMessage='指令下发成功'



		END

		

		RETURN 0		

	END TRY



	BEGIN CATCH

		

		IF @TypeId = '2'

			DELETE dbo.SystemMethodLock WHERE MethodName='PLC数据上传解析锁'



		SET @I_ReturnMessage='PLC读写错误：'+ CHAR(13) + CHAR(10) 

			+ '[' + LTRIM(RTRIM(CONVERT(CHAR(100),ERROR_NUMBER()))) + ']' + ERROR_MESSAGE()



			SELECT @I_ReturnMessage



		RETURN -1

		

	END CATCH

	

    RETURN 0

	

END








