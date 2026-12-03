
-- =============================================
-- Author:		<OBit Team Abdraw>
-- Create date: <2016.11.26>
-- Description:	<获取仓库>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[WareHouse_ViewListEx]
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @QueryParameter NVARCHAR(100) = ''	--值列表级联时使用
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	IF ISNULL(@I_PlugInCommand,'') = 'FDCJX'
	BEGIN
		
		SELECT WorkcenterName AS 'WareHouseName', WorkcenterDescription AS WareHouseDescription
		FROM dbo.Workcenter
		WHERE WorkcenterName = '1001'
		RETURN 0;
	END

    IF ISNULL(@I_PlugInCommand, '') = 'BMOS'
    BEGIN
        SELECT  WorkcenterId, WorkcenterName AS WareHouseName, WorkcenterDescription AS WareHouseDescription
        FROM    dbo.Workcenter
        WHERE   WorkcenterDescription LIKE '%仓%';
			
        RETURN 0;
    END;
    
	--成品调仓
    IF ISNULL(@I_PlugInCommand, '') = 'FGAW'
    BEGIN
        SELECT  WorkcenterId, WorkcenterDescription AS WareHouseDescription, WorkcenterName AS WareHouseName
        FROM    dbo.Workcenter
        WHERE   WorkcenterDescription LIKE '%仓%';
			
        RETURN 0;
    END;

	--标准成品入库
    IF ISNULL(@I_PlugInCommand, '') = 'FPTS'
    BEGIN
        SELECT  WorkcenterId, WorkcenterDescription AS WareHouseDescription, WorkcenterName AS WareHouseName
        FROM    dbo.Workcenter
        WHERE   WorkcenterName IN ( '1001', '1002' );
			
        RETURN 0;
    END;

	--成品预入库(PDA)
    IF ISNULL(@I_PlugInCommand, '') IN ('FPPG')
    BEGIN
	    SELECT '' AS  WorkcenterId, '' AS  WareHouseDescription, '预置' AS  WareHouseName
		UNION all
        SELECT  WorkcenterId, WorkcenterDescription AS WareHouseDescription, WorkcenterName AS WareHouseName
        FROM    dbo.Workcenter a -- INNER JOIN site b ON a.SiteId = b.SiteId 
        INNER JOIN dbo.Site_User b ON a.SiteId = b.SiteId AND b.UserId = @I_OrBitUserId
		WHERE a.WorkcenterName NOT LIKE 'M%' 
		--where WorkcenterName in('1004','3024','1008','1009') ORDER BY WorkcenterId
			--1002
        RETURN 0;
    END;
    
	--预入库确认(AV)
    IF ISNULL(@I_PlugInCommand, '') = 'APIG'
    BEGIN
        SELECT  WorkcenterId, WorkcenterDescription AS WareHouseDescription, WorkcenterName AS WareHouseName
        FROM    dbo.Workcenter
        WHERE   WorkcenterName = '1001';
			
        RETURN 0;
    END;
	IF ISNULL(@I_PlugInCommand, '') IN( 'ASOS','FULI')
    BEGIN
        SELECT  WorkcenterId, WorkcenterName AS WareHouseName, WorkcenterDescription AS WareHouseDescription
        FROM    dbo.Workcenter
        WHERE   WorkcenterName = '3019';
			
        RETURN 0;
    END;


	--预入库确认(TV)
    IF ISNULL(@I_PlugInCommand, '') = 'TPIG'
    BEGIN
        SELECT  WorkcenterId, WorkcenterDescription AS WareHouseDescription, WorkcenterName AS WareHouseName
        FROM    dbo.Workcenter
        WHERE   WorkcenterName IN ( '1002', '1008', '1009' );
		 
		 --1008 保税成品仓
		 --1009 国内成品仓
			
        RETURN 0;
    END;

	--散件仓库
    IF ISNULL(@I_PlugInCommand, '') IN ( 'KDPI', 'SKDI' , 'SKD14')
    BEGIN
        SELECT  WorkcenterId, WorkcenterDescription AS WareHouseName
        FROM    dbo.Workcenter
        WHERE   WorkcenterName IN ( '1001', '1002' );
			
        RETURN 0;
    END;
	
	--散件仓库
    IF ISNULL(@I_PlugInCommand, '') IN ('SKD18')
    BEGIN
        SELECT  WorkcenterId, WorkcenterDescription AS WareHouseName
        FROM    dbo.Workcenter
        WHERE   WorkcenterName IN ( '1002', '1021', '3024' );
			
        RETURN 0;
    END;

	----成品发货扫描
 --   IF ISNULL(@I_PlugInCommand, '') IN ( 'FGDCS' )
 --   BEGIN
 --       SELECT  WorkcenterId, WorkcenterName AS WareHouseName, WorkcenterDescription AS WareHouseDescription
 --       FROM    dbo.Workcenter
 --       WHERE   WorkcenterName IN ( '1010', '1004', '3024', '1008', '1009','1021','3301' );
			
 --       RETURN 0;
 --   END;

	--成品发货扫描
    IF ISNULL(@I_PlugInCommand, '') IN ( 'FGDS', 'MIFG','FGDSB','XMXSQ', 'FGDCS' )
    BEGIN
        SELECT  WorkcenterId, WorkcenterName AS WareHouseName, WorkcenterDescription AS WareHouseDescription
        FROM    dbo.Workcenter
        WHERE   WorkcenterName IN ( '1001', '1002', '1004', '3024', '1008', '1009','1021','3301' );
			
        RETURN 0;
    END;
    IF ISNULL(@I_PlugInCommand, '') IN ( 'MIFGS' )
    BEGIN
        SELECT  WorkcenterId, WorkcenterName AS WareHouseName, WorkcenterDescription AS WareHouseDescription
        FROM    dbo.Workcenter
        WHERE   WorkcenterName IN ( '1009','3024' );
			
        RETURN 0;
    END;

    RETURN 0;
END;

















