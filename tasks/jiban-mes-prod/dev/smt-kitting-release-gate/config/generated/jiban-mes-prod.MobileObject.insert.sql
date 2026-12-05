-- =============================================
-- Description:	SMT 套料检查（新）—— 界面挂载配置（模板）
-- Remark:		占位符（双花括号包 XXX_ID）由 var/gen_config.py 按目标库实时计算后替换，
--              正式库与测试库的 ID 计数器不同，必须生成后再执行
--              两处挂载：
--                A. PDA 端：移动事务对象，挂在 OrDroid_MobileObject 的 OD0100000005 组末位
--                B. PC  端：普通插件，挂在 SysMenu 的 01.SMT 组末位
--              幂等：按名称/关键字查已存在对象复用，不重复插入
-- =============================================

DECLARE @MboId CHAR(12) = '';
DECLARE @MethodScan CHAR(12) = '';
DECLARE @MethodOk CHAR(12) = '';
DECLARE @MethodList CHAR(12) = '';
DECLARE @MountId CHAR(12) = '';
DECLARE @ParamId CHAR(12) = '';

------------------------------------------------------------
-- A. 移动事务对象（PDA 端）
------------------------------------------------------------
SELECT TOP 1 @MboId = MobileObjectId FROM dbo.MobileObject WHERE MobileObjectName = 'SMTKittingAudit';
IF ISNULL(@MboId, '') = ''
BEGIN
    SET @MboId = 'MBO100000198';
    INSERT INTO dbo.MobileObject
        (MobileObjectId, MobileObjectName, MobileObjectDesc, IsActivity, ColumnCount, FieldWidth, FieldSpace, MsgCount, AccessCode, CreateDate)
    VALUES
        (@MboId, 'SMTKittingAudit', N'（新）SMT套料检查', 1, 3, 76, 1, 5, '', GETDATE());
END;
ELSE
    -- 三列布局（跟旧的「SMT 套料检查」一样：工单号/操作员/产能小时 一行，字段大小一致）；
    -- 已存在的行也要改，否则重跑补不上
    UPDATE dbo.MobileObject
    SET ColumnCount = 3, FieldWidth = 76, FieldSpace = 1, MobileObjectDesc = N'（新）SMT套料检查'
    WHERE MobileObjectId = @MboId;

-- 方法：01 核对 / 02 点OK / 03 异常清单
-- ⚠️ IsHidden 必须是 0，否则页面上不出按钮，输入完四个字段就没法往下走。
--    已存在的行也要 UPDATE 一次，否则重跑补不上。
-- ⚠️ TxnParameter 只列**页面上真实存在**的参数。
--    之前把 MOId/ProductId/MachineModel/SMTMountId 这些隐藏参数也列进去了，
--    客户端会把上一次扫描的值带过来，工单/机台一换就串号。
-- 核对方法：**隐藏**（IsHidden=1）。
--   触发方式 = 机台号输入框挂联动方法 '[KittingScan]'（见参数段），
--   扫完/输完机台号客户端自动跑，结果集1 刷差异明细网格、结果集2 回填统计字段，
--   页面**不再出「核对」按钮**（同插件 MBO10000003H 的 MachineScan 一个套路）。
SELECT TOP 1 @MethodScan = MobileObjectMethodId FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId AND MobileObjectMethodName = 'KittingScan';
IF ISNULL(@MethodScan, '') = ''
BEGIN
    SET @MethodScan = 'MBOM000001QJ';
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        (@MethodScan, @MboId, 'KittingScan', '01', 'PDA_SMTKittingAudit',
         N'MOName,Side,MachineNumber,Operator,Capacity,SMTMountName,KittingMachineNumber,AbnormalCount,SlotTotal,SlotOK,SlotDataIssue,ReplaceCount,KittingResult,KittingList',
         1, 0, 'KittingList', '0', GETDATE());
END;
ELSE
    -- 核对时直接把差异明细刷到网格
    UPDATE dbo.MobileObjectMethod
    SET    IsHidden = 1,
           RefreshGridParameter = 'KittingList',
           TxnParameter = N'MOName,Side,MachineNumber,Operator,Capacity,SMTMountName,KittingMachineNumber,AbnormalCount,SlotTotal,SlotOK,SlotDataIssue,ReplaceCount,KittingResult,KittingList'
    WHERE  MobileObjectMethodId = @MethodScan;

