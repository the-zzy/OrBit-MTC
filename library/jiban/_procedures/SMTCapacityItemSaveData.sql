
-- =============================================
-- Author:		<phoenix>
-- Create date: <10 12 2016  6:32PM>
-- Description:	为SMTCapacityItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTCapacityItemSaveData]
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
    @SMTCapacityId CHAR(12) = '' ,
    @MachineTime1 INT = 0 ,
    @MachineTime2 INT = 0 ,
    @StandardCapacity INT = 0 ,
    @ModifyUserId CHAR(12) = '' ,
    @ModifyUser NVARCHAR(50) = '' ,
    @ModifyDate DATETIME = NULL ,
    @CreateUserId CHAR(12) = '' ,
    @ModifyPassword VARCHAR(20) = '' ,
    @Remarks NVARCHAR(200) = '' ,
    @ModifyOperator NVARCHAR(20) = ''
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

    DECLARE @CapacityReduceOAAuditId CHAR(12) = '';
    DECLARE @ProductId CHAR(12) = '';
    DECLARE @ProductName NVARCHAR(50) = '';
    DECLARE @WorkCenterModel NVARCHAR(50) = '';
    DECLARE @Side VARCHAR(2) = '';

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'SMTCapacityItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

    DECLARE @Json NVARCHAR(MAX) = '';

    DECLARE @OldStandardCapacity INT = 0;
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    IF ISNULL(@ModifyPassword, '') <> '203618'
    BEGIN
        SET @I_ReturnMessage = '请输入正确的密码，不然无法保存';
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

    SELECT  @OldStandardCapacity = ISNULL(StandardCapacity, 0)
    FROM    dbo.SMTCapacity
    WHERE   SMTCapacityId = @I_ParentPKId;

    IF @OldStandardCapacity > @StandardCapacity AND ISNULL(@Remarks, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:下调产能必须填写备注！';
        RETURN -1;
    END;

    IF @OldStandardCapacity > @StandardCapacity AND ISNULL(@ModifyOperator, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:下调产能必须填写修改人工号！';
        RETURN -1;
    END;
	
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.PersonInfo
                    WHERE   PersonNumber = @ModifyOperator AND IsActivity = 1 ) AND ISNULL(@ModifyOperator, '') <> ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:工号在系统中不存！';
        RETURN -1;
    END;

	

    IF NOT EXISTS ( SELECT  SMTCapacityItemId
                    FROM    SMTCapacityItem
                    WHERE   SMTCapacityItemId = @I_PKId )				
    BEGIN
		--raoym 2023-10-18
		IF EXISTS(SELECT 1 FROM dbo.SMTCapacityItem WHERE SMTCapacityId =@I_ParentPKId) 
		BEGIN
			   SET @I_ReturnMessage = 'ServerMessage:当前已存在一条产能数据，禁止添加！';
			   RETURN -1;
		END
        ----------------

        INSERT  INTO SMTCapacityItem ( SMTCapacityItemId, SMTCapacityId, MachineTime1, MachineTime2, StandardCapacity,
                                       ModifyUserId, ModifyDate, CreateUserId )
        VALUES  ( @I_PKId, @I_ParentPKId, @MachineTime1, @MachineTime2, @StandardCapacity, @I_OrBitUserId, @ModifyDate,
                  @I_OrBitUserId );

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
			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        IF EXISTS ( SELECT  1
                    FROM    dbo.CapacityReduceOAAudit
                    WHERE   TabelId = @I_ParentPKId AND AuditStatus NOT IN ( 3, 4 ) )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:上一次变更OA未审批完成，请勿重复修改！';
            RETURN -1;
        END;

        UPDATE  SMTCapacityItem
        SET     MachineTime1 = @MachineTime1, MachineTime2 = @MachineTime2, StandardCapacity = @StandardCapacity,
                ModifyUserId = @I_OrBitUserId, ModifyDate = GETDATE()
        WHERE   SMTCapacityItemId = @I_PKId;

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

    IF @OldStandardCapacity > @StandardCapacity
    BEGIN
		
        SELECT  @ProductId = a.ProductId, @ProductName = b.prdname, @WorkCenterModel = WorkCenterModel, @Side = Side
        FROM    dbo.SMTCapacity a
        LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
        WHERE   SMTCapacityId = @I_ParentPKId;

        EXEC [dbo].[SysGetObjectPKId]
            '' ,
            'CapacityReduceOAAudit' ,
            @CapacityReduceOAAuditId OUTPUT;

        INSERT  INTO dbo.CapacityReduceOAAudit ( CapacityReduceOAAuditId, CapacityTabelName, Operator, TabelId,
                                                 ProductId, OriginalCapacity, NewCapacity, WorkCenterModel, Side,
                                                 Remarks, AuditStatus, CreateDate )
        VALUES  ( @CapacityReduceOAAuditId, 'SMTCapacity', @ModifyOperator, @I_ParentPKId, @ProductId,
                  @OldStandardCapacity, @StandardCapacity, @WorkCenterModel, @Side, @Remarks, 0, GETDATE() );

        SET @Json = '{
						"creator": "' + @ModifyOperator + '",
						"workflowid": "29723",
						"isNextFlow": "1",
						"title": "' + @ProductName + '产能更改审批流程",
						"ifhead": "1",
						"main": [{
							"ph": "' + @ProductName + '",
							"jx": "' + @WorkCenterModel + '",
							"mb": "' + @Side + '",
							"ybzcn": "' + CAST(@OldStandardCapacity AS VARCHAR(20)) + '",
							"xbzcn": "' + CAST(@StandardCapacity AS VARCHAR(20)) + '",
							"dzyy": "' + @Remarks + '",
							"cnbid": "' + @I_ParentPKId + '",
							"jlbid": "' + @CapacityReduceOAAuditId + '",
							"cj": "0"
						}]
					}';

		DECLARE @Url NVARCHAR(MAX) = '';
		DECLARE @token NVARCHAR(MAX) = '';
		DECLARE @Return_Msg NVARCHAR(MAX) = '';
		EXEC @Return_Msg = dbo.MESCallHelperHttp_ExecRequest
			@url = N'http://172.16.8.220:8021/api/rest/core/auth/login?userName=admin01&password=Admin_01' , -- nvarchar(500)
			@reqData = N'' , -- nvarchar(max)
			@headers = N'' , -- nvarchar(max)
			@reqMethod = N'POST' -- nvarchar(50)

		SELECT @token = StringValue
		FROM dbo.ParseJSON(@Return_Msg)
		WHERE NAME = 'identitytoken'

		SET @Url = 'http://172.16.8.220:8021/api/system/oa/create_workflow?identitytoken=' + @token;

        EXEC @Json = dbo.MESCallHelperHttp_ExecRequest
			@url = @Url , -- nvarchar(500)
			@reqData = @Json , -- nvarchar(max)
			@headers = N'' , -- nvarchar(max)
			@reqMethod = N'POST' -- nvarchar(50)

        DECLARE @status NVARCHAR(10) = '';

        SELECT  @status = StringValue
        FROM    dbo.ParseJSON(@Json)
        WHERE   NAME = 'requestid';

        UPDATE  dbo.CapacityReduceOAAudit
        SET     AuditStatus = IIF(@status > 0, 1, 2), Remarks = Remarks + '/' + @status
        WHERE   CapacityReduceOAAuditId = @CapacityReduceOAAuditId;
		
        SET @I_ReturnMessage = 'ServerMessage:下调产能，已触发OA流程审核审核完成自动生效！';
        RETURN 0;
    END;

	--更新标准产能到主表SMTCapacity中
    UPDATE  SMTCapacity
    SET     StandardCapacity = @StandardCapacity, ModifyDate = GETDATE()
    WHERE   SMTCapacityId = @I_ParentPKId;
		
    SELECT  @ModifyObject, @I_PKId, @ModifyType, @I_OrBitUserName, @FieldsChanged;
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











