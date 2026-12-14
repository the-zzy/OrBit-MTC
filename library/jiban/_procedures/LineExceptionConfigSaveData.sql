
-- =============================================
-- 2. LineExceptionConfig SaveData - 保存数据（新增/更新）
-- =============================================
CREATE PROCEDURE [dbo].[LineExceptionConfigSaveData]
  -- 系统固定接口参数
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_IsNewRow BIT = 0 OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_SourcePKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = '',
    
    -- 业务字段参数
    @WorkcenterName NVARCHAR(100) = '',       -- 工作中心名称（输入）
    @ConfigType VARCHAR(50) = '',
    @CreateUserNa NVARCHAR(50) = '',          -- 责任人工号（输入）
    @HandlerUserName NVARCHAR(50) = '',     -- 责任人上级工号（输入）
    @IsActive BIT = 1,
    @ExceptionEquipment NVARCHAR(50) = '',
    @Remark NVARCHAR(500) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        
       
        -- 初始化输出参数
        SET @I_ReturnMessage = '';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = '';
        
        -- 修改历史记录变量
        DECLARE @ModifyObject NVARCHAR(50) = 'LineExceptionConfig';
        DECLARE @ModifyType NVARCHAR(10);
        DECLARE @FieldsChanged NVARCHAR(MAX);
        DECLARE @FieldsValueOld NVARCHAR(MAX);
        DECLARE @FieldsValueNew NVARCHAR(MAX);
        
        -- 人员ID变量
        DECLARE @CreateUserId CHAR(12);
        DECLARE @HandlerUserId CHAR(12);
        DECLARE @WorkcenterId CHAR(12);
        
        -- 检查主键
        IF LTRIM(@I_PKId) = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;
        
      -- 根据工作中心名称查询WorkcenterId
        SELECT @WorkcenterId = WorkcenterId
        FROM dbo.Workcenter WITH(NOLOCK)
        WHERE WorkcenterName = @WorkcenterName
          AND IsActivity = 1;
        
         -- ========== 新增：工号验证和转换 ==========
        -- 责任人和责任人上级的关联验证
        IF LTRIM(@CreateUserNa) = '' AND LTRIM(@HandlerUserName) <> ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:填写责任人上级时，责任人也必须填写';
            SET @I_ExceptionFieldName = 'CreateUserNa';
            RETURN -1;
        END;
        
        IF LTRIM(@CreateUserNa) <> '' AND LTRIM(@HandlerUserName) = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:填写责任人时，责任人上级也必须填写';
            SET @I_ExceptionFieldName = 'HandlerUserNumber';
            RETURN -1;
        END;
        
        -- 责任人工号验证（如果填写了）
        IF LTRIM(@CreateUserNa) <> ''
        BEGIN
            -- 根据责任人工号查询PersonInfoId
            SELECT @CreateUserId = PersonInfoId
            FROM dbo.PersonInfo WITH(NOLOCK)
            WHERE PersonNumber = @CreateUserNa
              AND IsActivity = 1;
            
            IF @CreateUserId IS NULL
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:责任人工号[' + @CreateUserNa + N']在系统中不存在或已停用';
                SET @I_ExceptionFieldName = 'CreateUserNa';
                RETURN -1;
            END;
        END;
        
        -- 验证责任人上级工号（如果填写了）
        IF LTRIM(@HandlerUserName) <> ''
        BEGIN
            -- 根据责任人上级工号查询PersonInfoId
            SELECT @HandlerUserId = PersonInfoId
            FROM dbo.PersonInfo WITH(NOLOCK)
            WHERE PersonNumber = @HandlerUserName
              AND IsActivity = 1;
            
            IF @HandlerUserId IS NULL
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:责任人上级工号[' + @HandlerUserName + N']在系统中不存在或已停用';
                SET @I_ExceptionFieldName = 'HandlerUserNumber';
                RETURN -1;
            END;
        END;
        -- 业务规则验证：检查唯一性（工作中心+配置类型）
      -- 业务规则验证：检查唯一性
        -- 当选择设备异常时：线体+设备异常+设备明细 三者组合不能重复
        -- 当选择其他异常时：线体+异常类型 两者组合不能重复
        IF @ConfigType = '设备异常'
        BEGIN
            -- 设备异常：检查 线体+设备异常+设备明细 的唯一性
            IF EXISTS (
                SELECT 1 
                FROM LineExceptionConfig WITH(NOLOCK)
                WHERE WorkcenterId = @WorkcenterId 
                    AND ConfigType = @ConfigType
                    AND ExceptionEquipment = @ExceptionEquipment
                    AND LineExceptionConfigId <> @I_PKId
            )
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:该工作中心的设备异常配置已存在（线体+设备异常+设备明细重复）';
                SET @I_ExceptionFieldName = 'ConfigValue';
                RETURN -1;
            END;
        END
        ELSE
        BEGIN
            -- 其他异常：检查 线体+异常类型 的唯一性
            IF EXISTS (
                SELECT 1 
                FROM LineExceptionConfig WITH(NOLOCK)
                WHERE WorkcenterId = @WorkcenterId 
                    AND ConfigType = @ConfigType
                    AND LineExceptionConfigId <> @I_PKId
            )
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:该工作中心的配置类型已存在';
                SET @I_ExceptionFieldName = 'ConfigType';
                RETURN -1;
            END;
        END;
		   -- ========== 新增：条件必填验证 ==========
        -- 如果ConfigType=异常设备，则ExceptionEquipment必填
        IF @ConfigType = N'异常设备' AND LTRIM(ISNULL(@ExceptionEquipment, '')) = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:配置类型为异常设备时，异常设备字段必须填写';
            SET @I_ExceptionFieldName = 'ExceptionEquipment';
            RETURN -1;
        END;

		
        
       -- 判断新增还是更新
        IF NOT EXISTS (SELECT 1 FROM LineExceptionConfig WITH(NOLOCK) WHERE LineExceptionConfigId = @I_PKId)
        BEGIN
            -- 新增记录
            INSERT INTO LineExceptionConfig (
                LineExceptionConfigId,
                WorkcenterId,
                ConfigType,
              
                HandlerUserId,
                IsActive,
                ExceptionEquipment,
                CreateUserId,
                CreateDate,
                ModifyUserId,
                ModifyDate,
                Remark
            )
            VALUES (
                @I_PKId,
                @WorkcenterId,
                @ConfigType,
          
                @HandlerUserId,              -- 责任人上级ID
                @IsActive,
                @ExceptionEquipment,
                @CreateUserId,               -- 责任人ID
                GETDATE(),
                @I_OrBitUserId,
                GETDATE(),
                @Remark
            );
            
            SET @I_IsNewRow = 1;
            SET @ModifyType = 'Insert';
            
            -- 获取新增后的字段值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
        END
        ELSE
        BEGIN
            -- 更新前获取旧值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;
            
            -- 更新记录
            UPDATE LineExceptionConfig SET
                WorkcenterId = @WorkcenterId,
                ConfigType = @ConfigType,
          
                HandlerUserId = @HandlerUserId,      -- 责任人上级ID
                IsActive = @IsActive,
                ExceptionEquipment = @ExceptionEquipment,
                CreateUserId = @CreateUserId,        -- 责任人ID
                ModifyUserId = @I_OrBitUserId,
                ModifyDate = GETDATE(),
                Remark = @Remark
            WHERE LineExceptionConfigId = @I_PKId;
            
            SET @ModifyType = 'Update';
            
            -- 更新后获取新值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;
            
            -- 对比差异
            EXEC SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;
        END;
        
        -- ========== 新增：自动同步责任人上级 ==========
        -- 如果存在其他记录的责任人（CreateUserId）与当前记录相同
        -- 则自动将这些记录的责任人上级（HandlerUserId）同步为当前值
        UPDATE LineExceptionConfig 
        SET HandlerUserId = @HandlerUserId,
            ModifyUserId = @I_OrBitUserId,
            ModifyDate = GETDATE()
        WHERE CreateUserId = @CreateUserId              -- 相同的责任人
          AND LineExceptionConfigId <> @I_PKId          -- 排除当前记录
          AND ISNULL(HandlerUserId, '') <> @HandlerUserId;  -- 只更新不同的
        
        -- 写入修改历史（只有变化时才写入）
        IF @FieldsChanged <> ''
        BEGIN
            EXEC [dbo].[SysWriteInModifyHistory]
                @ObjectName = @ModifyObject,
                @TablePKId = @I_PKId,
                @ModifyType = @ModifyType,
                @UserName = @I_OrBitUserName,
                @ModifyHistory = @FieldsChanged;
        END;
        
        SET @I_ReturnMessage = N'ServerMessage:保存成功';
        RETURN 0;
        
    END TRY
    BEGIN CATCH
        -- 记录异常到 SqlProcedureIssueLog
        DECLARE @ErrorMessage NVARCHAR(MAX) = ERROR_MESSAGE();
        DECLARE @ErrorLine INT = ERROR_LINE();
        DECLARE @ErrorNumber INT = ERROR_NUMBER();
        DECLARE @ErrorProcedure NVARCHAR(128) = ERROR_PROCEDURE();
        
        INSERT INTO SqlProcedureIssueLog (
            ProcName,
            ErrMessage,
            ErrLine,
            ErrNumber,
            StepCode,
            ParamBrief,
            OrBitUserId,
            CreateDate
        )
        VALUES (
            @ErrorProcedure,
            @ErrorMessage,
            @ErrorLine,
            @ErrorNumber,
            '',
            '',
            @I_OrBitUserId,
            GETDATE()
        );
        
        SET @I_ReturnMessage = N'ServerMessage:保存失败 - ' + @ErrorMessage;
        RETURN -1;
    END CATCH
END;
