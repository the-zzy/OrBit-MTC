
-- =============================================
-- Author:		<1001714>
-- Create date: <09 28 2018  9:57AM>
-- Description:	为ExceptionTimeSet创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ExceptionTimeSetSaveData]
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
    @ExceptionDesc NVARCHAR(100) = '' ,
    @WorkcenterName VARCHAR(20) = '' ,
    @ExceptionDate DATETIME = NULL ,
    @SOName VARCHAR(30) = '' ,
    @ExceptionStartTime VARCHAR(20) = '' ,
    @MOName VARCHAR(30) = '' ,
    @ExceptionEndTime VARCHAR(20) = '' ,
    @ExceptionType CHAR(1) = '' ,
    @Operator VARCHAR(20) = '' ,
    @CheckDate DATETIME = NULL ,
    @CheckUser VARCHAR(20) = '' ,
    @CheckFlag BIT = 0 ,
    @ApplyPersonId VARCHAR(20) = '' ,
    @BatchQty INT = 0 ,
    @CustName NVARCHAR(50) = '' ,
    @ExceptionSort NVARCHAR(20) = '' ,
    @ExceptionTimes NVARCHAR(20) = '' ,
    @LineStaffQty INT = 0 ,
    @StaffArrange NVARCHAR(100) = '' ,
    @ApplyPerson NVARCHAR(20) = '' ,
    @RemindMsg NVARCHAR(500) = '' ,
    @CreateDate DATETIME = '' ,
    @MoveDept NVARCHAR(20) = '' ,
    @MoveUser NVARCHAR(20) = '' ,
    @DutyDept NVARCHAR(20) = '' ,
    @DutyUser NVARCHAR(20) = '' ,
    @MoveDeptId NVARCHAR(20) = '' ,
    @MoveUserId NVARCHAR(20) = '' ,
    @DutyDeptId NVARCHAR(20) = '' ,
    @DutyUserId NVARCHAR(20) = '',
	@isoffduty INT=0,
	@OffDutyReason NVARCHAR(100)='',
	@IsPayBonus BIT = 0,
	@SJCheckDate DATETIME='',
	@SJCheckFlag BIT =0,
	@SJCheckUser CHAR(12)='',
	@SJRemark NVARCHAR(200) = ''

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
    DECLARE @SendMsg NVARCHAR(MAX)= '';
    DECLARE @stat INT = 99;
    DECLARE @Flat NVARCHAR(10) = '';

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'ExceptionTimeSet';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

	--IF @I_OrBitUserName NOT IN('1001886','MES001','GC3032')
	--BEGIN
 --     	set @I_ReturnMessage='你无权增加记录'
	--	return -1
	--end

	-- 只有账号CB1001才能勾选是否发放奖金按钮  2021.03.09
	IF @I_OrBitUserName <> 'CB1001'
		SET @IsPayBonus = 0
	-- 异常类型不是人员放假7 返工作业8 无法勾选是否发放奖金 2021.03.09
	IF @ExceptionType NOT IN ('7','8')
		SET @IsPayBonus = 0
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    IF NOT EXISTS ( SELECT  *
                    FROM    dbo.SO a
                    LEFT JOIN dbo.MO b ON b.SOName = a.SOName
                    WHERE   a.SOName = @SOName AND b.MOName = '00' + @MOName ) AND ISNULL(@MOName, '') <> ''
    BEGIN
        SET @I_ReturnMessage = '订单下没有此工单号';
        RETURN -1;
    END; 

    IF EXISTS ( SELECT  *
                FROM    dbo.ExceptionTimeSet
                WHERE   ExceptionTimeSetId = @I_PKId AND CheckFlag = 1 )
    BEGIN
        SET @I_ReturnMessage = '该单已经审核，不能修改！';
        RETURN -1;
    END; 

    IF DATEDIFF(DAY, @ExceptionDate, GETDATE()) <> 0
    BEGIN 
        SET @I_ReturnMessage = '只能录入当天的异常！';
        RETURN -1;
    END; 

    IF DATEDIFF(MINUTE, @ExceptionStartTime, ISNULL(@ExceptionEndTime, '')) < 0 AND ISNULL(@ExceptionEndTime, '') <> ''
    BEGIN 
        SET @I_ReturnMessage = '结束时间必须大于开始时间！';
        RETURN -1;
    END; 

    SET @Operator = @I_OrBitUserId;
	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end	

    IF NOT EXISTS ( SELECT  ExceptionTimeSetId
                    FROM    ExceptionTimeSet
                    WHERE   ExceptionTimeSetId = @I_PKId )
    BEGIN
        INSERT  INTO ExceptionTimeSet ( ExceptionDesc, WorkcenterName, ExceptionDate, ExceptionTimeSetId, SOName,
                                        ExceptionStartTime, MOName, ExceptionType, ExceptionEndTime, ApplyPersonId,
                                        BatchQty, CustName, ExceptionSort, LineStaffQty, ExceptionTimes, StaffArrange,
                                        Operator, CreateDate, IsPayBonus)
        VALUES  ( @ExceptionDesc, @WorkcenterName, @ExceptionDate, @I_PKId, @SOName, @ExceptionStartTime, @MOName,
                  @ExceptionType, @ExceptionEndTime, @ApplyPersonId, @BatchQty, @CustName, @ExceptionSort, @LineStaffQty,
                  @ExceptionTimes, @StaffArrange, @Operator, GETDATE(),@IsPayBonus);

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

        UPDATE  ExceptionTimeSet
        SET     ExceptionDesc = @ExceptionDesc, WorkcenterName = @WorkcenterName, ExceptionDate = @ExceptionDate,
                SOName = @SOName, ExceptionStartTime = @ExceptionStartTime, MOName = @MOName,
                ExceptionType = @ExceptionType, ExceptionEndTime = @ExceptionEndTime, Operator = @Operator,
                ApplyPersonId = @ApplyPersonId, BatchQty = @BatchQty, CustName = @CustName,
                ExceptionSort = @ExceptionSort, LineStaffQty = @LineStaffQty, ExceptionTimes = @ExceptionTimes,
                StaffArrange = @StaffArrange,IsPayBonus = @IsPayBonus
        WHERE   ExceptionTimeSetId = @I_PKId;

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

    --- add by 2018.11.22 增加微信提醒
    SELECT  @Flat = LTRIM(RTRIM(WorkcenterName)),
            @SendMsg = '异常提报：' + WorkcenterName + '  自 ' + ExceptionStartTime + ' 至 ' + ExceptionEndTime + ' 发生 ' + ExceptionDesc + '【待审】'
    FROM    ExceptionTimeSet
    WHERE   ExceptionTimeSetId = @I_PKId;
	
    IF LEFT(@Flat, 1) IN ('Z','M')
    BEGIN
        EXEC @stat= SendMsgToOADoMethod
            @I_ReturnMessage = @I_ReturnMessage ,
            @SendMsg = @SendMsg ,
            @UserName = '1000372';
        IF ISNULL(@stat, 99) = 0
            UPDATE  ExceptionTimeSet
            SET     RemindMsg = '提醒信息推送成功！'
            WHERE   ExceptionTimeSetId = @I_PKId;
        ELSE
            UPDATE  ExceptionTimeSet
            SET     RemindMsg = '提醒信息推送失败，请重新点一次保存！'
            WHERE   ExceptionTimeSetId = @I_PKId;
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

























