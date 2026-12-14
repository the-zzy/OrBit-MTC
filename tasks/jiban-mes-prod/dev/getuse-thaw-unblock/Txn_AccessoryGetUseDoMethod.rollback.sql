-- =============================================
-- Author:		<OrBit Team Andraw>
-- Create date: <2016.10.11>
-- Description:	<辅料领用>
-- Rev:1.00 
-- Modify: 2018.08.06 by Wang AnLiang 添加AccessoryOutRefrigerator IsUsed标识
-- =============================================
CREATE PROCEDURE [dbo].[Txn_AccessoryGetUseDoMethod]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @ScanOperator NVARCHAR(50) = '' ,        --扫描人员 
    @AccessoryBarcodeScan NVARCHAR(50) = '' ,--辅料批号
    @WorkcenterName NVARCHAR(50) = '' ,
    @NextOne BIT = 0
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @AccessoryGetUseId CHAR(12) ,
        @ProductId CHAR(12);
    DECLARE @WorkcenterId CHAR(12);
    DECLARE @FirstOutSN VARCHAR(30)= '';
    SELECT  @WorkcenterId = '';
    SELECT  @AccessoryGetUseId = '', @ProductId = '';

    SELECT TOP 1
            @WorkcenterId = WorkcenterId
    FROM    Workcenter
    WHERE   WorkcenterName = @WorkcenterName;

    IF ISNULL(@ScanOperator, '') = ''
    BEGIN
        SET @I_ReturnMessage = '员工号不能为空，请扫描';
        RETURN -2;

    END; 
    IF NOT EXISTS ( SELECT  *
                    FROM    PersonInfo
                    WHERE   PersonNumber = @ScanOperator AND IsActivity = 1 )
    BEGIN
        SET @I_ReturnMessage = '扫描的员工号：' + @ScanOperator + '  非法!!!';
        RETURN -2;

    END; 
    IF ISNULL(@WorkcenterName, '') = ''
    BEGIN
        SET @I_ReturnMessage = '请选择线别';
        RETURN -1;

    END; 

    IF NOT EXISTS ( SELECT  1
                    FROM    Workcenter
                    WHERE   WorkcenterName = @WorkcenterName )
    BEGIN
        SET @I_ReturnMessage = '线别无效，请选择线别';
        RETURN -1;

    END; 
    IF ISNULL(@AccessoryBarcodeScan, '') = ''
    BEGIN
        SET @I_ReturnMessage = '辅料条码不能为空，请扫描';
        RETURN -1;

    END; 	

    IF NOT EXISTS ( SELECT  1
                    FROM    AccessoryOutRefrigerator
                    WHERE   AccessoryBarcodeScan = @AccessoryBarcodeScan AND IsCancel = 0 )
    BEGIN
        SET @I_ReturnMessage = '扫描的辅料条码：' + @AccessoryBarcodeScan + ' 没有出冰箱或者为非法数据!!!';
        RETURN -1;
    END; 

	-------------raoym 20240716 辅料领用的先判定是否在库存表中------------------------------------
	if not exists(SELECT 1 from WW_RMInventory where LotSN=@AccessoryBarcodeScan and LotStatus='1')
	begin
	     set @I_ReturnMessage='ServerMessage:扫描的辅料条码：'+@AccessoryBarcodeScan+' 在库存表中不存在，请请检查后重新扫描!!!'
		 return -1
	END
    --------------------------------------------------------------


	--判断解冻时间
    DECLARE @OutRefrigeratorTime DATETIME ,
        @AccessoryThawingTime NVARCHAR(50); --辅料解冻时间
    DECLARE @ProductName NVARCHAR(50);

    SELECT  TOP 1 @OutRefrigeratorTime = CreateDate
    FROM    AccessoryOutRefrigerator
    WHERE   AccessoryBarcodeScan = @AccessoryBarcodeScan AND IsCancel = 0
	ORDER BY CreateDate DESC;

	--add by wangrt 2022-08-30
    IF @OutRefrigeratorTime > DATEADD(HOUR, -4, GETDATE())
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:锡膏出冰箱未超过4个小时，不允许领用！';
        RETURN -1;
    END;

	--品号
    SELECT TOP 1
            @ProductId = ProductId
    FROM    WW_RMInventory
    WHERE   LotSN = @AccessoryBarcodeScan;

    SELECT  @ProductName = [dbo].[RemoveZero](ProductRoot.ProductName)
    FROM    Product
    INNER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
    WHERE   Product.ProductId = @ProductId;
	--获取解冻时间
    SET @ProductName = '%' + @ProductName + '%';
    SELECT  @AccessoryThawingTime = UserCodeDescription
    FROM    UserCode
    WHERE   ParentUserCodeId = 'URC1000000W9' AND UserCodeName LIKE @ProductName;

    IF EXISTS ( SELECT  1
                FROM    AccessoryOutRefrigerator
                WHERE   AccessoryBarcodeScan = @AccessoryBarcodeScan AND IsCancel = 0 )
    BEGIN

        IF DATEDIFF(MINUTE, @OutRefrigeratorTime, GETDATE()) > 2880
        BEGIN
            SET @I_ReturnMessage = '警告！！！扫描的辅料条码：' + @AccessoryBarcodeScan + ' 已经超时解冻，不能领用 !!!';
            RETURN -1;

        END;
    END;
    IF DATEDIFF(MINUTE, @OutRefrigeratorTime, GETDATE()) < ( CAST(@AccessoryThawingTime AS INT) * 60 )
    BEGIN
        SET @I_ReturnMessage = '警告！！！扫描的辅料条码：' + @AccessoryBarcodeScan + ' 解冻时间未到，不能领用 !!!';
        RETURN -1;

    END;

    IF @NextOne = 1
    BEGIN
        SELECT TOP 2	---- 找出解冻时间第二早的一瓶锡膏。
                @FirstOutSN = AccessoryBarcodeScan
        FROM    AccessoryOutRefrigerator
        WHERE   ProductId IN ( SELECT   ProductId
                               FROM     AccessoryOutRefrigerator
                               WHERE    AccessoryBarcodeScan = @AccessoryBarcodeScan ) AND IsUsed = 0 AND IsCancel = 0
        ORDER BY CreateDate ASC;    
    END; 
    ELSE
    BEGIN
        SELECT TOP 1	---- 找出解冻时间最早的一瓶锡膏。
                @FirstOutSN = AccessoryBarcodeScan
        FROM    AccessoryOutRefrigerator
        WHERE   ProductId IN ( SELECT   ProductId
                               FROM     AccessoryOutRefrigerator
                               WHERE    AccessoryBarcodeScan = @AccessoryBarcodeScan ) AND IsUsed = 0 AND IsCancel = 0
        ORDER BY CreateDate ASC;
    END;
       

    IF RTRIM(LTRIM(@FirstOutSN)) <> RTRIM(LTRIM(@AccessoryBarcodeScan))
    BEGIN
        SET @I_ReturnMessage = '警告！！！请先使用：' + @FirstOutSN + ' 这瓶锡膏！' + ISNULL(@AccessoryBarcodeScan,'')
        RETURN -1;
    END; 

    IF EXISTS ( SELECT TOP 1
                        AccessoryBarcodeScan
                FROM    AccessoryGetUse(NOLOCK)
                WHERE   WorkcenterId = @WorkcenterId AND BottleIsReturn = 0 AND IsCancel = 0 )
    BEGIN 
        IF NOT EXISTS ( SELECT  *
                        FROM    AccessoryPlantEmptyRecoveryBottle
                        WHERE   WorkcenterId = @WorkcenterId AND ReplaceNewFlag = 0 )
        BEGIN
            SET @I_ReturnMessage = '警告！！！线体有空瓶未回收，不能领取新锡膏！';
            RETURN -1;
        END; 
    END; 

    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.AccessoryStir(NOLOCK)
                    WHERE   AccessoryBarcodeScan = @AccessoryBarcodeScan AND IsCancel = 0 )
    BEGIN
        SET @I_ReturnMessage = '扫描的辅料条码：' + @AccessoryBarcodeScan + ' 未搅拌，请先搅拌 !!!';
        RETURN -1;
    END;

    IF EXISTS ( SELECT  1
                FROM    AccessoryGetUse(NOLOCK)
                WHERE   AccessoryBarcodeScan = @AccessoryBarcodeScan AND IsCancel = 0 )
    BEGIN
        SET @I_ReturnMessage = '扫描的辅料条码：' + @AccessoryBarcodeScan + ' 已经领用 !!!';
        RETURN -1;
    END;
    ELSE
    BEGIN
			--申请主PK
        EXEC [dbo].[SysGetObjectPKId]
            @ObjectName = 'AccessoryGetUse' ,
            @PKID = @AccessoryGetUseId OUTPUT;

        INSERT  INTO AccessoryGetUse ( AccessoryGetUseId, AccessoryBarcodeScan, ProductId, WorkcenterId, ScanOperator,
                                       ResourceId, BottleIsReturn, UserId )
        VALUES  ( @AccessoryGetUseId, @AccessoryBarcodeScan, @ProductId, @WorkcenterId, @ScanOperator, @I_ResourceId, 0,
                  @I_OrBitUserId );
			-- 把出冰箱的设置为使用
        UPDATE  AccessoryOutRefrigerator
        SET     IsUsed = 1
        WHERE   AccessoryBarcodeScan = @AccessoryBarcodeScan AND IsUsed = 0;

        UPDATE  a
        SET     a.ReplaceNewFlag = 1
        FROM    AccessoryPlantEmptyRecoveryBottle a
        INNER JOIN (
                     SELECT MIN(AccessoryPlantEmptyRecoveryBottleId) MINID
                     FROM   AccessoryPlantEmptyRecoveryBottle
                     WHERE  WorkcenterId = @WorkcenterId AND ReplaceNewFlag = 0
                   ) b ON b.MINID = a.AccessoryPlantEmptyRecoveryBottleId
        WHERE   1 = 1;

        SET @I_ReturnMessage = '谢谢！扫描的辅料条码：' + @AccessoryBarcodeScan + ' 成功领用';
        RETURN 0;

    END;

    RETURN 0;

END;















