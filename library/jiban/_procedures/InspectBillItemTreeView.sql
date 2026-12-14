
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       验收明细列表
-- =============================================
CREATE PROCEDURE [dbo].[InspectBillItemTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_FiltCondition NVARCHAR(MAX) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF @I_PKId <> N''
    BEGIN
        SELECT InspectBillItemId, InspectBillId, Seq, GroupName, ItemCode, ItemName, ItemHint,
               InputType, SelectOptions, MinValue, MaxValue, MinValue2, MaxValue2, Unit,
               IsRequired, HasOkNg, ValueText, ValueNum, ValueNum2, SelectValue, ItemResult,
               CreateDate, ModifyDate
        FROM dbo.InspectBillItem WITH (NOLOCK)
        WHERE InspectBillItemId = @I_PKId;
        RETURN 0;
    END;

    --SELECT InspectBillItemId, InspectBillId, Seq, GroupName, ItemCode, ItemName, ItemHint,
    --       InputType, SelectOptions, MinValue, MaxValue, MinValue2, MaxValue2, Unit,
    --       IsRequired, HasOkNg, ValueText, ValueNum, ValueNum2, SelectValue, ItemResult,
    --       CreateDate, ModifyDate
    --FROM dbo.InspectBillItem WITH (NOLOCK)
    --WHERE IsCancel = 0
    --  AND (@I_ParentPKId = N'' OR InspectBillId = @I_ParentPKId)
    --ORDER BY Seq, ItemCode;

	 
	-- 1) 动态拼接列名：[项目1],[项目2]... 按 Seq 排序保证列顺序
	DECLARE @cols NVARCHAR(MAX);
	SELECT @cols = STUFF((
		SELECT  ',' + QUOTENAME(c.ItemName) FROM dbo.InspectBillItem c WHERE InspectBillId = @I_ParentPKId
		ORDER BY c.Seq
		FOR XML PATH(''), TYPE
	).value('.', 'NVARCHAR(MAX)'), 1, 1, '');

	-- 2) 动态透视：把键值对转置为一行多列
	DECLARE @sql NVARCHAR(MAX);
	SET @sql = N'
	SELECT *
	FROM (
		SELECT a.InspectBillId , d.ItemName, d.ValueText
		FROM dbo.InspectBill a 
		INNER JOIN dbo.InspectBillItem d
			ON d.InspectBillId = a.InspectBillId 
		WHERE a.InspectBillId = @I_ParentPKId
	) src
	PIVOT (
		MAX(ValueText) FOR ItemName IN (' + @cols + ')
	) pvt';

	EXEC sp_executesql @sql, N'@I_ParentPKId NVARCHAR(50)', @I_ParentPKId = @I_ParentPKId;



    RETURN 0;
END;
