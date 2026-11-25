CREATE PROCEDURE dbo.OQACheckDefectDefectType_ViewList
    @QueryParameter NVARCHAR(100) = ''   --值列表标准入参，本列表无过滤条件
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    --值列表约定：第 1 列取值、第 2 列显示
    SELECT  v.DefectTypeId AS DefectTypeId ,
            v.DefectTypeName AS DefectTypeName
    FROM    ( VALUES ( N'', N'', 1 ) ,
					( N'首件不良', N'首件不良', 2 ) ,
                     ( N'抽检不良', N'抽检不良', 3 ) ,
                     ( N'清尾不良', N'清尾不良',4) )
            v ( DefectTypeId, DefectTypeName, SortNo )
    ORDER BY v.SortNo;

    RETURN 0;
END;
