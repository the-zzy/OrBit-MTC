
-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<保存Workcenter，支持Insert以
-- 及Update以及规则检查>
-- =============================================
CREATE PROCEDURE [dbo].[WorkcenterSaveData]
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
--以上12个变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。
--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
    @WorkcenterName NVARCHAR(50) = '' ,
    @WorkcenterDescription NVARCHAR(100) = '' ,
    @FactoryId CHAR(12) = '' ,
    @FactoryName NVARCHAR(50) = '' ,
    @Divisionid CHAR(12) = '' ,
    @DivisionName NVARCHAR(50) = '' ,
    @SiteId CHAR(12) = '' ,
    @SiteName NVARCHAR(50) = '' ,
    @Worktime NUMERIC(9, 2) = 0 ,
    @Overtime NUMERIC(9, 2) = 0 ,
    @PlanCapacity INT = 0 ,
    @IsClosed BIT = 0 ,
    @IsAllProductFamily BIT = 0 ,
    @ProductStoreTypeId CHAR(1) = '0' ,
    @ProductStoreType NVARCHAR(50) = '' ,
    @WorkcenterTypeId CHAR(12) = '' ,
    @WorkcenterType NVARCHAR(20) = '' ,
    @ModifyDate DATETIME = NULL ,
    @CloseClear BIT = 0 ,
    @WorkTimeGroup VARCHAR(10) = '' ,
    @WorkModelId VARCHAR(10) = '' ,
    @WorkRhythm VARCHAR(10) = '' ,
    @WorkPersonQty INT = 0 ,
    @WorkMachineQty INT = 0 ,
    @SMTMachinePoint INT = 0 ,
    @PMCStaff VARCHAR(20) = '' ,
    @PMCManager VARCHAR(20) = '' ,
    @DepositCode CHAR(8) = '' ,
    @PackMaterialLGORT CHAR(8) = '' , /* 1003076 Z116 PackMaterialLGORT SaveData */
    @MaterielOperator NVARCHAR(50) = '' ,
    @IsBilateral BIT = 0 ,
    @IsNewLine BIT = 0 ,
    @IsPCBBackFlush BIT = 0 ,
    @IsIPQCCheck BIT = 0 ,
    @IsWarehouseCheck BIT = 0,
	@QCChecker NVARCHAR(20)=''  
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    SET NOCOUNT ON;
	
	--初始化一些变量
    DECLARE @ModifyObject NVARCHAR(50);
    DECLARE @ModifyType NVARCHAR(20);
    DECLARE @return_value INT;
    DECLARE @S_ReturnMessage NVARCHAR(100);

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);
	--declare @CloseCleartime datetime=null
    DECLARE @OldIsNewLine BIT = 0;
    DECLARE @OldNewLineDate DATETIME = NULL;
	DECLARE @WarehouseCheck BIT = 0

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'Workcenter';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

	----获取登陆用户的工厂和部门
	--declare @FactoryId char(12),@DivisionId char(12)
	--Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    IF @WorkcenterName LIKE '%复制%'
        RETURN 0;

    IF @I_OrBitUserName = 'SC1901'
        RETURN 0;

	IF @ProductStoreType<>'V'
		SET @ProductStoreType='0'

	--IsPCBBackFlush

	--if @CloseClear = 1 
	--  set @CloseCleartime = Getdate()
	--else
	--   set @CloseClear = Getdate()-1
	--各种规则检查段开始
	--判断是否有命名冲突
    SELECT  @OldIsNewLine = IsNewLine, @OldNewLineDate = NewLineDate,@WarehouseCheck = IsWarehouseCheck
    FROM    dbo.Workcenter
    WHERE   WorkcenterId = @I_PKId;
    IF EXISTS ( SELECT  WorkcenterId
                FROM    Workcenter
                WHERE   WorkcenterName = @WorkcenterName AND WorkcenterId != @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'NamingConflicts';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
    END;
	IF @WarehouseCheck = 1 AND @IsWarehouseCheck = 0 AND @I_OrBitUserName <>'CK1001'
	BEGIN
	    SET @I_ReturnMessage = '你没有权限取消仓库发料检查项，请联系仓库主管';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
	END


	--判断是否是新增的记录
    IF NOT EXISTS ( SELECT  WorkcenterId
                    FROM    Workcenter
                    WHERE   WorkcenterId = @I_PKId )
    BEGIN

		--新增
		--执行主表的Insert
        IF ISNULL(@IsNewLine, 0) = 0
        BEGIN
            INSERT  INTO Workcenter ( WorkcenterId, factoryid, Divisionid, WorkcenterName, WorkcenterDescription, SiteId,
                                      Worktime, Overtime, PlanCapacity, IsClosed, IsAllProductFamily, ProductStoreType,
                                      WorkCenterTypeId, CloseClear, CloseCleartime, WorkTimeGroup, WorkModelId,
                                      WorkRhythm, WorkPersonQty, WorkMachineQty, SMTMachinePoint, PMCStaff, PMCManager,
                                      DepositCode, PackMaterialLGORT, MaterielOperator, IsBilateral, IsNewLine, IsIPQCCheck, 
                                      IsWarehouseCheck,QCChecker )
            VALUES  ( @I_PKId, @FactoryId, @Divisionid, @WorkcenterName, @WorkcenterDescription, @SiteId, @Worktime,
                      @Overtime, @PlanCapacity, 0, @IsAllProductFamily, @ProductStoreType, @WorkcenterTypeId, @CloseClear, GETDATE(),
                      @WorkTimeGroup, @WorkModelId, @WorkRhythm, @WorkPersonQty, @WorkMachineQty, @SMTMachinePoint,
                      @PMCStaff, @PMCManager, @DepositCode, @PackMaterialLGORT, @MaterielOperator, @IsBilateral, @IsNewLine, @IsIPQCCheck,
                      @IsWarehouseCheck,@QCChecker );
        END;
        ELSE
        BEGIN
            INSERT  INTO Workcenter ( WorkcenterId, factoryid, Divisionid, WorkcenterName, WorkcenterDescription, SiteId,
                                      Worktime, Overtime, PlanCapacity, IsClosed, IsAllProductFamily, ProductStoreType,
                                      WorkCenterTypeId, CloseClear, CloseCleartime, WorkTimeGroup, WorkModelId,
                                      WorkRhythm, WorkPersonQty, WorkMachineQty, SMTMachinePoint, PMCStaff, PMCManager,
                                      DepositCode, MaterielOperator, IsBilateral, IsNewLine, NewLineDate, IsIPQCCheck,
                                      IsWarehouseCheck,QCChecker )
            VALUES  ( @I_PKId, @FactoryId, @Divisionid, @WorkcenterName, @WorkcenterDescription, @SiteId, @Worktime,
                      @Overtime, @PlanCapacity, 0, @IsAllProductFamily, @ProductStoreType, @WorkcenterTypeId, @CloseClear, GETDATE(),
                      @WorkTimeGroup, @WorkModelId, @WorkRhythm, @WorkPersonQty, @WorkMachineQty, @SMTMachinePoint,
                      @PMCStaff, @PMCManager, @DepositCode, @MaterielOperator, @IsBilateral, @IsNewLine, GETDATE(),
                      @IsIPQCCheck, @IsWarehouseCheck,@QCChecker );
        END;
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

        PRINT @FieldsValueOld;

		--更新
      --  BEGIN TRAN;

        IF ISNULL(@IsNewLine, 0) = 0
        BEGIN
            UPDATE  Workcenter
            SET     WorkcenterName = @WorkcenterName, WorkcenterDescription = @WorkcenterDescription,
                    Divisionid = @Divisionid, SiteId = @SiteId, Worktime = @Worktime, Overtime = @Overtime,
                    PlanCapacity = @PlanCapacity, IsAllProductFamily = @IsAllProductFamily, ProductStoreType =@ProductStoreType,
                    WorkCenterTypeId = @WorkcenterTypeId, ModifyDate = GETDATE(),
                    WorkTimeGroup = ISNULL(@WorkTimeGroup, ''), WorkModelId = ISNULL(@WorkModelId, ''),
                    WorkRhythm = ISNULL(@WorkRhythm, 0), WorkPersonQty = ISNULL(@WorkPersonQty, 0),
                    WorkMachineQty = ISNULL(@WorkMachineQty, 0), SMTMachinePoint = ISNULL(@SMTMachinePoint, 0),
                    PMCStaff = @PMCStaff, PMCManager = @PMCManager, DepositCode = @DepositCode, PackMaterialLGORT = @PackMaterialLGORT,
                    MaterielOperator = @MaterielOperator, IsBilateral = @IsBilateral, IsNewLine = @IsNewLine,
                    IsIPQCCheck = @IsIPQCCheck, IsWarehouseCheck = @IsWarehouseCheck,QCChecker=@QCChecker
            WHERE   WorkcenterId = @I_PKId;
        END;
        ELSE
        BEGIN
            UPDATE  Workcenter
            SET     WorkcenterName = @WorkcenterName, WorkcenterDescription = @WorkcenterDescription,
                    Divisionid = @Divisionid, SiteId = @SiteId, Worktime = @Worktime, Overtime = @Overtime,
                    PlanCapacity = @PlanCapacity, IsAllProductFamily = @IsAllProductFamily, ProductStoreType =@ProductStoreType,
                    WorkCenterTypeId = @WorkcenterTypeId, ModifyDate = GETDATE(),
                    WorkTimeGroup = ISNULL(@WorkTimeGroup, ''), WorkModelId = ISNULL(@WorkModelId, ''),
                    WorkRhythm = ISNULL(@WorkRhythm, 0), WorkPersonQty = ISNULL(@WorkPersonQty, 0),
                    WorkMachineQty = ISNULL(@WorkMachineQty, 0), SMTMachinePoint = ISNULL(@SMTMachinePoint, 0),
                    PMCStaff = @PMCStaff, PMCManager = @PMCManager, IsBilateral = @IsBilateral,
                    DepositCode = @DepositCode, MaterielOperator = @MaterielOperator, IsNewLine = @IsNewLine,
                    NewLineDate = CASE WHEN @OldIsNewLine = 0 THEN GETDATE()
                                       ELSE @OldNewLineDate
                                  END, IsIPQCCheck = @IsIPQCCheck, IsWarehouseCheck = @IsWarehouseCheck,QCChecker=@QCChecker
            WHERE   WorkcenterId = @I_PKId;
        END; 

        --IF ISNULL(@CloseClear, 0) = 1
        --BEGIN
        --    UPDATE  dbo.ToolClear
        --    SET     ClearScanTime = GETDATE(), IsActive = 1
        --    WHERE   WorkcenterId = @I_PKId; --AND IsActive = 0 --AND ClearScanTime IS NOT NULL
        --END;
        --ELSE
        --BEGIN
        --    UPDATE  dbo.ToolClear
        --    SET     ClearScanTime = GETDATE() - 1, IsActive = 0
        --    WHERE   WorkcenterId = @I_PKId; --AND IsActive = 0 --AND ClearScanTime IS NOT NULL
        --END;

        SET @ModifyType = 'Update';

		--获更新后的记录,并进行比较
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueNew OUTPUT;

        PRINT @FieldsValueNew;

        EXEC SysGetTableFieldsCompare
            @FieldsValueOld ,
            @FieldsValueNew ,
            @FieldsChanged OUTPUT;

    END;

	--最后将所做的修改写入修改历史中
    PRINT @FieldsChanged;
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;


    RETURN 0;
END;




























