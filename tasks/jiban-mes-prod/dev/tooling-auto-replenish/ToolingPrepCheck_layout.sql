-- 需求5：工装准备情况核对（TPCK）—— 修正页面布局（组件重叠）
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 原因：2026-12-04 部署时 UIStyleLabel 只给了字体、没给 LocationX/LocationY，
--       标签落在默认位置，压住了右边的输入框（截图里「解析行数」压在「计划日期」输入框上）。
-- 布局参照总装 SnBatchQuery（MTO1000001B4，2026-12-03 交付，已在客户端跑通）：
--       输入框：Label 在控件正上方，Label Y=5 / Control Y=22，X 相同
--       按钮  ：单独一行 Y=58，宽 120，间距 130
--       网格  ：Label Y=95 / Control Y=120
--
-- ⚠️ 客户端要重新登入才看到新布局。

DECLARE @ObjId CHAR(12);
SELECT @ObjId = MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'ToolingPrepCheck';

IF ISNULL(@ObjId, '') = ''
BEGIN
    RAISERROR(N'找不到事务对象 ToolingPrepCheck', 16, 1);
    RETURN;
END;

-- 第 1 行：Excel路径 / 计划日期 / 解析行数
UPDATE dbo.MESTxnObjectParameter
SET UIStyleLabel   = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|5][LocationY|5]',
    UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|5][LocationY|22][SizeHeight|25][SizeWidth|430][ForeColor|ControlText]'
WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'ToolingFileUrl';

UPDATE dbo.MESTxnObjectParameter
SET UIStyleLabel   = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|450][LocationY|5]',
    UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|450][LocationY|22][SizeHeight|25][SizeWidth|130][ForeColor|ControlText]'
WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'ToolingPlanDate';

UPDATE dbo.MESTxnObjectParameter
SET UIStyleLabel   = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|600][LocationY|5]',
    UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|600][LocationY|22][SizeHeight|25][SizeWidth|100][ForeColor|ControlText]'
WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'ToolingLineCount';

-- 第 2 行：三个按钮（Y=58，宽 120，间距 130）
UPDATE dbo.MESTxnObjectMethod
SET UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|5][LocationY|58][SizeHeight|25][SizeWidth|120][ForeColor|ControlText]'
WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'ToolingSelectFile';

UPDATE dbo.MESTxnObjectMethod
SET UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|135][LocationY|58][SizeHeight|25][SizeWidth|120][ForeColor|ControlText]'
WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'ImportPlan';

UPDATE dbo.MESTxnObjectMethod
SET UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|265][LocationY|58][SizeHeight|25][SizeWidth|120][ForeColor|ControlText]'
WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'CheckOnly';

-- 第 3 行：主网格（按工具类型汇总）
UPDATE dbo.MESTxnObjectParameter
SET UIStyleLabel   = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|8][LocationY|95]',
    UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|7][LocationY|120][SizeHeight|230][SizeWidth|1400][ForeColor|ControlText]'
WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'ToolingPrepGrid';

-- 第 4 行：副网格（明细与漏维护）
UPDATE dbo.MESTxnObjectParameter
SET UIStyleLabel   = N'[BackColor|White][ForeColor|Gray][Font|微软雅黑, 9pt][LocationX|8][LocationY|360]',
    UIStyleControl = N'[Font|微软雅黑, 9pt][LocationX|7][LocationY|385][SizeHeight|230][SizeWidth|1400][ForeColor|ControlText]'
WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'ToolingDiffGrid';

PRINT N'>> 布局已更新';
GO

-- 自检：每个可见控件的 Label 与 Control 坐标都要有值，且 Label 在 Control 上方
SELECT RTRIM(TxnParameterName) AS ParamName,
       CASE WHEN ISNULL(UIStyleLabel, N'') LIKE N'%LocationX%' THEN N'有坐标' ELSE N'缺坐标' END AS LabelCheck,
       CASE WHEN ISNULL(UIStyleControl, N'') LIKE N'%LocationX%' THEN N'有坐标' ELSE N'缺坐标' END AS CtrlCheck,
       RTRIM(ISNULL(UIStyleLabel, N'')) AS UILabel,
       RTRIM(ISNULL(UIStyleControl, N'')) AS UICtrl
FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck')
  AND IsHidden = 0
ORDER BY ParameterSequence;

SELECT RTRIM(MESTxnObjectMethodName) AS MethodName,
       CASE WHEN ISNULL(UIStyle, N'') LIKE N'%LocationX%' THEN N'有坐标' ELSE N'缺坐标' END AS StyleCheck,
       RTRIM(ISNULL(UIStyle, N'')) AS UIStyle
FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck')
  AND IsHidden = 0
ORDER BY MethodSequence;
GO