SELECT TOP 1 @MethodOk = MobileObjectMethodId FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId AND MobileObjectMethodName = 'KittingOK';
IF ISNULL(@MethodOk, '') = ''
BEGIN
    SET @MethodOk = 'MBOM000001QK';
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        (@MethodOk, @MboId, 'KittingOK', '02', 'PDA_SMTKittingAudit',
         N'MOName,Side,MachineNumber,Operator,Capacity,SMTMountName,KittingMachineNumber,AbnormalCount,ReplaceCount,KittingList',
         0, 0, '', '0', GETDATE());
END;
ELSE
    UPDATE dbo.MobileObjectMethod
    SET    IsHidden = 0,
           TxnParameter = N'MOName,Side,MachineNumber,Operator,Capacity,SMTMountName,KittingMachineNumber,AbnormalCount,ReplaceCount,KittingList'
    WHERE  MobileObjectMethodId = @MethodOk;

SELECT TOP 1 @MethodList = MobileObjectMethodId FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId AND MobileObjectMethodName = 'AbnormalList';
IF ISNULL(@MethodList, '') = ''
BEGIN
    SET @MethodList = 'MBOM000001QL';
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        (@MethodList, @MboId, 'AbnormalList', '03', 'PDA_SMTKittingAbnormalListDoMethod',
         N'MOName,MachineNumber,Side,KittingMachineNumber',
         0, 0, 'KittingList', '0', GETDATE());
END;
ELSE
    UPDATE dbo.MobileObjectMethod
    SET    IsHidden = 0,
           RefreshGridParameter = 'KittingList',
           TxnParameter = N'MOName,MachineNumber,Side,KittingMachineNumber'
    WHERE  MobileObjectMethodId = @MethodList;

-- 按钮中文名：按钮文字取 SysText.Text2（TextModule = 方法名）
-- 缺了 Text2 按钮就是空白，所以已有行也要补。
DECLARE @StxId CHAR(12) = '';
DECLARE @StxLabel NVARCHAR(400) = '';

SET @StxId = ''; SET @StxLabel = N'核对';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'KittingScan';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9OJ', N'[Public Text]', 'KittingScan', '', 'KittingScan', @StxLabel, GETDATE());
END;
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

SET @StxId = ''; SET @StxLabel = N'OK放行';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'KittingOK';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9OK', N'[Public Text]', 'KittingOK', '', 'KittingOK', @StxLabel, GETDATE());
END;
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

SET @StxId = ''; SET @StxLabel = N'异常清单';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'AbnormalList';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9OL', N'[Public Text]', 'AbnormalList', '', 'AbnormalList', @StxLabel, GETDATE());
END;
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

-- 移动事务标题（客户端按对象名取标题，取不到就显示英文）
-- ⚠️ PC 端页签标题优先取 SysText，取不到才用 SysParameter.ParameterDescription，
--    所以「（新）」必须写在这里，否则页签跟旧的那个「SMT 套料检查」长得一模一样。
SET @StxId = ''; SET @StxLabel = N'（新）SMT套料检查';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'SMTKittingAudit';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9OV', N'[Public Text]', 'SMTKittingAudit', '', 'SMTKittingAudit', @StxLabel, GETDATE());
END;
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

-- 网格列中文名（网格表头取 SysText.Text2，缺了就是空白列）
-- ⚠️ 用 BIN2 精确匹配：库里另有老对象的 'BomProductname'（同样叫"正确料号"），
--    大小写不敏感会命中它，导致 BOMProductName 这一列没有自己的翻译行，
--    客户端按名字精确取列头时取不到 → 列头显示英文。
SET @StxId = ''; SET @StxLabel = N'正确料号';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'BOMProductName' COLLATE Latin1_General_BIN2;
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9OM', N'[Public Text]', 'BOMProductName', '', 'BOMProductName', @StxLabel, GETDATE());
END;
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

