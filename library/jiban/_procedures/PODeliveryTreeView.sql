
-- =============================================
-- Author:		<mhy>
-- Create date: <2021.03.18>
-- Description:	为PO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE   PROCEDURE [dbo].[PODeliveryTreeView]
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

    DECLARE @IsVendorUser BIT= 0;
    DECLARE @factory TABLE ( factoryid VARCHAR(12) );

	--是否供应商用户
    IF EXISTS ( SELECT  1
                FROM    SysUser
                WHERE   UserId = @I_OrBitUserId AND IsVendorUser = 1 )
        SET @IsVendorUser = 1;

	IF @I_PlugInCommand ='POLD'
	BEGIN

	IF @I_PKId <> ''
	BEGIN
	  SELECT  PO.POId, PO.POName, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
                    CASE PO.PODeliveryStatus
                      WHEN '00' THEN '新建'
                      WHEN '10' THEN '部分启动'
                      WHEN '20' THEN '全部启动'
                    END AS '状态', PO.CreateDate, PO.POStatus, CASE PO.PODeliveryStatus
                                                               WHEN '10' THEN '[RowColor:Y4A]'
                                                               WHEN '20' THEN '[RowColor:YEZ]'
                                                               WHEN '30' THEN '[RowColor:YAZ]'
                                                               WHEN '35' THEN '[RowColor:YAF]'
                                                               WHEN '40' THEN '[RowColor:YAE]'
                                                               WHEN '02' THEN '[RowColor:YEZ]'
                                                               WHEN '70' THEN '[RowColor:YEZ]'
                                                             END AS ColorControlId
            FROM    PO
            LEFT JOIN Vendor ON PO.VendorId = Vendor.VendorId
            LEFT JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
            LEFT JOIN Factory ON Factory.FactoryId = PO.FactoryId
            WHERE   PO.VendorId IN('VEN1000006AJ','VEN100000C9B','VEN100000EVB','VEN100000OSK','VEN100000YKH','VEN100000GWZ') 
			AND poid = @I_PKId
            ORDER BY PO.POName DESC;
    
	  RETURN 0
	END
    IF @I_ParentPKId <> ''
	BEGIN
	    SELECT  PO.POId, PO.POName, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
                    CASE PO.PODeliveryStatus
                      WHEN '00' THEN '新建'
                      WHEN '10' THEN '部分启动'
                      WHEN '20' THEN '全部启动'
                    END AS '状态', PO.CreateDate, PO.POStatus, CASE PO.PODeliveryStatus
                                                               WHEN '10' THEN '[RowColor:Y4A]'
                                                               WHEN '20' THEN '[RowColor:YEZ]'
                                                               WHEN '30' THEN '[RowColor:YAZ]'
                                                               WHEN '35' THEN '[RowColor:YAF]'
                                                               WHEN '40' THEN '[RowColor:YAE]'
                                                               WHEN '02' THEN '[RowColor:YEZ]'
                                                               WHEN '70' THEN '[RowColor:YEZ]'
                                                             END AS ColorControlId
            FROM    PO
            LEFT JOIN Vendor ON PO.VendorId = Vendor.VendorId
            LEFT JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
            LEFT JOIN Factory ON Factory.FactoryId = PO.FactoryId
            WHERE   PO.VendorId IN('VEN1000006AJ','VEN100000C9B','VEN100000EVB','VEN100000OSK','VEN100000YKH','VEN100000GWZ') 
			AND poid = @I_ParentPKId
            ORDER BY PO.POName DESC;
    
	  RETURN 0
	end

      SELECT  PO.POId, PO.POName, Vendor.VendorName + ' ' + Vendor.VendorAbbr AS VendorName,
                    CASE PO.PODeliveryStatus
                      WHEN '00' THEN '新建'
                      WHEN '10' THEN '部分启动'
                      WHEN '20' THEN '全部启动'
                    END AS '状态', PO.CreateDate, PO.POStatus, CASE PO.PODeliveryStatus
                                                               WHEN '10' THEN '[RowColor:Y4A]'
                                                               WHEN '20' THEN '[RowColor:YEZ]'
                                                               WHEN '30' THEN '[RowColor:YAZ]'
                                                               WHEN '35' THEN '[RowColor:YAF]'
                                                               WHEN '40' THEN '[RowColor:YAE]'
                                                               WHEN '02' THEN '[RowColor:YEZ]'
                                                               WHEN '70' THEN '[RowColor:YEZ]'
                                                             END AS ColorControlId
            FROM    PO
            LEFT JOIN Vendor ON PO.VendorId = Vendor.VendorId
            LEFT JOIN Vendor_User ON Vendor.VendorId = Vendor_User.VendorId
            LEFT JOIN Factory ON Factory.FactoryId = PO.FactoryId
            WHERE   PO.VendorId IN('VEN1000006AJ','VEN100000C9B','VEN100000EVB','VEN100000OSK','VEN100000YKH','VEN100000GWZ') 
            ORDER BY PO.POName DESC;

	END
   
    RETURN 0;
		
END;













