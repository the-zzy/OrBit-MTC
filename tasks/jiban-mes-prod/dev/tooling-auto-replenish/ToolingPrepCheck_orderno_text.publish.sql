-- 需求5：工装准备情况核对 —— 新增列「订单号」的表头翻译（2026-12-10）
-- 目标库：基板 MES 正式 jiban-mes-prod
--
-- 明细网格新增列 OrderNo（订单号），网格列头由客户端按 SysText 翻译。

SET NOCOUNT ON;

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WITH(NOLOCK)
               WHERE TextOwner = N'[Public Text]' AND Text1 = N'OrderNo')
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2,
                             Text3, Text4, Text5, Text6, Text7, Text8, CreateDate, Protected)
    VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', N'OrderNo', N'',
            N'OrderNo', N'订单号', N'', N'', N'', N'', N'', N'', GETDATE(), 0);

PRINT N'>> SysText OrderNo 已加';
GO

-- 自检
SELECT RTRIM(Text1) AS Text1, RTRIM(ISNULL(Text2, N'')) AS Text2
FROM dbo.SysText WITH(NOLOCK)
WHERE TextOwner = N'[Public Text]' AND Text1 IN (N'OrderNo', N'ToolingModelName', N'WorkcenterName');
GO
