
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	为创建主视图
-- =============================================
CREATE PROCEDURE [dbo].[MIIncomingOrderTreeView]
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

    DECLARE @DivisionId VARCHAR(20)= '';
    DECLARE @VendorId VARCHAR(20)= '';
    DECLARE @VendorDeliveryName VARCHAR(30)= '';

    SELECT  @DivisionId = DivisionId
    FROM    dbo.SysUser
    WHERE   UserId = @I_OrBitUserId;

    SELECT  @VendorId = VendorId
    FROM    dbo.Vendor_User
    WHERE   UserId = @I_OrBitUserId;

    --IF ISNULL(@DivisionId, '') = 'DIV1000000T1' -- 如果是小米供应商
    --BEGIN 

    --    IF @I_PKId <> ''
    --    BEGIN
    --        SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS IncomingOrderName,
    --                VendorDelivery.VendorDeliveryDescription, VendorDelivery.ModifyDate
    --        FROM    VendorDelivery
    --        WHERE   VendorDeliveryId = @I_PKId AND VendorDeliveryType = 'M101'
    --        ORDER BY VendorDelivery.VendorDeliveryName DESC;

    --        RETURN 0;
    --    END;

    --    SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS IncomingOrderName,
    --            VendorDelivery.VendorDeliveryDescription, VendorDelivery.ModifyDate
    --    FROM    VendorDelivery
    --    WHERE   VendorDeliveryType = 'M101' AND VendorId = @VendorId
    --    ORDER BY VendorDelivery.VendorDeliveryName DESC;    

    --    RETURN 0;

    --END; 


    IF @I_ParentPKId <> ''
    BEGIN
		
        --SELECT  @VendorDeliveryName = POName
        --FROM    dbo.PO
        --WHERE   POId = @I_ParentPKId;

        --SELECT  VendorDelivery.VendorDeliveryId, VendorDelivery.VendorDeliveryName AS IncomingOrderName,
        --        VendorDelivery.VendorDeliveryDescription, VendorDelivery.ModifyDate
        --FROM    VendorDelivery
        --WHERE   Truck = @VendorDeliveryName AND VendorDeliveryType = 'M101'
        --ORDER BY VendorDelivery.VendorDeliveryName DESC;

		

        SELECT  DISTINCT
                c.VendorDeliveryId, d.VendorDeliveryName AS IncomingOrderName, d.VendorDeliveryDescription, d.ModifyDate,
                d.CreateDate
        FROM    dbo.PO a
        LEFT JOIN dbo.POItem b ON b.POId = a.POId
        LEFT JOIN VendorDeliveryItem c ON c.POItemId = b.POItemId
        LEFT JOIN dbo.VendorDelivery d ON d.VendorDeliveryId = c.VendorDeliveryId
        WHERE   a.POId = @I_ParentPKId;


        RETURN 0;
    END;

    SELECT  a.VendorDeliveryId, a.VendorDeliveryName AS IncomingOrderName,
            b.VendorName + ' ' + b.VendorAbbr AS VendorName, CASE a.VendorDeliveryStatus
                                                               WHEN '00' THEN '新建'
                                                               WHEN '05' THEN '部分报检'
                                                               WHEN '10' THEN '已报检'
                                                               WHEN '15' THEN 'MRB待办'
                                                               WHEN '20' THEN '入库失败'
                                                               WHEN '25' THEN '部分检验'
                                                               WHEN '30' THEN '已检验'
                                                               WHEN '31' THEN '待手工确认'
                                                               WHEN '35' THEN '部分退未提交'
                                                               WHEN '38' THEN '验退未提交'
                                                               WHEN '40' THEN '已验退'
                                                               WHEN '45' THEN '部分入库'
                                                               WHEN '50' THEN '已入库'
                                                               WHEN '60' THEN '已关闭'
                                                               WHEN '90' THEN '删除'
                                                             END AS '状态', a.ModifyDate,
            CASE a.VendorDeliveryStatus
              WHEN '10' THEN '[RowColor:Y4A]'
              WHEN '20' THEN '[RowColor:Y4Z]'
              WHEN '30' THEN '[RowColor:YAZ]'
              WHEN '35' THEN '[RowColor:YAF]'
              WHEN '40' THEN '[RowColor:YAE]'
              WHEN '50' THEN '[RowColor:YEZ]'
              WHEN '70' THEN '[RowColor:YEZ]'
            END AS ColorControlId
    FROM    VendorDelivery a
    LEFT JOIN dbo.Vendor b ON b.VendorId = a.VendorId
    WHERE   VendorDeliveryType = 'M101' AND ISNULL(a.DeleteFlag,'') = ''
    ORDER BY a.VendorDeliveryName DESC;

    RETURN 0;
		
END;






