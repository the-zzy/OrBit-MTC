-- =============================================
-- Author:      <Agent>
-- Create date: <2026-11-23>
-- Description: SMT料站表BOM对比 · 新增「替代料使用情况」网格 + 两个隐藏方法
--              1) 前置：先执行 Txn_SMTStationBomCompare_Substitute.sql（过程须已在库）
--              2) 网格参数 SubstituteList（右侧空白区，x1510 y156，470x435）
--              3) 隐藏方法 GridSubstitute      → 对比按钮脚本 Scripter.RunMethod("GridSubstitute");
--              4) 隐藏方法 GridSubstituteClear → 清空按钮脚本 Scripter.RunMethod("GridSubstituteClear");
--              5) 补 4 条 SysText（网格标题 + 3 个新列名；POSNR/MaterialCode 沿用已有翻译）
--
-- 触发方式：master 在 ObjectScript 里自行调用，本件不挂按钮、不写 LinkToValueListParameter。
-- 幂等：可重复执行；按对象名定位，不写死 ID。
-- 目标库：基板【正式】jiban-mes-prod
-- =============================================
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjId CHAR(12);
DECLARE @pid   CHAR(12);
DECLARE @mid   CHAR(12);

SELECT @ObjId = MESTxnObjectId
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'SMTStationBomCompare';

IF ISNULL(@ObjId, '') = ''
BEGIN
    RAISERROR(N'找不到事务对象 SMTStationBomCompare，未执行', 16, 1);
    RETURN;
END;

-- ========== 0) 前置校验：替代料过程必须已在库内 ==========
IF OBJECT_ID(N'dbo.Txn_SMTStationBomCompare_Substitute', N'P') IS NULL
BEGIN
    RAISERROR(N'库内没有过程 Txn_SMTStationBomCompare_Substitute，请先执行 Txn_SMTStationBomCompare_Substitute.sql', 16, 1);
    RETURN;
END;

-- ========== 1) 网格参数：替代料使用情况 ==========
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'SubstituteList')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;

    INSERT INTO dbo.MESTxnObjectParameter
        (MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
         IsGrid, IsReadOnly, IsHidden, IsValueListUsage, IsMustInput, IsPicture, IsSplitLine,
         ControlLine, ValueList, LinkToValueListParameter, DefaultValue, UIStyleLabel, UIStyleControl)
    VALUES
        (@pid, @ObjId, N'SubstituteList', N'C', N'18',
         1, 0, 0, 0, 0, 0, 0,
         10, N'', N'', N'',
         N'[Anchor|Top,Left][BackColor|White][ForeColor|Green][Font|微软雅黑, 11pt, style=Bold][LocationX|1518][LocationY|130]',
         N'[Anchor|Top,Left][Font|微软雅黑, 9pt][LocationX|1510][LocationY|156][SizeHeight|435][SizeWidth|470][ForeColor|ControlText]');

    PRINT N'>> 新增网格参数 SubstituteList（x1510 y156 470x435）';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET    IsGrid = 1, IsHidden = 0, IsReadOnly = 0,
           ControlLine = 10,
           UIStyleLabel   = N'[Anchor|Top,Left][BackColor|White][ForeColor|Green][Font|微软雅黑, 11pt, style=Bold][LocationX|1518][LocationY|130]',
           UIStyleControl = N'[Anchor|Top,Left][Font|微软雅黑, 9pt][LocationX|1510][LocationY|156][SizeHeight|435][SizeWidth|470][ForeColor|ControlText]'
    WHERE  MESTxnObjectId = @ObjId AND TxnParameterName = N'SubstituteList';

    PRINT N'>> 网格参数 SubstituteList 已存在，布局已对齐';
END;

-- ========== 2) 隐藏方法：GridSubstitute ==========
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'GridSubstitute')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;

    INSERT INTO dbo.MESTxnObjectMethod
        (MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence, SQLDoTxn,
         TxnParameter, IsHidden, RefreshGridParameter, ButtonPicture, UIStyle)
    VALUES
        (@mid, @ObjId, N'GridSubstitute', N'12', N'Txn_SMTStationBomCompare_Substitute',
         N'MOName', 1, N'SubstituteList', N'', N'');

    PRINT N'>> 新增隐藏方法 GridSubstitute → Txn_SMTStationBomCompare_Substitute（刷新 SubstituteList）';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    IsHidden = 1,
           SQLDoTxn = N'Txn_SMTStationBomCompare_Substitute',
           TxnParameter = N'MOName',
           RefreshGridParameter = N'SubstituteList'
    WHERE  MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'GridSubstitute';

    PRINT N'>> 隐藏方法 GridSubstitute 已存在，定义已对齐';
