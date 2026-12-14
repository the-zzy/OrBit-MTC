

-- =============================================
-- Author:		<OBit Team  Phoenix>
-- Create date: <2016.10.11>
-- Description:	<获取TV产线清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[WorkcenterNameTV_ViewListPK]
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
    DECLARE @Divisionid VARCHAR(12)= '';
    DECLARE @WorkCenterid VARCHAR(12)= '';
    SET @Divisionid = ''; 
    SELECT  @Divisionid = DivisionId, @WorkCenterid = WorkcenterId
    FROM    SysUser
    WHERE   UserName = @I_OrBitUserName;



    IF ISNULL(@Divisionid, '') <> ''
    BEGIN
        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.Workcenter
                    WHERE   Divisionid = @Divisionid )
        BEGIN
            SELECT  WorkcenterId, WorkcenterName, WorkcenterDescription
            FROM    Workcenter
            WHERE   Divisionid = @Divisionid AND IsActivity = 1
            ORDER BY WorkcenterName;
        END;
        ELSE
        BEGIN
            SELECT  WorkcenterId, WorkcenterName, WorkcenterDescription
            FROM    Workcenter
            WHERE   WorkcenterId = @WorkCenterid AND IsActivity = 1
            ORDER BY WorkcenterName;

        END;
        RETURN 0;

    END;
    
    SELECT  WorkcenterId, WorkcenterName, WorkcenterDescription
    FROM    Workcenter
    WHERE   ISNULL(Divisionid, '') <> '' AND IsActivity = 1
    ORDER BY WorkcenterName;
    RETURN 0;
END;






