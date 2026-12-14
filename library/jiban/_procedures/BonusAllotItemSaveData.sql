
-- =============================================
-- Author:		<1002033>
-- Create date: <03 26 2020  2:13PM>
-- Description:	为BonusAllotItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BonusAllotItemSaveData]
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
    @WorkCenterName NVARCHAR(50) = '' ,
    @PersonNumber VARCHAR(30) = '' ,
    @WorkingGroup NVARCHAR(50) = '' ,
    @Bonusallotid NVARCHAR(50) = '' ,
    @ReplacePersonNumber VARCHAR(30) = ''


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
    SET @ModifyObject = 'BonusAllotItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

    DECLARE @WorkingGroup1 NVARCHAR(50)= ''; -- 定义一个参考数
    DECLARE @DepartmentName1 NVARCHAR(50)= '';
    DECLARE @WorkshopName VARCHAR(20)= '';

	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    IF ISNULL(@PersonNumber, '') = ''
	--如果输入号码为空的话
    BEGIN		
        SET @I_ExceptionFieldName = 'PersonNumbe';
        SET @I_ReturnMessage = 'ServerMessage:请输入员工号码!';
        RETURN -1;
    END;
	

    IF NOT EXISTS ( SELECT  1
                    FROM    PersonInfo
                    WHERE   @PersonNumber = PersonNumber AND IsActivity = 1 )
    BEGIN
        SET @I_ReturnMessage = '输入员工号码有误，请重新输入！';
        SET @I_ExceptionFieldName = 'PersonNumber';

        RETURN -1;
    END;

    IF ISNULL(@ReplacePersonNumber, '') <> ''
    BEGIN
        IF NOT EXISTS ( SELECT  1
                        FROM    PersonInfo
                        WHERE   @ReplacePersonNumber = PersonNumber AND IsActivity = 1 )
        BEGIN
            SET @I_ReturnMessage = '输入代替员工号码有误，请重新输入！';
            SET @I_ExceptionFieldName = 'ReplacePersonNumber';
            RETURN -1;
        END;
    END;
    IF NOT EXISTS ( SELECT  1
                    FROM    Workcenter
                    WHERE   @WorkCenterName = Workcenter.WorkcenterName )
    BEGIN
        SET @I_ReturnMessage = '输入线别有误，请重新输入！';
        SET @I_ExceptionFieldName = 'WorkCenterName';
        RETURN -1;
    END;


    
    SELECT  @WorkshopName = a.WorkshopName
    FROM    dbo.Bonusallot a
    WHERE   a.Bonusallotid = @I_ParentPKId;

    IF ISNULL(@WorkshopName, '') = 'DIP' AND LEFT(ISNULL(@WorkCenterName, ''), 1) <> 'D'
    BEGIN       
        SET @I_ReturnMessage = '线别与选择的车间不对应！';
        SET @I_ExceptionFieldName = 'WorkCenterName';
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

    IF NOT EXISTS ( SELECT  BonusAllotItemid
                    FROM    BonusAllotItem
                    WHERE   BonusAllotItemid = @I_PKId )
    BEGIN
        INSERT  INTO BonusAllotItem ( WorkCenterName, BonusAllotItemid, PersonNumber, WorkingTime, Bonusallotid,
                                      ReplacePersonNumber )
        VALUES  ( @WorkCenterName, @I_PKId, @PersonNumber, CASE WHEN @WorkingGroup = 'DIP白班' THEN 'DIPD'
                                                                WHEN @WorkingGroup = 'DIP夜班' THEN 'DIPN'
                                                                WHEN @WorkingGroup = 'DIP长白班' THEN 'DIP'
                                                                WHEN @WorkingGroup = 'SMT白班' THEN 'SMTD'
                                                                WHEN @WorkingGroup = 'SMT夜班' THEN 'SMTN'
                                                                WHEN @WorkingGroup = 'AI白班' THEN 'AID'
                                                                WHEN @WorkingGroup = 'AI夜班' THEN 'AIN'
                                                                WHEN @WorkingGroup = 'TV三楼' THEN 'TV3F'
                                                                WHEN @WorkingGroup = 'TV四楼' THEN 'TV4F'
                                                                WHEN @WorkingGroup = 'TV五楼' THEN 'TV5F'
                                                                WHEN @WorkingGroup = 'TV白夜班' THEN 'TVD'
                                                           END, @I_ParentPKId, @ReplacePersonNumber );

        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
			--获取刚刚插入的记录
        --EXEC SysGetTableFieldsCombine
        --    @ModifyObject ,
        --    @I_PKId ,
        --    @FieldsChanged OUTPUT;

    END;
    ELSE
    BEGIN
			--获更新前的记录
        --EXEC SysGetTableFieldsCombine
        --    @ModifyObject ,
        --    @I_PKId ,
        --    @FieldsValueOld OUTPUT;

        UPDATE  BonusAllotItem
        SET     WorkCenterName = @WorkCenterName, PersonNumber = @PersonNumber,
                WorkingTime = ( CASE WHEN @WorkingGroup = 'DIP白班' THEN 'DIPD'
                                     WHEN @WorkingGroup = 'DIP夜班' THEN 'DIPN'
                                     WHEN @WorkingGroup = 'DIP长白班' THEN 'DIP'
                                     WHEN @WorkingGroup = 'SMT白班' THEN 'SMTD'
                                     WHEN @WorkingGroup = 'SMT夜班' THEN 'SMTN'
                                     WHEN @WorkingGroup = 'AI白班' THEN 'AID'
                                     WHEN @WorkingGroup = 'AI夜班' THEN 'AIN'
                                     WHEN @WorkingGroup = 'TV三楼' THEN 'TV3F'
                                     WHEN @WorkingGroup = 'TV四楼' THEN 'TV4F'
                                     WHEN @WorkingGroup = 'TV五楼' THEN 'TV5F'
                                     WHEN @WorkingGroup = 'TV白夜班' THEN 'TVD'
                                END ), ReplacePersonNumber = @ReplacePersonNumber
        WHERE   BonusAllotItemid = @I_PKId;

        SET @ModifyType = 'Update';
			--获更新后的记录,并进行比较
        --EXEC SysGetTableFieldsCombine
        --    @ModifyObject ,
        --    @I_PKId ,
        --    @FieldsValueNew OUTPUT;
        --EXEC SysGetTableFieldsCompare
        --    @FieldsValueOld ,
        --    @FieldsValueNew ,
        --    @FieldsChanged OUTPUT;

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







