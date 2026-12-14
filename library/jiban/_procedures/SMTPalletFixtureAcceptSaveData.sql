

-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.10.17>
-- Description:       SMT托盘治具验收单保存（新建 INSERT / 修改 UPDATE）
-- [元字段三一致] MainView|SaveData|SysMetadataField:
-- SMTPalletFixtureAcceptId,VendorName,AcceptDept,AcceptDate,FixtureName,ProductModel,AcceptQty,
-- HeatSpreadJudge,StructuralSupportStrengthJudge,StructuralSupportGapJudge,LoadUnloadDesignJudge,FoolProofDesignJudge,
-- PcbSlotProtrudeJudge,PcbSlotSizeJudge,LocatingPinJudge,EsdRequirementDesc,EsdSurfaceResistMin,EsdSurfaceResistMax,EsdFrictionVoltageMax,
-- SurfaceResistValue,FrictionVoltageValue,EsdProtectionJudge,SurfaceTreatmentNoDamageJudge,SurfaceTreatmentAnodizeJudge,SurfaceTreatmentMarkingJudge,
-- FinalResult,FinalResultName,AcceptInspectorCode,AcceptInspectorName,CreateDate,ModifyDate
-- =============================================
CREATE PROCEDURE [dbo].[SMTPalletFixtureAcceptSaveData]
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
    @SMTPalletFixtureAcceptId CHAR(12) = '',
    @VendorName NVARCHAR(200) = '',
    @AcceptDept NVARCHAR(100) = '',
    @AcceptDate DATETIME = NULL,
    @FixtureName NVARCHAR(200) = '',
    @ProductModel NVARCHAR(200) = '',
    @AcceptQty INT = 0,
    @HeatSpreadJudge NVARCHAR(10) = '',
    @StructuralSupportStrengthJudge NVARCHAR(10) = '',
    @StructuralSupportGapJudge NVARCHAR(10) = '',
    @LoadUnloadDesignJudge NVARCHAR(10) = '',
    @FoolProofDesignJudge NVARCHAR(10) = '',
    @PcbSlotProtrudeJudge NVARCHAR(10) = '',
    @PcbSlotSizeJudge NVARCHAR(10) = '',
    @LocatingPinJudge NVARCHAR(10) = '',
    @EsdRequirementDesc NVARCHAR(300) = '',
    @EsdSurfaceResistMin DECIMAL(18, 3) = 0,
    @EsdSurfaceResistMax DECIMAL(18, 3) = 0,
    @EsdFrictionVoltageMax DECIMAL(18, 3) = 0,
    @SurfaceResistValue DECIMAL(18, 3) = 0,
    @FrictionVoltageValue DECIMAL(18, 3) = 0,
    @EsdProtectionJudge NVARCHAR(10) = '',
    @SurfaceTreatmentNoDamageJudge NVARCHAR(10) = '',
    @SurfaceTreatmentAnodizeJudge NVARCHAR(10) = '',
    @SurfaceTreatmentMarkingJudge NVARCHAR(10) = '',
    @FinalResult VARCHAR(10) = '',
    @FinalResultName NVARCHAR(20) = '',
    @AcceptInspectorCode NVARCHAR(100) = '',
    @AcceptInspectorName NVARCHAR(100) = '',
    @CreateDate DATETIME = NULL,
    @ModifyDate DATETIME = NULL
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = N'';

        DECLARE @ModifyObject NVARCHAR(50) = N'SMTPalletFixtureAccept';
        DECLARE @ModifyType NVARCHAR(10);
        DECLARE @FieldsChanged NVARCHAR(MAX);
        DECLARE @FieldsValueOld NVARCHAR(MAX);
        DECLARE @FieldsValueNew NVARCHAR(MAX);
        DECLARE @InspectorName NVARCHAR(100) = N'';
        DECLARE @EsdJudge NVARCHAR(10) = N'';
        DECLARE @FinalResultCalc VARCHAR(10) = N'';
        DECLARE @JHeat NVARCHAR(10) = N'';
        DECLARE @JStrStrength NVARCHAR(10) = N'';
        DECLARE @JStrGap NVARCHAR(10) = N'';
        DECLARE @JLoadUnload NVARCHAR(10) = N'';
        DECLARE @JFoolProof NVARCHAR(10) = N'';
        DECLARE @JPcbProtrude NVARCHAR(10) = N'';
        DECLARE @JPcbSize NVARCHAR(10) = N'';
        DECLARE @JLocatingPin NVARCHAR(10) = N'';
        DECLARE @JSurfNoDamage NVARCHAR(10) = N'';
        DECLARE @JSurfAnodize NVARCHAR(10) = N'';
        DECLARE @JSurfMarking NVARCHAR(10) = N'';
        DECLARE @EsdReq NVARCHAR(300) = N'表面电阻和接地电阻介于1×10^4~1×10^9Ω，摩擦电压小于100V';
        DECLARE @EsdRMin DECIMAL(18, 3) = 10000;
        DECLARE @EsdRMax DECIMAL(18, 3) = 1000000000;
        DECLARE @EsdVMax DECIMAL(18, 3) = 100;

		DECLARE @ToolTypeName NVARCHAR(50)=''

   
        IF LTRIM(RTRIM(ISNULL(@I_PKId, N''))) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;

		SELECT @FixtureName=ToolNumber,@ToolTypeName=b.UserCodeName
		FROM dbo.ToolManage a LEFT JOIN dbo.UserCode b ON b.UserCodeId = a.ToolTypeId
		--WHERE a.ToolNumber='C19034'
		WHERE ToolManageId=@I_ParentPKId 
		IF ISNULL(@FixtureName,'')=''
		BEGIN
            SET @I_ReturnMessage = N'ServerMessage:治具编号未找到，请刷新界面重试!';
            RETURN -1;
        END;
		IF ISNULL(@ToolTypeName,'')<>'治具'
		BEGIN  
			SET @I_ReturnMessage = N'ServerMessage:当前设备不属于治具，不允许创建验收单!';
            RETURN -1;
		END 

        IF EXISTS (SELECT 1 FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK) WHERE SMTPalletFixtureAcceptId = @I_PKId)
        BEGIN
            SELECT
                @VendorName = COALESCE(NULLIF(LTRIM(RTRIM(@VendorName)), N''), VendorName),
                @AcceptDept = COALESCE(NULLIF(LTRIM(RTRIM(@AcceptDept)), N''), AcceptDept),
                @FixtureName = COALESCE(NULLIF(LTRIM(RTRIM(@FixtureName)), N''), FixtureName),
                @ProductModel = COALESCE(NULLIF(LTRIM(RTRIM(@ProductModel)), N''), ProductModel),
                @AcceptQty = CASE WHEN ISNULL(@AcceptQty, 0) < 1 THEN AcceptQty ELSE @AcceptQty END
            FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK)
            WHERE SMTPalletFixtureAcceptId = @I_PKId;
        END;

        SET @VendorName = LTRIM(RTRIM(ISNULL(@VendorName, N'')));
        SET @AcceptDept = LTRIM(RTRIM(ISNULL(@AcceptDept, N'')));
        SET @FixtureName = LTRIM(RTRIM(ISNULL(@FixtureName, N'')));
        SET @ProductModel = LTRIM(RTRIM(ISNULL(@ProductModel, N'')));
        SET @AcceptInspectorCode = LTRIM(RTRIM(ISNULL(@AcceptInspectorCode, N'')));
        SET @FinalResult = LTRIM(RTRIM(ISNULL(@FinalResult, N'')));

        IF @VendorName = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:供应商名称不能为空';
            SET @I_ExceptionFieldName = N'VendorName';
            RETURN -1;
        END;

        IF @ProductModel = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:产品型号不能为空';
            SET @I_ExceptionFieldName = N'ProductModel';
            RETURN -1;
        END;

        IF ISNULL(@AcceptQty, 0) < 1
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:验收数量必须大于0';
            SET @I_ExceptionFieldName = N'AcceptQty';
            RETURN -1;
        END;

        IF @AcceptInspectorCode <> N''
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM dbo.PersonInfo WITH (NOLOCK)
                WHERE PersonNumber = @AcceptInspectorCode AND  IsActivity  = 1
            )
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:验收人工号'+@AcceptInspectorCode+'不存在或已停用';
                SET @I_ExceptionFieldName = N'AcceptInspectorCode';
                RETURN -1;
            END;

            SELECT TOP 1 @AcceptInspectorName = PersonName
            FROM dbo.PersonInfo WITH (NOLOCK)
                WHERE PersonNumber = @AcceptInspectorCode AND  IsActivity  = 1
        END
        

        DECLARE @JudgeFields TABLE (Seq INT, FieldName NVARCHAR(50), FieldCn NVARCHAR(80), FieldValue NVARCHAR(10));
        INSERT INTO @JudgeFields (Seq, FieldName, FieldCn, FieldValue) VALUES
            (1, N'HeatSpreadJudge', N'热传播-透气孔设计', @HeatSpreadJudge),
            (2, N'StructuralSupportStrengthJudge', N'结构支撑-强度足够不干涉贴片', @StructuralSupportStrengthJudge),
            (3, N'StructuralSupportGapJudge', N'结构支撑-支撑边与器件水平距离>1mm', @StructuralSupportGapJudge),
            (4, N'LoadUnloadDesignJudge', N'放取设计-扣手位及加强', @LoadUnloadDesignJudge),
            (5, N'FoolProofDesignJudge', N'防呆设计-正反面防呆', @FoolProofDesignJudge),
            (6, N'PcbSlotProtrudeJudge', N'PCB槽-印刷面突出<0.15mm', @PcbSlotProtrudeJudge),
            (7, N'PcbSlotSizeJudge', N'PCB槽-槽长宽单边0.15±0.05mm', @PcbSlotSizeJudge),
            (8, N'LocatingPinJudge', N'定位销-比PCB低0.1mm以上', @LocatingPinJudge),
            (9, N'SurfaceTreatmentNoDamageJudge', N'表面处理-无破损无毛刺锐角', @SurfaceTreatmentNoDamageJudge),
            (10, N'SurfaceTreatmentAnodizeJudge', N'表面处理-铝合金阳极氧化', @SurfaceTreatmentAnodizeJudge),
            (11, N'SurfaceTreatmentMarkingJudge', N'表面处理-二维码/箭头/面别标识', @SurfaceTreatmentMarkingJudge);

        IF EXISTS (
            SELECT 1 FROM @JudgeFields
            WHERE LTRIM(RTRIM(ISNULL(FieldValue, N''))) <> N''
              AND LTRIM(RTRIM(FieldValue)) NOT IN (N'OK', N'NG')
        )
        BEGIN
            SELECT TOP 1 @I_ExceptionFieldName = FieldName
            FROM @JudgeFields
            WHERE LTRIM(RTRIM(ISNULL(FieldValue, N''))) <> N''
              AND LTRIM(RTRIM(FieldValue)) NOT IN (N'OK', N'NG')
            ORDER BY Seq;
            SET @I_ReturnMessage = N'ServerMessage:检验结果只能为 OK 或 NG';
            RETURN -1;
        END;

        DECLARE @MissInspect NVARCHAR(500) = N'';
        SELECT @MissInspect = STUFF((
            SELECT N'、' + FieldCn
            FROM @JudgeFields
            WHERE LTRIM(RTRIM(ISNULL(FieldValue, N''))) NOT IN (N'OK', N'NG')
            ORDER BY Seq
            FOR XML PATH(''), TYPE
        ).value(N'.', N'NVARCHAR(500)'), 1, 1, N'');
        SET @MissInspect = ISNULL(@MissInspect, N'');

        SELECT TOP 1 @I_ExceptionFieldName = FieldName
        FROM @JudgeFields
        WHERE LTRIM(RTRIM(ISNULL(FieldValue, N''))) NOT IN (N'OK', N'NG')
        ORDER BY Seq;

        IF ISNULL(@SurfaceResistValue, 0) <= 0
        BEGIN
            SET @MissInspect = @MissInspect + N'、静电-表面电阻测量值';
            IF ISNULL(@I_ExceptionFieldName, N'') = N''
                SET @I_ExceptionFieldName = N'SurfaceResistValue';
        END;

        IF ISNULL(@FrictionVoltageValue, 0) <= 0   
        BEGIN
            SET @MissInspect = @MissInspect + N'、静电-摩擦电压测量值';
            IF ISNULL(@I_ExceptionFieldName, N'') = N''
                SET @I_ExceptionFieldName = N'FrictionVoltageValue';
        END;

        IF @MissInspect <> N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请填写检验项目：' + STUFF(@MissInspect, 1, 1, N'');
            RETURN -1;
        END;

        IF EXISTS (SELECT 1 FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK) WHERE SMTPalletFixtureAcceptId = @I_PKId)
        BEGIN
            SELECT
                @EsdReq = EsdRequirementDesc,
                @EsdRMin = EsdSurfaceResistMin,
                @EsdRMax = EsdSurfaceResistMax,
                @EsdVMax = EsdFrictionVoltageMax
            FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK)
            WHERE SMTPalletFixtureAcceptId = @I_PKId;
        END
        ELSE
        BEGIN
            IF LTRIM(RTRIM(ISNULL(@EsdRequirementDesc, N''))) <> N''
                SET @EsdReq = LTRIM(RTRIM(@EsdRequirementDesc));
            IF ISNULL(@EsdSurfaceResistMin, 0) > 0 SET @EsdRMin = @EsdSurfaceResistMin;
            IF ISNULL(@EsdSurfaceResistMax, 0) > 0 SET @EsdRMax = @EsdSurfaceResistMax;
            IF ISNULL(@EsdFrictionVoltageMax, 0) > 0 SET @EsdVMax = @EsdFrictionVoltageMax;
        END;

        EXEC dbo.SMTPalletFixtureAcceptApplyEsdJudge
            @SurfaceResistValue = @SurfaceResistValue,
            @FrictionVoltageValue = @FrictionVoltageValue,
            @EsdSurfaceResistMin = @EsdRMin,
            @EsdSurfaceResistMax = @EsdRMax,
            @EsdFrictionVoltageMax = @EsdVMax,
            @EsdProtectionJudge = @EsdJudge OUTPUT;

        IF EXISTS (SELECT 1 FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK) WHERE SMTPalletFixtureAcceptId = @I_PKId)
        BEGIN
            SELECT
                @JHeat = HeatSpreadJudge,
                @JStrStrength = StructuralSupportStrengthJudge,
                @JStrGap = StructuralSupportGapJudge,
                @JLoadUnload = LoadUnloadDesignJudge,
                @JFoolProof = FoolProofDesignJudge,
                @JPcbProtrude = PcbSlotProtrudeJudge,
                @JPcbSize = PcbSlotSizeJudge,
                @JLocatingPin = LocatingPinJudge,
                @JSurfNoDamage = SurfaceTreatmentNoDamageJudge,
                @JSurfAnodize = SurfaceTreatmentAnodizeJudge,
                @JSurfMarking = SurfaceTreatmentMarkingJudge
            FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK)
            WHERE SMTPalletFixtureAcceptId = @I_PKId;
        END;

        IF @HeatSpreadJudge IN (N'OK', N'NG') SET @JHeat = @HeatSpreadJudge;
        IF @StructuralSupportStrengthJudge IN (N'OK', N'NG') SET @JStrStrength = @StructuralSupportStrengthJudge;
        IF @StructuralSupportGapJudge IN (N'OK', N'NG') SET @JStrGap = @StructuralSupportGapJudge;
        IF @LoadUnloadDesignJudge IN (N'OK', N'NG') SET @JLoadUnload = @LoadUnloadDesignJudge;
        IF @FoolProofDesignJudge IN (N'OK', N'NG') SET @JFoolProof = @FoolProofDesignJudge;
        IF @PcbSlotProtrudeJudge IN (N'OK', N'NG') SET @JPcbProtrude = @PcbSlotProtrudeJudge;
        IF @PcbSlotSizeJudge IN (N'OK', N'NG') SET @JPcbSize = @PcbSlotSizeJudge;
        IF @LocatingPinJudge IN (N'OK', N'NG') SET @JLocatingPin = @LocatingPinJudge;
        IF @SurfaceTreatmentNoDamageJudge IN (N'OK', N'NG') SET @JSurfNoDamage = @SurfaceTreatmentNoDamageJudge;
        IF @SurfaceTreatmentAnodizeJudge IN (N'OK', N'NG') SET @JSurfAnodize = @SurfaceTreatmentAnodizeJudge;
        IF @SurfaceTreatmentMarkingJudge IN (N'OK', N'NG') SET @JSurfMarking = @SurfaceTreatmentMarkingJudge;

        EXEC dbo.SMTPalletFixtureAcceptApplyFinalJudge
            @HeatSpreadJudge = @JHeat,
            @StructuralSupportStrengthJudge = @JStrStrength,
            @StructuralSupportGapJudge = @JStrGap,
            @LoadUnloadDesignJudge = @JLoadUnload,
            @FoolProofDesignJudge = @JFoolProof,
            @PcbSlotProtrudeJudge = @JPcbProtrude,
            @PcbSlotSizeJudge = @JPcbSize,
            @LocatingPinJudge = @JLocatingPin,
            @EsdProtectionJudge = @EsdJudge,
            @SurfaceTreatmentNoDamageJudge = @JSurfNoDamage,
            @SurfaceTreatmentAnodizeJudge = @JSurfAnodize,
            @SurfaceTreatmentMarkingJudge = @JSurfMarking,
            @FinalResult = @FinalResultCalc OUTPUT;

        SET @FinalResult = @FinalResultCalc;

        IF NOT EXISTS (SELECT 1 FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK) WHERE SMTPalletFixtureAcceptId = @I_PKId)
        BEGIN
            SET @AcceptDate = ISNULL(@AcceptDate, GETDATE());

            INSERT INTO dbo.SMTPalletFixtureAccept (
                SMTPalletFixtureAcceptId, VendorName, AcceptDept, AcceptDate, FixtureName, ProductModel, AcceptQty,
                HeatSpreadJudge, StructuralSupportStrengthJudge, StructuralSupportGapJudge,
                LoadUnloadDesignJudge, FoolProofDesignJudge,
                PcbSlotProtrudeJudge, PcbSlotSizeJudge, LocatingPinJudge,
                EsdRequirementDesc, EsdSurfaceResistMin, EsdSurfaceResistMax, EsdFrictionVoltageMax,
                SurfaceResistValue, FrictionVoltageValue, EsdProtectionJudge,
                SurfaceTreatmentNoDamageJudge, SurfaceTreatmentAnodizeJudge, SurfaceTreatmentMarkingJudge,
                FinalResult, AcceptInspectorCode, AcceptInspectorName, CreateUserId, CreateDate, ModifyDate, IsCancel
            )
            VALUES (
                @I_PKId, @VendorName, @AcceptDept, @AcceptDate, @FixtureName, @ProductModel, @AcceptQty,
                @JHeat, @JStrStrength, @JStrGap, @JLoadUnload, @JFoolProof, @JPcbProtrude, @JPcbSize, @JLocatingPin,
                @EsdReq, @EsdRMin, @EsdRMax, @EsdVMax,
                ISNULL(@SurfaceResistValue, 0), ISNULL(@FrictionVoltageValue, 0), @EsdJudge,
                @JSurfNoDamage, @JSurfAnodize, @JSurfMarking,
                @FinalResultCalc,
                @AcceptInspectorCode, ISNULL(@AcceptInspectorName, N''), @I_OrBitUserId, GETDATE(), GETDATE(), 0
            );

            SET @I_IsNewRow = 1;
            SET @ModifyType = N'Insert';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
        END
        ELSE
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.SMTPalletFixtureAccept WITH (NOLOCK) WHERE SMTPalletFixtureAcceptId = @I_PKId AND IsCancel = 0)
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:记录不存在或已删除';
                RETURN -1;
            END;

            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;

            UPDATE dbo.SMTPalletFixtureAccept
            SET
                VendorName = @VendorName,
                AcceptDept = @AcceptDept,
                FixtureName = @FixtureName,
                ProductModel = @ProductModel,
                AcceptQty = @AcceptQty,
                HeatSpreadJudge = @JHeat,
                StructuralSupportStrengthJudge = @JStrStrength,
                StructuralSupportGapJudge = @JStrGap,
                LoadUnloadDesignJudge = @JLoadUnload,
                FoolProofDesignJudge = @JFoolProof,
                PcbSlotProtrudeJudge = @JPcbProtrude,
                PcbSlotSizeJudge = @JPcbSize,
                LocatingPinJudge = @JLocatingPin,
                SurfaceResistValue = ISNULL(@SurfaceResistValue, SurfaceResistValue),
                FrictionVoltageValue = ISNULL(@FrictionVoltageValue, FrictionVoltageValue),
                EsdProtectionJudge = @EsdJudge,
                SurfaceTreatmentNoDamageJudge = @JSurfNoDamage,
                SurfaceTreatmentAnodizeJudge = @JSurfAnodize,
                SurfaceTreatmentMarkingJudge = @JSurfMarking,
                FinalResult = @FinalResultCalc,
                AcceptInspectorCode = @AcceptInspectorCode,
                AcceptInspectorName = @AcceptInspectorName,
                ModifyDate = GETDATE()
            WHERE SMTPalletFixtureAcceptId = @I_PKId;

            SET @ModifyType = N'Update';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;
            EXEC dbo.SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;
        END;

        IF ISNULL(@FieldsChanged, N'') <> N''
            EXEC dbo.SysWriteInModifyHistory @ObjectName = @ModifyObject, @TablePKId = @I_PKId,
                @ModifyType = @ModifyType, @UserName = @I_OrBitUserName, @ModifyHistory = @FieldsChanged;

        SET @I_ReturnMessage = N'ServerMessage:操作成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            N'SMTPalletFixtureAcceptSaveData', N'SQL_EXCEPTION', N'CATCH',
            N'托盘治具验收单保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
