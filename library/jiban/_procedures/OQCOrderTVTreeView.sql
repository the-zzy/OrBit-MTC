
-- =============================================
-- Author:		<andraw>
-- Create date: <09  4 2016 12:39PM>
-- Description:	为OQCOrderTV创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OQCOrderTVTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  OQCOrderTVId, OrderFieldSetting.OrderName OQCOrderName, CASE WHEN AffirmResult = '0' THEN '待检'
                                                                             WHEN AffirmResult = '1' THEN '合格'
                                                                             WHEN AffirmResult = '2' THEN '不合格'
                                                                             WHEN AffirmResult = '3' THEN '免检'
                                                                        END AS AffirmResult
        FROM    OQCOrderTV
        INNER JOIN OrderFieldSetting ON OrderFieldSetting.OrderFieldSettingId = OQCOrderTV.OrderFieldSettingId
        --LEFT JOIN Site_User ON Site_User.UserId = OQCOrderTV.UserId
        --LEFT JOIN Site ON Site.SiteId = Site_User.SiteId
        WHERE   OQCOrderTVId = @I_PKId AND IsCancel = 0;  
        RETURN 0;

    END;


    IF ISNULL(@I_OrBitUserId, '') IN ( 'SUR1000004LJ', 'SUR1000004TG' )
    BEGIN 
  --      SELECT  TA.OQCOrderTVId, TA.OrderName, TA.OQCOrderName, TA.AffirmResult, TA.SiteId, TA.SiteName, TA.CreateDate,
  --              TA.ColorControlId
  --      FROM    (
  --                --向前台返回所有的数据时执行
		--SELECT  OQCOrderTVId, OrderFieldSetting.OrderName, OQCOrderName, CASE WHEN AffirmResult = '0' THEN '待检'
  --                                                                            WHEN AffirmResult = '1' THEN '合格'
  --                                                                            WHEN AffirmResult = '2' THEN '不合格'
  --                                                                            WHEN AffirmResult = '3' THEN '免检'
  --                                                                       END AS AffirmResult, Site.SiteId, Site.SiteName,
  --              CONVERT(VARCHAR, OQCOrderTV.CreateDate, 23) AS CreateDate,
  --              CASE WHEN AffirmResult = '0' THEN '[RowColor:XF]'
  --                   ELSE ''
  --              END ColorControlId
  --      FROM    OQCOrderTV
  --      INNER JOIN OrderFieldSetting ON OrderFieldSetting.OrderFieldSettingId = OQCOrderTV.OrderFieldSettingId
  --      INNER JOIN Site_User ON Site_User.UserId = OQCOrderTV.UserId
  --      INNER JOIN Site ON Site.SiteId = Site_User.SiteId
  --      WHERE   OQCOrderTV.CreateDate >= GETDATE() - 60 AND IsCancel = 0
  --              ) TA --INNER JOIN Site_User ON Site_User.SiteId = TA.SiteId --
  --      ORDER BY TA.CreateDate DESC;


        SELECT  OQCOrderTVId, OrderFieldSetting.OrderName, OQCOrderName, CASE WHEN AffirmResult = '0' THEN '待检'
                                                                              WHEN AffirmResult = '1' THEN '合格'
                                                                              WHEN AffirmResult = '2' THEN '不合格'
                                                                              WHEN AffirmResult = '3' THEN '免检'
                                                                         END AS AffirmResult, Site.SiteId, Site.SiteName,
                CONVERT(VARCHAR, OQCOrderTV.CreateDate, 23) AS CreateDate,
                CASE WHEN AffirmResult = '0' THEN '[RowColor:XF]'
                     ELSE ''
                END ColorControlId
        FROM    OQCOrderTV
        INNER JOIN OrderFieldSetting ON OrderFieldSetting.OrderFieldSettingId = OQCOrderTV.OrderFieldSettingId
        INNER JOIN Site_User ON Site_User.UserId = OQCOrderTV.UserId
        INNER JOIN Site ON Site.SiteId = Site_User.SiteId
    --WHERE   Site_User.UserId = @I_OrBitUserId AND IsCancel = 0
        WHERE   OQCOrderTV.CreateDate > GETDATE() - 60;

        RETURN 0;
    END; 
		
    SELECT  TA.OQCOrderTVId, TA.OrderName, TA.OQCOrderName, TA.AffirmResult, TA.SiteId, TA.SiteName, TA.CreateDate,
            TA.ColorControlId
    FROM    (
              --向前台返回所有的数据时执行
		SELECT  OQCOrderTVId, OrderFieldSetting.OrderName, OQCOrderName, CASE WHEN AffirmResult = '0' THEN '待检'
                                                                              WHEN AffirmResult = '1' THEN '合格'
                                                                              WHEN AffirmResult = '2' THEN '不合格'
                                                                              WHEN AffirmResult = '3' THEN '免检'
                                                                         END AS AffirmResult, Site.SiteId, Site.SiteName,
                CONVERT(VARCHAR, OQCOrderTV.CreateDate, 23) AS CreateDate,
                CASE WHEN AffirmResult = '0' THEN '[RowColor:XF]'
                     ELSE ''
                END ColorControlId
        FROM    OQCOrderTV
        INNER JOIN OrderFieldSetting ON OrderFieldSetting.OrderFieldSettingId = OQCOrderTV.OrderFieldSettingId
        INNER JOIN Site_User ON Site_User.UserId = OQCOrderTV.UserId
        INNER JOIN Site ON Site.SiteId = Site_User.SiteId
        WHERE   IsCancel = 0
            ) TA
    INNER JOIN Site_User ON Site_User.SiteId = TA.SiteId
    WHERE   Site_User.UserId = @I_OrBitUserId
    ORDER BY TA.CreateDate DESC;


    --SELECT  OQCOrderTVId, OrderFieldSetting.OrderName, OQCOrderName, CASE WHEN AffirmResult = '0' THEN '待检'
    --                                                                      WHEN AffirmResult = '1' THEN '合格'
    --                                                                      WHEN AffirmResult = '2' THEN '不合格'
    --                                                                      WHEN AffirmResult = '3' THEN '免检'
    --                                                                 END AS AffirmResult, Site.SiteId, Site.SiteName,
    --        CONVERT(VARCHAR, OQCOrderTV.CreateDate, 23) AS CreateDate, CASE WHEN AffirmResult = '0' THEN '[RowColor:XF]'
    --                                                                        ELSE ''
    --                                                                   END ColorControlId
    --FROM    OQCOrderTV
    --INNER JOIN OrderFieldSetting ON OrderFieldSetting.OrderFieldSettingId = OQCOrderTV.OrderFieldSettingId
    --INNER JOIN Site_User ON Site_User.UserId = OQCOrderTV.UserId
    --INNER JOIN Site ON Site.SiteId = Site_User.SiteId
    --WHERE   Site_User.UserId = @I_OrBitUserId AND IsCancel = 0
    --ORDER BY OQCOrderTV.CreateDate DESC;

    RETURN 0;

END;