SET @StxId = ''; SET @StxLabel = N'当前料号';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'LotProductName';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9ON', N'[Public Text]', 'LotProductName', '', 'LotProductName', @StxLabel, GETDATE());
END;
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;
-- 只读统计字段的中文名（核对完页面上要能直接看到结论，不用自己数网格）
-- Capacity / SMTMountName 跟旧「SMT 套料检查」同名同义，库里已有翻译行，这里保证它在。
DECLARE @TDef TABLE (Seq INT NOT NULL, Module NVARCHAR(100) NOT NULL, Label NVARCHAR(400) NOT NULL, NewId CHAR(12) NOT NULL);
INSERT INTO @TDef (Seq, Module, Label, NewId) VALUES
    (1, 'SlotTotal',     N'站位总数', 'STX10000D9OO' ),
    (2, 'SlotOK',        N'正常数',   'STX10000D9OP' ),
    (3, 'AbnormalCount', N'异常数',   'STX10000D9OQ' ),
    (4, 'SlotDataIssue', N'数据问题', 'STX10000D9OR' ),
    (5, 'KittingResult', N'结论',     'STX10000D9OS'),
    (6, 'KittingList',   N'差异明细', 'STX10000D9OT'),
    (7, 'ReplaceCount',  N'替代料',   'STX10000D9OU'),
    (8, 'Capacity',      N'产能/小时', 'STX10000D9OW'),
    (9, 'SMTMountName',  N'站位表名称', 'STX10000D9OX');

DECLARE @TModule NVARCHAR(100);
DECLARE @TLabel  NVARCHAR(400);
DECLARE @TNewId  CHAR(12);

WHILE EXISTS (SELECT 1 FROM @TDef)
BEGIN
    SET @TModule = NULL;
    SELECT TOP 1 @TModule = Module, @TLabel = Label, @TNewId = NewId FROM @TDef ORDER BY Seq;
    DELETE FROM @TDef WHERE Module = @TModule;

    SET @StxId = '';
    SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText
    WHERE  TextOwner = N'[Public Text]' AND TextModule = @TModule;

    IF ISNULL(@StxId, '') = ''
        INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
        VALUES (@TNewId, N'[Public Text]', @TModule, '', @TModule, @TLabel, GETDATE());
    ELSE
        UPDATE dbo.SysText SET Text2 = @TLabel WHERE SysTextId = @StxId;
END

-- 参数（按新过程实际入参，不照抄旧对象 22 个）
-- 一行两列：4 个输入框 + 5 个只读结果字段（需求 plan.md §3.2 表头：站位数/正常数/异常数/结论
--            + 验收 #21 的「数据问题」数量）。
--
-- ⚠️ **不放隐藏参数**（MOId/ProductId/ProductName/MachineModel/SMTMountId/SMTMountName）：
--    客户端的隐藏参数会保留上一次扫描的值。工单号/机台号一换，
--    残留的 MOId 会把料站表定位到别人的表上（实测串到另一张 143 站位的表，
--    结果全是"未扫描"）。这些值一律由服务端按工单号 + 机台号自己重算。
-- 已存在的行也要改顺序和可见性（重跑才能补上）
DECLARE @Pid CHAR(12);
DECLARE @PName NVARCHAR(100);
DECLARE @PSeq CHAR(2);
DECLARE @PType CHAR(1);
DECLARE @PIsHidden BIT;
DECLARE @PIsSelect BIT;
DECLARE @PValueList NVARCHAR(200);
DECLARE @PLink NVARCHAR(200);
DECLARE @PIsMust BIT;
DECLARE @PIsGrid BIT;
DECLARE @PCtrl INT;
DECLARE @PReadOnly BIT;

DECLARE @PDef TABLE
(
    Seq    INT NOT NULL,
    Name   NVARCHAR(100) NOT NULL,
    Typ    CHAR(1) NOT NULL,
    Hidden BIT NOT NULL,
    Sel    BIT NOT NULL,
    VList  NVARCHAR(200) NOT NULL,
    Link   NVARCHAR(200) NOT NULL,
    Must   BIT NOT NULL,
    Grid   BIT NOT NULL,
    Ctrl   INT NULL,
    RO     BIT NOT NULL
);

