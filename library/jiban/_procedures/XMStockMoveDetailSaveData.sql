
-- =============================================
-- Author:		<1001714>
-- Create date: <08 24 2021  9:58AM>
-- Description:	为XMStockMoveDetail创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[XMStockMoveDetailSaveData]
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
    @XMStockMoveMasterId CHAR(12) = '' ,
    @batch_id VARCHAR(13) = '' ,
    @batch_row VARCHAR(10) = '' ,
    @midoc_num VARCHAR(20) = '' ,
    @midoc_row VARCHAR(10) = '' ,
    @FromTableId VARCHAR(12) = '' ,
    @ModifyDate DATETIME = NULL ,
    @IsCancel BIT = 0 ,
    @wo_consum VARCHAR(1) = '' ,
    @comm_itm NVARCHAR(300) = '' ,
    @remark1 NVARCHAR(255) = '' ,
    @remark2 NVARCHAR(255) = '' ,
    @Remarks NVARCHAR(255) = '' ,
    @FromTable VARCHAR(50) = '' ,
    @material2 NVARCHAR(50) = '' ,
    @mat_desc2 NVARCHAR(300) = '' ,
    @quantity2 NUMERIC(18, 4) = 0 ,
    @mi_proj2 NVARCHAR(50) = '' ,
    @ware_type VARCHAR(2) = '' ,
    @good_bad VARCHAR(2) = '' ,
    @vndoc_num VARCHAR(20) = '' ,
    @vndoc_row VARCHAR(10) = '' ,
    @material1 NVARCHAR(50) = '' ,
    @mat_desc1 NVARCHAR(300) = '' ,
    @quantity1 NUMERIC(18, 4) = 0 ,
    @mi_proj1 NVARCHAR(50) = ''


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

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'XMStockMoveDetail';   --这里必须要是当前操作的表名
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

    IF NOT EXISTS ( SELECT  XMStockMoveDetailId
                    FROM    XMStockMoveDetail
                    WHERE   XMStockMoveDetailId = @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:不允许创建！';
        RETURN -1;

        INSERT  INTO XMStockMoveDetail ( XMStockMoveDetailId, XMStockMoveMasterId, batch_id, batch_row, midoc_num,
                                         midoc_row, FromTableId, ModifyDate, IsCancel, wo_consum, comm_itm, remark1,
                                         remark2, Remarks, FromTable, material2, mat_desc2, quantity2, mi_proj2,
                                         ware_type, good_bad, vndoc_num, vndoc_row, material1, mat_desc1, quantity1,
                                         mi_proj1 )
        VALUES  ( @I_PKId, @XMStockMoveMasterId, @batch_id, @batch_row, @midoc_num, @midoc_row, @FromTableId,
                  @ModifyDate, @IsCancel, @wo_consum, @comm_itm, @remark1, @remark2, @Remarks, @FromTable, @material2,
                  @mat_desc2, @quantity2, @mi_proj2, @ware_type, @good_bad, @vndoc_num, @vndoc_row, @material1,
                  @mat_desc1, @quantity1, @mi_proj1 );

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
		
        IF EXISTS ( SELECT  1
                    FROM    dbo.XMStockMoveMaster
                    WHERE   XMStockMoveMasterId = @I_ParentPKId AND IsUpload = 3 )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:已上传成功,不允许修改！';
            RETURN -1;
        END;

        IF EXISTS ( SELECT  1
                    FROM    [172.16.9.164].MID.dbo.XMStockMoveMaster
                    WHERE   XMStockMoveMasterId = @I_ParentPKId AND IsUpload = 1 )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:已上传成功,不允许修改！';
            RETURN -1;
        END;

        --IF EXISTS ( SELECT  1
        --            FROM    dbo.XMStockMoveMaster
        --            WHERE   XMStockMoveMasterId = @I_ParentPKId AND IsUpload <> 4 )
        --BEGIN
        --    SET @I_ReturnMessage = 'ServerMessage:单据非上传失败,不允许修改！';
        --    RETURN -1;
        --END;

			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  XMStockMoveDetail
        SET     midoc_num = @midoc_num, midoc_row = @midoc_row, quantity1 = @quantity1,good_bad = @good_bad,
				material1 = @material1, mi_proj1 = @mi_proj1, mat_desc1 = LEFT(@mat_desc1,40),
				material2=@material2,mat_desc2= LEFT(@mat_desc2,40),ware_type=@ware_type,vndoc_num=@vndoc_num,vndoc_row=@vndoc_row
        WHERE   XMStockMoveDetailId = @I_PKId;

        UPDATE  .dbo.XMStockMoveMaster
        SET     midoc_num = @midoc_num,FailNum=0
        WHERE   XMStockMoveMasterId = @I_ParentPKId;

        UPDATE  [172.16.9.164].MID.dbo.XMStockMoveDetail
        SET     midoc_num = @midoc_num, midoc_row = @midoc_row, quantity1 = @quantity1,good_bad = @good_bad,
				material1 = @material1, mi_proj1 = @mi_proj1, mat_desc1 = LEFT(@mat_desc1,40)
				,material2=@material2,mat_desc2= LEFT(@mat_desc2,40),ware_type=@ware_type,vndoc_num=@vndoc_num,vndoc_row=@vndoc_row
        WHERE   XMStockMoveDetailId = @I_PKId;

        UPDATE  [172.16.9.164].MID.dbo.XMStockMoveMaster
        SET     midoc_num = @midoc_num, remark2 = '更换93单号入库',FailNum=0
        WHERE   XMStockMoveMasterId = @I_ParentPKId AND IsUpload = 0;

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









