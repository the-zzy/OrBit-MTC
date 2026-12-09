

-- =============================================
-- Author:		<MarkWU>
-- Create date: <2020.06.23>
-- Description:	<用户获取该部门的仓库>
-- Rev:1.00
-- =============================================
Create PROCEDURE [dbo].[Workcenter_ViewListPK]
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键ID
    @I_ParentPKId CHAR(12) = '' ,			--父元对象主键ID
    @QueryParameter NVARCHAR(100) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	DECLARE @Divisionid char(12)=''

	SELECT @Divisionid =DivisionId FROM sysuser WHERE UserId = @I_OrBitUserId

	IF ISNULL (@Divisionid, '') <> ''
	BEGIN

		SELECT
			WorkcenterId ,
			WorkcenterName ,
			WorkcenterDescription
		FROM
			Workcenter
		WHERE
			Divisionid = @Divisionid
		ORDER BY
			WorkcenterName

		RETURN 0

	END
	
END