-- ⚠️ 网格参数（KittingList）三条必须齐：
--    IsGrid=1、**IsHidden=0**（隐藏了就不画网格）、**ControlLine=10**（留 NULL 网格不显示）。
--    参照同插件的 MaterialCheckTimeout.SLotNOList（那边网格名叫 SLotNOList）。
-- ⚠️ 表格列不在这里加：需求 #3 锁死异常清单 5 列、顺序不可调。
--    统计值一律走页面参数（IsGrid=0）。
-- ⚠️ 机台号挂联动方法 '[KittingScan]'：扫完/输完机台号，客户端**自动执行核对**，
--    不用再点「核对」按钮（同插件 MBO10000003H 的 MachineNumber → '[MachineScan]' 就是这个套路）。
--    代价：每改一次机台号就落一条核对记录（旧的作废）。
--
-- 版面照旧「SMT 套料检查」（MBO1000000Y5）摆：
--    第1行 工单号 | 操作员 | 产能/小时
--    第2行 站位表名称（ControlLine=1 独占一行）
--    第3行 A/B面
--    ...   只读统计
--    倒数第2行 机器编号（ControlLine=1，跟站位表名称一样宽，紧贴差异明细）
--    最后   差异明细网格（网格只读）
-- ⚠️ KittingMachineNumber 是**隐藏**参数：机台号输入框在比对完成后会被清空，
--    真正的机台号存这里，点 OK / 异常清单靠它定位本机台的核对结果。
INSERT INTO @PDef (Seq, Name, Typ, Hidden, Sel, VList, Link, Must, Grid, Ctrl, RO) VALUES
    ( 1, 'MOName',        'C', 0, 0, '',                      '',                      0, 0, NULL, 0),
    ( 2, 'Operator',      'C', 0, 0, '',                      '',                      0, 0, NULL, 0),
    ( 3, 'Capacity',      'C', 0, 0, '',                      '',                      0, 0, NULL, 1),
    ( 4, 'SMTMountName',  'C', 0, 0, '',                      '',                      0, 0, 1    , 1),
    ( 5, 'Side',          'C', 0, 1, 'SMTMountSide_ViewList', '',                      0, 0, NULL, 0),
    ( 6, 'SlotTotal',     'I', 0, 0, '',                      '',                      0, 0, NULL, 1),
    ( 7, 'SlotOK',        'I', 0, 0, '',                      '',                      0, 0, NULL, 1),
    ( 8, 'AbnormalCount', 'I', 0, 0, '',                      '',                      0, 0, NULL, 1),
    ( 9, 'SlotDataIssue', 'I', 0, 0, '',                      '',                      0, 0, NULL, 1),
    (10, 'ReplaceCount',  'I', 0, 0, '',                      '',                      0, 0, NULL, 1),
    (11, 'KittingResult', 'C', 0, 0, '',                      '',                      0, 0, NULL, 1),
    (12, 'MachineNumber', 'C', 0, 0, '',                      '[KittingScan]',         0, 0, 1    , 0),
    (13, 'KittingList',   'C', 0, 0, '',                      '',                      0, 1, 10  , 1),
    (14, 'KittingMachineNumber', 'C', 1, 0, '',               '',                      0, 0, NULL, 1);

