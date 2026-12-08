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
