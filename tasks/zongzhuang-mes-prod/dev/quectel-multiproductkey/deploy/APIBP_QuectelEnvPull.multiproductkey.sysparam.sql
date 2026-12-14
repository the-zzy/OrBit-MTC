-- =====================================================================
-- 总装移远（quectel）温湿度：多 productKey 清单参数
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.SysParameter
--
-- 配合 APIBP_QuectelEnvPull.multiproductkey.sql：
--   [TH Monitor QuecProductKeys] = 逗号分隔的移远 productKey 允许清单，逐台按顺序试；
--   留空或删掉这一行 ⇒ 过程回落到单键 [TH Monitor QuecProductKey]，行为与改动前一致。
--   只放兆驰账号下的产品节点：p11zM5（HD-9W兆驰，现网 16 台）+ p11wi3（HD-9W）。
--   p11zM5 放第一位 ⇒ 现网设备第一次就命中，不会多发请求。
-- =====================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter WITH (NOLOCK) WHERE ParameterName = N'[TH Monitor QuecProductKeys]')
    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterDescription, ParameterValue, ParameterValueEx, Protected, CreateDate, ModifyDate)
    VALUES (dbo.Fn_GetObjectPKId(12, N'SysParameter', NEXT VALUE FOR dbo.SysParameter_PK),
            N'[TH Monitor QuecProductKeys]',
            N'移远产品 Key 清单（逗号分隔，按顺序试；留空则用单键 [TH Monitor QuecProductKey]）',
            N'p11zM5,p11wi3',
            N'',
            0,
            GETDATE(), GETDATE());