WHILE EXISTS (SELECT 1 FROM @PDef)
BEGIN
    SET @PName = NULL;

    SELECT TOP 1
            @PName       = Name,
            @PSeq        = RIGHT('0' + CAST(Seq AS VARCHAR(2)), 2),
            @PType       = Typ,
            @PIsHidden   = Hidden,
            @PIsSelect   = Sel,
            @PValueList  = VList,
            @PLink       = Link,
            @PIsMust     = Must,
            @PIsGrid     = Grid,
            @PCtrl       = Ctrl,
            @PReadOnly   = RO
    FROM    @PDef
    ORDER BY Seq;

    DELETE FROM @PDef WHERE Name = @PName;

    SET @Pid = '';
    SELECT TOP 1 @Pid = MobileObjectParameterId
    FROM   dbo.MobileObjectParameter
    WHERE  MobileObjectId = @MboId AND MobileObjectParameterName = @PName;

    IF ISNULL(@Pid, '') = ''
    BEGIN
        SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
        INSERT INTO dbo.MobileObjectParameter
            (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
        VALUES (@Pid, @MboId, @PName, @PType, @PSeq, @PIsSelect, @PCtrl, @PValueList, @PLink, @PReadOnly, @PIsHidden, '', 0, 0, @PIsGrid, 0, 0, @PIsMust, '', GETDATE(), 0);
    END
    ELSE
        UPDATE dbo.MobileObjectParameter
        SET    ParameterSequence = @PSeq,
               IsValueListUsage = @PIsSelect,
               ValueList        = @PValueList,
               LinkToValueListParameter = @PLink,
               IsHidden         = @PIsHidden,
               IsMustInput      = @PIsMust,
               IsGrid           = @PIsGrid,
               IsReadOnly       = @PReadOnly,
               ControlLine      = @PCtrl
        WHERE  MobileObjectParameterId = @Pid;
END;

-- 旧版网格参数名（已改名 KittingList），留着页面上会多出一块空网格
DELETE FROM dbo.MobileObjectParameter
WHERE  MobileObjectId = @MboId AND MobileObjectParameterName = 'SLotNOList';

-- ⚠️ 删掉隐藏参数：客户端的隐藏参数会保留上一次扫描的值。
--    工单号/机台号一换，残留的 MOId 会把料站表定位到别人的表上
--    （实测串到另一张 143 站位的表，结果全是"未扫描"）。
--    这些值一律由服务端按工单号 + 机台号自己重算。
--    ⚠️ SMTMountName 不在删除名单里：它现在是页面上的可见字段（站位表名称）。
DELETE FROM dbo.MobileObjectParameter
WHERE  MobileObjectId = @MboId
AND    MobileObjectParameterName IN ('MOId', 'ProductId', 'ProductName',
                                    'MachineModel', 'SMTMountId');

-- 挂到 SMT 上料组（SMTP）末位
-- ⚠️ PDA 插件 OD0100000005 最多挂 24 个事务，超了现场会被叫去删。
--    正式库 2026-11-26 已挂满 24 项（IT 已提醒），本功能**不挂 PDA**，
--    只走 PC 端（SysParameter 页签）。组已满时这里直接跳过，别插成第 25 项。
IF NOT EXISTS (SELECT 1 FROM dbo.OrDroid_MobileObject WHERE MobileObjectId = @MboId)
BEGIN
    IF (SELECT COUNT(*) FROM dbo.OrDroid_MobileObject WHERE OrDroidPluginId = 'OD0100000005') >= 24
    BEGIN
        PRINT N'>> PDA 组 OD0100000005 已满 24 项，跳过 PDA 挂载（只走 PC 端）';
    END;
    ELSE
    BEGIN
        SET @MountId = 'OMO10000007H';
        INSERT INTO dbo.OrDroid_MobileObject (OrDroid_MobileObjectId, OrDroidPluginId, MobileObjectId, MobileObjectSequence)
        VALUES (@MountId, 'OD0100000005', @MboId, '25');
    END;
END;

------------------------------------------------------------
-- B. PC 端挂载：SysParameter 的 [MOBILETXN:xxx] 参数
--    参数值 = 移动事务名(MobileObjectName)
--    附加参数值 = 顺序号（**按字符串排序**，空串排最前，"7" 排末位）
--    参数值描述 = 页签显示文字
------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter
               WHERE ParameterName = '[MOBILETXN:SMT套料核对]'
               AND   ParameterValue = 'SMTKittingAudit')
BEGIN
    SET @ParamId = 'SPR100000409';
    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterValue, ParameterValueEx, ParameterDescription, Protected, CreateDate, ModifyDate)
    VALUES
        (@ParamId, '[MOBILETXN:SMT套料核对]', 'SMTKittingAudit', '1', N'（新）SMT套料检查', 0, GETDATE(), GETDATE());
END;

-- 2026-12-01：核对页签从旧组「上料缺漏查询PDA」迁到新插件 SMTK 的页签组。
--    旧组那一行要删掉：同一个页面挂两个组，PC 端会出现重复页签。
--    （第 2 个页签「撤销核对」由 Plugin.insert.sql.tpl 插入。）
DELETE FROM dbo.SysParameter
WHERE ParameterName = '[MOBILETXN:上料缺漏查询PDA]' AND ParameterValue = 'SMTKittingAudit';
------------------------------------------------------------
-- 核对
------------------------------------------------------------
SELECT '移动对象' AS Kind, MobileObjectId AS Id, MobileObjectName AS Name, MobileObjectDesc AS [Desc] FROM dbo.MobileObject WHERE MobileObjectName = 'SMTKittingAudit';
SELECT '方法' AS Kind, MobileObjectMethodId AS Id, MobileObjectMethodName AS Name, SQLDoTxn AS [Proc], RefreshGridParameter AS Grid FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId ORDER BY MethodSequence;
SELECT '挂载(PDA)' AS Kind, OrDroid_MobileObjectId AS Id, OrDroidPluginId AS Plugin, MobileObjectId AS Obj, MobileObjectSequence AS Seq FROM dbo.OrDroid_MobileObject WHERE MobileObjectId = @MboId;
SELECT '挂载(PC)' AS Kind, ParameterId AS Id, ParameterName AS Grp, ParameterValue AS Obj, ParameterValueEx AS Seq, ParameterDescription AS [Desc] FROM dbo.SysParameter WHERE ParameterName = '[MOBILETXN:SMT套料核对]' ORDER BY ParameterValueEx;
GO
