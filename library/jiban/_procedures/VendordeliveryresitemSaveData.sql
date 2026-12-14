
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 17 2017  6:14PM>
-- Description:	为Vendordeliveryresitem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendordeliveryresitemSaveData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT ,				--向客户端报告是否是新行
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_SourcePKId CHAR(12) = '' ,			--执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
    @Productid NCHAR(12) = '' ,
    @RejectQty NUMERIC(18, 4) = 0 ,
    @DeliveryQty NUMERIC(18, 4) = 0 ,
    @IQCQTY NUMERIC(18, 4) = 0 ,
    @Createuserid NCHAR(12) = '' ,
    @Vendordeliveryresid NCHAR(12) = '' ,
    @ReceivedQty NUMERIC(18, 4) = 0 ,
    @IQCUSRID CHAR(12) = ''


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

    DECLARE @ModifyObject NVARCHAR(50);
    DECLARE @ModifyType NVARCHAR(20);
    DECLARE @return_value INT;
    DECLARE @S_ReturnMessage NVARCHAR(100);

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);
    DECLARE @diffqty DECIMAL(18, 2);
    DECLARE @OldDeliveryQty NUMERIC(18, 4)= 0;

	--DECLARE @productid     NVARCHAR(12)=''

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'Vendordeliveryresitem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end


    IF NOT EXISTS ( SELECT  Vendordeliveryresitemid
                    FROM    Vendordeliveryresitem
                    WHERE   Vendordeliveryresitemid = @I_PKId )
    BEGIN
        INSERT  INTO Vendordeliveryresitem ( Productid, RejectQty, Vendordeliveryresitemid, DeliveryQty, IQCQTY,
                                             Createuserid, Vendordeliveryresid, ReceivedQty, IQCUSRID )
        VALUES  ( @Productid, @RejectQty, @I_PKId, @DeliveryQty, @IQCQTY, @Createuserid, @Vendordeliveryresid,
                  @ReceivedQty, @IQCUSRID );

        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
			--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;

    END;
    ELSE
    BEGIN
			
		-- 检查是否已经提交QMS系统， 如果已经提交， 则不能修改数量
        SELECT  @OldDeliveryQty = DeliveryQty
        FROM    Vendordeliveryresitem(NOLOCK)
        WHERE   Vendordeliveryresitemid = @I_PKId;

        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.Vendordeliveryresitem(NOLOCK)
                    WHERE   Vendordeliveryresitemid = @I_PKId AND IsQMS = 1 ) AND ISNULL(@OldDeliveryQty, 0) = ISNULL(@DeliveryQty,
                                                                                                        0)
        BEGIN
            IF EXISTS ( SELECT  *
                        FROM    OPENQUERY(QMSPROD, ' SELECT MESID, SEND_STATE  FROM IQC_IIAR  ')
                        WHERE   MESID = @I_PKId AND SEND_STATE <> '待检验' )
            BEGIN 
                SET @I_ReturnMessage = 'ServerMessage:该单QMS系统已经检验,不能再修改数量!';
                RETURN -1; 
            END; 
        END;	
		--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  Vendordeliveryresitem
        SET     Productid = @Productid,
			   -- RejectQty=@RejectQty,
                DeliveryQty = @DeliveryQty,
			    --IQCQTY=@IQCQTY,
                Createuserid = @Createuserid, Vendordeliveryresid = @Vendordeliveryresid, ReceivedQty = @ReceivedQty,
                IQCUSRID = @IQCUSRID
        WHERE   Vendordeliveryresitemid = @I_PKId;

        SET @ModifyType = 'Update';
			--获更新后的记录,并进行比较
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueNew OUTPUT;
        EXEC SysGetTableFieldsCompare
            @FieldsValueOld ,
            @FieldsValueNew ,
            @FieldsChanged OUTPUT;

    END;
        
    SELECT  @DeliveryQty = SUM(ISNULL(DeliveryQty, 0)), @ReceivedQty = SUM(ISNULL(ReceivedQty, 0))
    FROM    Vendordeliveryresitem WITH ( NOLOCK )
    WHERE   Vendordeliveryresid = @I_ParentPKId;
		
    UPDATE  VendorDeliveryRes
    SET     DeliveryQty = @DeliveryQty, ReceivedQty = @ReceivedQty,
            IQCMove = CASE WHEN @DeliveryQty = @ReceivedQty THEN 1
                           ELSE 0
                      END
    WHERE   VendorDeliveryResID = @I_ParentPKId;

	--  Add by  Wang AL 2020.10.15  修改了送货数量， 如果送货数量和点收数一致就移动到QMS检验
    UPDATE  a
    SET     a.IsQMS = IIF(b.Vendorid = 'VEN100001BXN', 0, 1), MoveDate = GETDATE(),
            a.Status = IIF(b.Vendorid = 'VEN100001BXN', '免检', '已报检')
    FROM    Vendordeliveryresitem a
    INNER JOIN dbo.VendorDeliveryRes b ( NOLOCK ) ON b.VendorDeliveryResID = a.Vendordeliveryresid
    WHERE   b.VendorDeliveryResID = @I_ParentPKId AND b.ReceivedQty = b.DeliveryQty AND ISNULL(a.IsQMS, 0) = 0;



    	--最后将所做的修改入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;




