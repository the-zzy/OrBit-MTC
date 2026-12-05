-- ============================================================
-- 需求5：工装准备情况核对（TPCK）—— 方法行改造：核对按钮直接绑定服务端过程
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 目的：减少对客户端脚本的依赖（客户端脚本编译环境不稳）。
--   「按天汇总」→ 方法行绑定 ToolingPrepCheckDoMethod（不传参 → 汇总）→ 主网格
--   「当天明细」→ 方法行绑定 ToolingPrepCheckDoMethod（传页面参数 ToolingPlanDate）→ 副网格
--   「选择Excel」「导入Excel」仍走客户端脚本（读本地文件只能靠客户端）
--
-- 方法行绑定约定（照库内既有两例核实）：
--   · 过程签名 = MES 标准 14 个固定接口参数 + 业务参数
--     （@I_Sender = 被点的方法名，@I_OrBitUserId 等客户端自动传）
--   · TxnParameter 每项是取值来源：写页面参数名 → 取该参数值
--   · RefreshGridParameter 指定结果刷进哪个网格
--
-- 幂等：已存在则对齐，不存在才插入
-- ============================================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjId CHAR(12);
SELECT @ObjId = MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'ToolingPrepCheck';

IF ISNULL(@ObjId, '') = ''
BEGIN
    RAISERROR(N'找不到事务对象 ToolingPrepCheck', 16, 1);
    RETURN;
END;

DECLARE @mid CHAR(12);

-- ---------- 按天汇总 ----------
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod
               WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'ToolingCheckSummary')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid, @ObjId, N'ToolingCheckSummary', N'03',
        N'ToolingPrepCheckDoMethod', N'', 0, N'ToolingPrepGrid',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[LocationX|1000][LocationY|22][SizeWidth|120][SizeHeight|28]',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 新增方法 ToolingCheckSummary（按天汇总 → 主网格）';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET SQLDoTxn = N'ToolingPrepCheckDoMethod', TxnParameter = N'', IsHidden = 0,
        RefreshGridParameter = N'ToolingPrepGrid', IsBeforeRunningConfirm = 0,
        IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
        PromptMessage = N'', AccessCode = N'', LabelFileSP = N'', LabelFileName = N'',
        IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N'',
        UIStyle = N'[LocationX|1000][LocationY|22][SizeWidth|120][SizeHeight|28]'
    WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'ToolingCheckSummary';
    PRINT N'>> 方法 ToolingCheckSummary 已对齐';
END

-- ---------- 当天明细 ----------
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod
               WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'ToolingCheckDetail')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid, @ObjId, N'ToolingCheckDetail', N'04',
        N'ToolingPrepCheckDoMethod', N'ToolingPlanDate', 0, N'ToolingDiffGrid',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'[LocationX|1130][LocationY|22][SizeWidth|120][SizeHeight|28]',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 新增方法 ToolingCheckDetail（当天明细 → 副网格）';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET SQLDoTxn = N'ToolingPrepCheckDoMethod', TxnParameter = N'ToolingPlanDate', IsHidden = 0,
        RefreshGridParameter = N'ToolingDiffGrid', IsBeforeRunningConfirm = 0,
        IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
        PromptMessage = N'', AccessCode = N'', LabelFileSP = N'', LabelFileName = N'',
        IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N'',
        UIStyle = N'[LocationX|1130][LocationY|22][SizeWidth|120][SizeHeight|28]'
    WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'ToolingCheckDetail';
    PRINT N'>> 方法 ToolingCheckDetail 已对齐';
END

-- ---------- 清掉已废弃的 CheckOnly（脚本版核对逻辑已移除，核对改由方法行绑定过程） ----------
DELETE FROM dbo.MESTxnObjectMethod
WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'CheckOnly';
DELETE FROM dbo.SysText
WHERE TextOwner = N'[Public Text]' AND TextModule = N'CheckOnly';

-- ---------- 按钮文案 ----------
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextOwner = N'[Public Text]' AND TextModule = N'ToolingCheckSummary')
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2,
                             Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', N'ToolingCheckSummary', N'',
            N'ToolingCheckSummary', N'按天汇总', N'', N'', N'', N'', N'', N'', GETDATE(), 0);

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextOwner = N'[Public Text]' AND TextModule = N'ToolingCheckDetail')
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2,
                             Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', N'ToolingCheckDetail', N'',
            N'ToolingCheckDetail', N'当天明细', N'', N'', N'', N'', N'', N'', GETDATE(), 0);

PRINT N'>> 按钮文案已加';
GO

-- ---------- 自检 ----------
SELECT RTRIM(m.MESTxnObjectMethodName) AS MethodName, RTRIM(m.MethodSequence) AS Seq,
       RTRIM(ISNULL(m.SQLDoTxn, N'(脚本)')) AS DoTxn,
       RTRIM(ISNULL(m.TxnParameter, N'')) AS TxnParam,
       RTRIM(ISNULL(m.RefreshGridParameter, N'')) AS RefreshGrid,
       CAST(m.IsHidden AS NVARCHAR(2)) AS HidFlag
FROM dbo.MESTxnObjectMethod m WITH(NOLOCK)
WHERE m.MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck')
ORDER BY m.MethodSequence;
GO
