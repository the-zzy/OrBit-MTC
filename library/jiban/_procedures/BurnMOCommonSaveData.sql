
-- =============================================
-- Author:		<1003153>
-- Create date: <01   9 2025  9:54AM>
-- Description:	为BurnMOCommon创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BurnMOCommonSaveData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,      --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT,                      --向客户端报告是否是新行
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT, --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1',                     --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '',                --插件命令
    @I_OrBitUserId CHAR(12) = '',                    --用户ID
    @I_OrBitUserName NVARCHAR(100) = '',             --用户名
    @I_ResourceId CHAR(12) = '',                     --资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '',              --资源名
    @I_PKId CHAR(12) = '',                           --主键
    @I_SourcePKId CHAR(12) = '',                     --执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '',                     --父级主键
    @I_Parameter NVARCHAR(100) = '',                 --插件参数
                                                     --以上变量为服务固定接口参数，必须在每一个Save过程中实现。

                                                     --以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

                                                     --警告:	以下变量请一定要赋以默认值，否则前台程序会报错
                                                     --提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
                                                     --      否则会导致因在更新时为参数不找到出前台程序报错。>
                                                     --提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
    @MOName NVARCHAR(50) = '',
    @ProjectName NVARCHAR(50) = '',
    @ProjectChecksum NVARCHAR(50) = '',
    @TaskName NVARCHAR(50) = '',
    @prdname NVARCHAR(50) = '',
    @ICPackage NVARCHAR(50) = '',
    @VendorName NVARCHAR(50) = '' 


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

    DECLARE @MOId NVARCHAR(50);
    DECLARE @ProductId NVARCHAR(50);
    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = N'BurnMOCommon'; --这里必须要是当前操作的表名
    SET @ModifyType = N'';


    DECLARE @BurnMOCommonId CHAR(12) = '';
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
    SELECT @MOId = MOId
    FROM MO
    WHERE MOName = @MOName;
    IF ISNULL(@MOId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:没有此工单号，请输入正确的工单号！';
        RETURN -1;
    END;



    SELECT @ProductId = b.ProductId
    FROM MO a
    INNER JOIN MOItem b ON a.MOId = b.MOId
    INNER JOIN Product c  ON c.ProductId = b.ProductId
    WHERE a.MOId = @MOId  AND c.prdname = @prdname; --AND ISNULL(b.DeleteFlag,'') =''

    IF ISNULL(@ProductId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:此工单明细下没有此料号！';
        RETURN -1;
    END;
	DECLARE @BurnMOId CHAR(12)=''
	SELECT @BurnMOId=BurnMOId FROM dbo.BurnMO WITH(NOLOCK) WHERE (MOId=@MOId AND ProductId=@ProductId) OR @I_PKId=BurnMOId

    SELECT @BurnMOCommonId = BurnMOCommonId
    FROM BurnMOCommon
    WHERE MOId = @MOId AND ProductId = @ProductId  AND VendorName = @VendorName;

	IF ISNULL(@VendorName,'')='昂科' AND @ProjectName NOT LIKE '%.apr'
	BEGIN 
		SET @I_ReturnMessage = 'ServerMessage:昂科对应工程文件名称是【.apr】结尾，请检查！';
        RETURN -1;
	END 
	IF ISNULL(@VendorName,'')='浦洛' AND @ProjectName NOT LIKE '%.img'
	BEGIN 
		SET @I_ReturnMessage = 'ServerMessage:浦洛对应工程文件名称是【.img】结尾，请检查！';
        RETURN -1;
	END 

    IF NOT EXISTS(SELECT 1 FROM BurnMOCommon WHERE BurnMOCommonId=@I_PKId)
    BEGIN
        IF ISNULL(@BurnMOCommonId, '') <> ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:已有此工单与此产品的数据 请在原基础修改！';
            RETURN -1;
        END;

		IF ISNULL(@VendorName,'')='昂科'
			BEGIN 
				--修改时如果不存在就插入新记录
				IF ISNULL(@BurnMOId,'')=''
				BEGIN 
					INSERT INTO dbo.BurnMO
					(
						BurnMOId,
						MOId,
						ProductId,
						ProjectName,
						ProjectChecksum,
						TaskName,
						CreateUserId,
						CreateDate, 
						ICPackage
					) 
					VALUES
					(@I_PKId, @MOId, @ProductId, @ProjectName, @ProjectChecksum, @TaskName, @I_OrBitUserId, GETDATE(), @ICPackage);
				END 
				ELSE--否则更新
				BEGIN 
					UPDATE BurnMO
					SET MOId = @MOId,
						ProductId = @ProductId,
						ProjectName = @ProjectName,
						ProjectChecksum = @ProjectChecksum,
						TaskName = @TaskName,
						ModifyDate = GETDATE(),
						ICPackage = @ICPackage,
						ModifyUserId = @I_OrBitUserId 
					WHERE BurnMOId = @BurnMOId;
				END 
			END 

        INSERT INTO BurnMOCommon
        (
            BurnMOCommonId,
            MOId,
            ProductId,
            ProjectName,
            ProjectChecksum,
            TaskName,
            CreateUserId,
            CreateDate,
            ICPackage,
            VendorName
        )
        VALUES
        (@I_PKId, @MOId, @ProductId, @ProjectName, @ProjectChecksum, @TaskName, @I_OrBitUserId, GETDATE(), @ICPackage,
         @VendorName);

        SET @I_IsNewRow = 1;
        SET @ModifyType = N'Insert';
        --获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine @ModifyObject,
                                      @I_PKId,
                                      @FieldsChanged OUTPUT;

    END;
    ELSE
    BEGIN
		IF ISNULL(@BurnMOCommonId, '')<>'' AND  ISNULL(@BurnMOCommonId, '')<> @I_PKId
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:已有此工单与此产品的数据 不允许修改！';
            RETURN -1;
        END;

        --获更新前的记录
        EXEC SysGetTableFieldsCombine @ModifyObject,
                                      @I_PKId,
                                      @FieldsValueOld OUTPUT;
		IF ISNULL(@VendorName,'')='昂科'
		BEGIN 
			--修改时如果不存在就插入新记录
			IF ISNULL(@BurnMOId,'')=''
			BEGIN 
				INSERT INTO dbo.BurnMO
				(
					BurnMOId,
					MOId,
					ProductId,
					ProjectName,
					ProjectChecksum,
					TaskName,
					CreateUserId,
					CreateDate, 
					ICPackage
				) 
				VALUES
				(@I_PKId, @MOId, @ProductId, @ProjectName, @ProjectChecksum, @TaskName, @I_OrBitUserId, GETDATE(), @ICPackage);
			END 
			ELSE--否则更新
			BEGIN 
				UPDATE BurnMO
				SET MOId = @MOId,
					ProductId = @ProductId,
					ProjectName = @ProjectName,
					ProjectChecksum = @ProjectChecksum,
					TaskName = @TaskName,
					ModifyDate = GETDATE(),
					ICPackage = @ICPackage,
					ModifyUserId = @I_OrBitUserId 
				WHERE BurnMOId = @BurnMOId;
			END 
		END 

        UPDATE BurnMOCommon
        SET MOId = @MOId,
            ProductId = @ProductId,
            ProjectName = @ProjectName,
            ProjectChecksum = @ProjectChecksum,
            TaskName = @TaskName,
            ModifyDate = GETDATE(),
            ICPackage = @ICPackage,
            ModifyUserId = @I_OrBitUserId,
            VendorName = @VendorName
        WHERE BurnMOCommonId = @I_PKId;

        SET @ModifyType = N'Update';
        --获更新后的记录,并进行比较
        EXEC SysGetTableFieldsCombine @ModifyObject,
                                      @I_PKId,
                                      @FieldsValueNew OUTPUT;
        EXEC SysGetTableFieldsCompare @FieldsValueOld,
                                      @FieldsValueNew,
                                      @FieldsChanged OUTPUT;

    END;

    --最后将所做的修改入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory] @ObjectName = @ModifyObject,
                                             @TablePKId = @I_PKId,
                                             @ModifyType = @ModifyType,
                                             @UserName = @I_OrBitUserName,
                                             @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;