END;

-- ========== 3) 隐藏方法：GridSubstituteClear ==========
IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'GridSubstituteClear')
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;

    INSERT INTO dbo.MESTxnObjectMethod
        (MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence, SQLDoTxn,
         TxnParameter, IsHidden, RefreshGridParameter, ButtonPicture, UIStyle)
    VALUES
        (@mid, @ObjId, N'GridSubstituteClear', N'13', N'Txn_SMTStationBomCompare_Substitute',
         N'', 1, N'SubstituteList', N'', N'');

    PRINT N'>> 新增隐藏方法 GridSubstituteClear → Txn_SMTStationBomCompare_Substitute（刷新 SubstituteList）';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    IsHidden = 1,
           SQLDoTxn = N'Txn_SMTStationBomCompare_Substitute',
           TxnParameter = N'',
           RefreshGridParameter = N'SubstituteList'
    WHERE  MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'GridSubstituteClear';

    PRINT N'>> 隐藏方法 GridSubstituteClear 已存在，定义已对齐';
END;

-- ========== 4) SysText：网格标题 + 3 个新列名翻译 ==========
-- POSNR / MaterialCode 已在 [Public Text] 有翻译（订单行项目 / 物料编码），此处不覆盖
DECLARE @Rows TABLE (TextModule NVARCHAR(100), Text2 NVARCHAR(500));

INSERT INTO @Rows (TextModule, Text2) VALUES
    (N'SubstituteList', N'替代料使用情况'),
    (N'SubNeedQty',     N'需求'),
    (N'SubBomQty',      N'BOM/板'),
    (N'SubIssuedQty',   N'已发');

DECLARE @Module NVARCHAR(100), @Text2 NVARCHAR(500);

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT TextModule, Text2 FROM @Rows;
OPEN cur;
FETCH NEXT FROM cur INTO @Module, @Text2;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextModule = @Module AND TextOwner = N'[Public Text]')
    BEGIN
        EXEC [dbo].[SysTextSaveModuleValue]
            @TextModule = @Module, @Text1 = @Module, @Text2 = @Text2,
            @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';
        PRINT N'>> 新增翻译 ' + @Module + N' = ' + @Text2;
    END
    ELSE IF EXISTS (SELECT 1 FROM dbo.SysText WHERE TextModule = @Module AND TextOwner = N'[Public Text]' AND ISNULL(Text2, N'') = N'')
    BEGIN
        UPDATE dbo.SysText SET Text2 = @Text2
        WHERE TextModule = @Module AND TextOwner = N'[Public Text]';
        PRINT N'>> 补空翻译 ' + @Module + N' = ' + @Text2;
    END
    ELSE
    BEGIN
        PRINT N'>> 跳过（已有文案，不覆盖）' + @Module;
    END;

    FETCH NEXT FROM cur INTO @Module, @Text2;
END;
CLOSE cur;
DEALLOCATE cur;

-- ========== 5) 核对 ==========
SELECT p.TxnParameterName AS 字段, p.ParameterSequence AS 序号, p.IsGrid AS 网格, p.IsHidden AS 隐藏,
       ISNULL(p.UIStyleControl, N'') AS 控件样式
FROM   dbo.MESTxnObjectParameter p WITH(NOLOCK)
WHERE  p.MESTxnObjectId = @ObjId
ORDER  BY p.ParameterSequence;

SELECT m.MESTxnObjectMethodName AS 方法, m.MethodSequence AS 序号, m.IsHidden AS 隐藏,
       m.SQLDoTxn AS 过程, m.TxnParameter AS 入参, ISNULL(m.RefreshGridParameter, N'') AS 刷新网格
FROM   dbo.MESTxnObjectMethod m WITH(NOLOCK)
WHERE  m.MESTxnObjectId = @ObjId
ORDER  BY m.MethodSequence;

SELECT TextModule AS 节点, Text2 AS 中文
FROM   dbo.SysText WITH(NOLOCK)
WHERE  TextOwner = N'[Public Text]'
  AND  TextModule IN (N'SubstituteList', N'SubNeedQty', N'SubBomQty', N'SubIssuedQty')
ORDER  BY TextModule;
