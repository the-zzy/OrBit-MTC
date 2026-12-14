
-- =============================================
-- Author:		<phoenix>
-- Create date: <10 27 2016  4:46PM>
-- Description:	为ProductCapacity创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductCapacitySaveData]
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
    @ProductId CHAR(12) = '' ,
    @UserName NVARCHAR(50) = '' ,
    @ProductName NVARCHAR(50) = '' ,
    @ProductDescription NVARCHAR(50) = '' ,
    @Capacity DECIMAL(12, 2) = 0 ,
    @Rhythm DECIMAL(12, 2) = 0 ,
    @CreateUserId CHAR(12) = '' ,
    @MachineWorkQty DECIMAL(18, 2) = 0 ,
    @ManualWorkQty DECIMAL(18, 2) = 0 ,
    @WorkPersonQty DECIMAL(18, 2) = 0 ,
    @InterceptionStaffing NVARCHAR(200) = '' ,
    @PortableStaffing NVARCHAR(200) = '' ,
    @Overtime NVARCHAR(200) = '' ,
    @OverwritingReasons NVARCHAR(200) = '' ,
    @MachineCapacity DECIMAL(12, 2) = 0 ,
    @Remarks NVARCHAR(200) ,
    @MakeType NVARCHAR(200) = '' ,
    @MachineFrontQty INT = 0 ,
    @HandFrontQty INT = 0 ,
    @BehindQty INT = 0 ,
    @TestQty INT = 0 ,
    @ModifyOperator NVARCHAR(20) = '',
    
    @AlarmLine0 VARCHAR(10) = '',
    @IsAutoCalculateCapacity BIT = 0,
    @ComponentCycleTime VARCHAR(10) = '', -- 单个元件节拍
    @PanelOperators INT = 0, -- 分板人数
    @FixtureOperators INT = 0, -- 装套模人数
    @PressOperators INT = 0, -- 压件人数
    @InsertOperators INT = 0, -- 插件人数
    @DifficultInsertComponents DECIMAL(18, 2) = 0 , -- 难插元件个数
    @BOMComponents DECIMAL(18, 2) = 0 , -- BOM元件数
    @ExcludedPartNumber VARCHAR(MAX) -- 排除料号
    --@AutoCapacity DECIMAL(18, 2) = 0 --产能测算值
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
    DECLARE @CapacityOld DECIMAL(12, 2) = 0; 
    DECLARE @MachineCapacityOld DECIMAL(12, 2) = 0;
    DECLARE @CapacityReduceOAAuditId CHAR(12) = '';
    DECLARE @Json NVARCHAR(MAX) = '';
    DECLARE @SendMsg NVARCHAR(1000)= '';
    DECLARE @ComponentCycleTimeR DECIMAL(18, 2);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'ProductCapacity';   --这里必须要是当前操作的表名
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
   
    --add by LZH 2023.08.17 产能自动计算
    SET @ComponentCycleTimeR = IIF(ISNULL(@ComponentCycleTime, '') = '', 0.00 ,CAST(@ComponentCycleTime AS DECIMAL(18, 2)));
       
    IF @IsAutoCalculateCapacity = 1
    BEGIN
    	EXEC @return_value = dbo.CalculateCapacityDoMethod
    		@ProductId = @I_ParentPKId,
    		@ComponentCycleTime = @ComponentCycleTime,
    		@PanelOperators = @PanelOperators,
    		@FixtureOperators = @FixtureOperators, -- 装套模人数
    		@PressOperators = @PressOperators, -- 压件人数
  			@InsertOperators = @InsertOperators, -- 插件人数
   			@DifficultInsertComponents = @DifficultInsertComponents, -- 难插元件个数
    		@ExcludedPartNumber = @ExcludedPartNumber,
    		@BOMComponents = @BOMComponents OUTPUT,
    		@AutoCapacity = @Capacity OUTPUT,
    		@I_ReturnMessage = @I_ReturnMessage OUTPUT;
    	
    	IF @return_value = -1 AND @I_ReturnMessage LIKE '%请检查%'
    	BEGIN
    		RETURN -1;
    	END
    	
    END
    ELSE
    BEGIN
    	EXEC dbo.CalculateCapacityDoMethod
    		@I_Sender = 'GetBOMComponents',
    		@ProductId = @I_ParentPKId,
    		@ExcludedPartNumber = @ExcludedPartNumber,
    		@BOMComponents = @BOMComponents OUTPUT;
    END  
    
    SELECT  @CapacityOld = ISNULL(Capacity, 0), @MachineCapacityOld = ISNULL(MachineCapacity, 0)
    FROM    ProductCapacity a ( NOLOCK )
    WHERE   ProductCapacityId = @I_PKId;
	-------------raoym 2023-11-08----------------
    

	UPDATE dbo.ProductCapacity
	SET OrigalCapacity=@CapacityOld,OrigalMachineCapacity=@MachineCapacityOld
	WHERE ProductCapacityId=@I_PKId
	---------------------------------------------
    IF @CapacityOld > @Capacity AND ISNULL(@Remarks, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:下调产能必须填写备注！';
        RETURN -1;
    END;

    IF @MachineCapacityOld > @MachineCapacity AND ISNULL(@Remarks, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:下调产能必须填写备注！';
        RETURN -1;
    END;

    IF @CapacityOld > @Capacity AND ISNULL(@ModifyOperator, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:下调产能必须填写修改人工号！';
        RETURN -1;
    END;

    IF @MachineCapacityOld > @MachineCapacity AND ISNULL(@ModifyOperator, '') = ''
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

    IF NOT EXISTS ( SELECT  ProductCapacityId
                    FROM    ProductCapacity
                    WHERE   ProductCapacityId = @I_PKId )
    BEGIN
        INSERT  INTO ProductCapacity ( ProductCapacityId, ProductId, Capacity, MachineCapacity, Rhythm, MachineWorkQty,
                                       ManualWorkQty, WorkPersonQty, InterceptionStaffing, PortableStaffing, Overtime,
                                       OverwritingReasons, CreateUserId, Remarks, MakeType, CreateDate, MachineFrontQty,
                                       HandFrontQty, BehindQty, TestQty, IsAutoCalculateCapacity, ComponentCycleTime,
									   PanelOperators, FixtureOperators, PressOperators, InsertOperators, 
									   DifficultInsertComponents, BOMComponents, ExcludedPartNumber,Operator )
        VALUES  ( @I_PKId, @I_ParentPKId, @Capacity, @MachineCapacity, @Rhythm, @MachineWorkQty, @ManualWorkQty,
                  @WorkPersonQty, @InterceptionStaffing, @PortableStaffing, @Overtime, @OverwritingReasons,
                  @I_OrBitUserId, @Remarks, @MakeType, GETDATE(), @MachineFrontQty, @HandFrontQty, @BehindQty, @TestQty,
                  @IsAutoCalculateCapacity, @ComponentCycleTimeR, @PanelOperators, @FixtureOperators, @PressOperators,
    			  @InsertOperators, @DifficultInsertComponents, @BOMComponents, @ExcludedPartNumber,@ModifyOperator);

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
                    WHERE   TabelId = @I_PKId AND AuditStatus NOT IN ( 3, 4 ) )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:上一次变更OA未审批完成，请勿重复修改11！';
            RETURN -1;
        END;

        IF @CapacityOld > @Capacity OR @MachineCapacityOld > @MachineCapacity
        BEGIN
            EXEC [dbo].[SysGetObjectPKId]
                '' ,
                'CapacityReduceOAAudit' ,
                @CapacityReduceOAAuditId OUTPUT;

            INSERT  INTO dbo.CapacityReduceOAAudit ( CapacityReduceOAAuditId, CapacityTabelName, Operator, TabelId,
                                                     ProductId, OriginalCapacity, NewCapacity, OriginalMachineCapacity,
                                                     NewMachineCapacity, Remarks, AuditStatus, CreateDate )
            VALUES  ( @CapacityReduceOAAuditId, 'ProductCapacity', @ModifyOperator, @I_PKId, @ProductId, @CapacityOld,
                      @Capacity, @MachineCapacityOld, @MachineCapacity, @Remarks, 0, GETDATE() );

            SET @Json = '{
						"creator": "' + @ModifyOperator + '",
						"workflowid": "29723",
						"isNextFlow": "1",
						"title": "' + @ProductName + '产能更改审批流程",
						"ifhead": "1",
						"main": [{
							"ph": "' + @ProductName + '",
							"jx": "",
							"mb": "",
							"ybzcn": "' + CAST(@CapacityOld AS VARCHAR(20)) + '",
							"xbzcn": "' + CAST(@Capacity AS VARCHAR(20)) + '",
							"yjccn": "' + CAST(@MachineCapacityOld AS VARCHAR(20)) + '",
							"xjccn": "' + CAST(@MachineCapacity AS VARCHAR(20)) + '",
							"dzyy": "' + @Remarks + '",
							"cnbid": "' + @I_PKId + '",
							"jlbid": "' + @CapacityReduceOAAuditId + '",
							"cj": "1"
						}]
					}';

            SELECT  @Json = dbo.MESCallHelperHttp_ExecRequest('http://192.168.70.21/amtc/CreateWorkFlow', @Json, '',
                                                              'POST');

            DECLARE @status NVARCHAR(10) = '';

            SELECT  @status = StringValue
            FROM    dbo.ParseJSON(@Json)
            WHERE   NAME = 'status';

            UPDATE  dbo.CapacityReduceOAAudit
            SET     AuditStatus = IIF(@status = 0, 1, 2)
            WHERE   CapacityReduceOAAuditId = @CapacityReduceOAAuditId;

            UPDATE  ProductCapacity
            SET     Rhythm = @Rhythm, CreateUserId = @I_OrBitUserId, MachineWorkQty = @MachineWorkQty,
                    ManualWorkQty = @ManualWorkQty, WorkPersonQty = @WorkPersonQty,
                    InterceptionStaffing = @InterceptionStaffing, PortableStaffing = @PortableStaffing,
                    Overtime = @Overtime, OverwritingReasons = @OverwritingReasons, Remarks = @Remarks,
                    MakeType = @MakeType, MachineFrontQty = @MachineFrontQty, HandFrontQty = @HandFrontQty,
                    BehindQty = @BehindQty, TestQty = @TestQty,
                    IsAutoCalculateCapacity = @IsAutoCalculateCapacity, ComponentCycleTime = @ComponentCycleTimeR,
                    PanelOperators = @PanelOperators, FixtureOperators = @FixtureOperators, 
                    PressOperators = @PressOperators, InsertOperators = @InsertOperators,
                    DifficultInsertComponents = @DifficultInsertComponents, BOMComponents = @BOMComponents,
                    ExcludedPartNumber = @ExcludedPartNumber,ModifyDate=GETDATE(),Operator=@ModifyOperator
            WHERE   ProductCapacityId = @I_PKId;

            SET @I_ReturnMessage = 'ServerMessage:下调产能，已触发OA流程审核审核完成自动生效！';
            RETURN 0;
        END;
        ELSE
        BEGIN

			-----------异常消息推送人员维护 raoym 2023-11-02------------
			DECLARE @User NVARCHAR(max)='';
			SELECT @User =IIF(isnull(@User,'')='','',@User+'|')+TypeCodeItemeType FROM dbo.TypeCodeItem WHERE TypeCodeId='TPCX0000000V'

			-----------------------------------------------------------------

            IF ISNULL(@CapacityOld, 0) <> ISNULL(@Capacity, 0)
            BEGIN
                SET @SendMsg = '品号：' + @ProductName + '的手插产能由' + CONVERT(VARCHAR(20), @CapacityOld) + '修改为：' + CONVERT(VARCHAR(20), @Capacity); 

				
                EXEC SendMsgToOADoMethod
                    @I_ReturnMessage = @I_ReturnMessage ,
                    @SendMsg = @SendMsg ,
                    @UserName = @User;  -- 许洪林            
            END; 

            IF ISNULL(@MachineCapacityOld, 0) <> ISNULL(@MachineCapacity, 0)
            BEGIN
                SET @SendMsg = '品号：' + @ProductName + '的机插产能由' + CONVERT(VARCHAR(20), @MachineCapacityOld) + '修改为：' + CONVERT(VARCHAR(20), @MachineCapacity); 

				
                EXEC SendMsgToOADoMethod
                    @I_ReturnMessage = @I_ReturnMessage ,
                    @SendMsg = @SendMsg ,
                    @UserName =@User;  -- 许洪林          
            END; 

            UPDATE  ProductCapacity
            SET     Capacity = @Capacity, Rhythm = @Rhythm, CreateUserId = @I_OrBitUserId,
                    MachineWorkQty = @MachineWorkQty, ManualWorkQty = @ManualWorkQty, WorkPersonQty = @WorkPersonQty,
                    InterceptionStaffing = @InterceptionStaffing, PortableStaffing = @PortableStaffing,
                    Overtime = @Overtime, OverwritingReasons = @OverwritingReasons, MachineCapacity = @MachineCapacity,
                    Remarks = @Remarks, MakeType = @MakeType, MachineFrontQty = @MachineFrontQty,
                    HandFrontQty = @HandFrontQty, BehindQty = @BehindQty, TestQty = @TestQty,
                    IsAutoCalculateCapacity = @IsAutoCalculateCapacity, ComponentCycleTime = @ComponentCycleTimeR,
                    PanelOperators = @PanelOperators, FixtureOperators = @FixtureOperators, 
                    PressOperators = @PressOperators, InsertOperators = @InsertOperators,
                    DifficultInsertComponents = @DifficultInsertComponents, BOMComponents = @BOMComponents,
                    ExcludedPartNumber = @ExcludedPartNumber,ModifyDate=GETDATE(),Operator = @ModifyOperator
            WHERE   ProductCapacityId = @I_PKId;

        END;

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






