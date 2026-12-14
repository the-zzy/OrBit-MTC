
-- =============================================
-- Author:		<1001942>
-- Create date: <03 16 2020  9:32AM>
-- Description:	为DIPCapacity创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPCapacitySaveData]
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
    @ProductName NVARCHAR(50) = '' ,
    @WifiCapacity INT = 0 ,
    @FunctionalCapacity INT = 0 ,
    @GammaCapacity INT = 0 ,
    @KeyCapacity INT = 0 ,
    @WifiRightCapacity INT = 0 ,
    @Test5Capacity INT = 0 ,
    @Test6Capacity INT = 0 ,
    @TestGroup VARCHAR(30) = '' ,
    @ModifyUserId CHAR(12) = '' ,
    @ModifyDate DATETIME = NULL ,
    @CreateUserId CHAR(12) = '' ,
    @CreateDate DATETIME = NULL ,
    @HighVol INT = 0 ,
    @BurnTest INT = 0 ,
    @PointUpgrade INT = 0 ,
    @HighVolForJX INT = 0,
    @PointUpgradeForJX INT = 0,
	@TVAutoMateTest  int =0,
	@TVHandAllFunctionTest  int =0,
	@highPressureTest  int =0,
	@TVHandWiting  int =0,
	@powerAutomationTest  int =0,
	@powerAgingTest  int =0,
	@ponWiting  int =0,
	@AVPowerOnTest  int =0,
	@AVAllFunctionTest  int =0,
	@AVUpgradationTest  int =0,
	@WIFICalibration  int =0,
	@WIFITest  int =0,
	@handFunctionTest int =0,
	@pointUpgradeTest int =0,
	@crystalDisplayHighTest int=0,
	@crystalDisplayUpgradeTest int =0,
	@preburningTest int =0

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
    SET @ModifyObject = 'DIPCapacity';   --这里必须要是当前操作的表名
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

    IF NOT EXISTS ( SELECT  DIPCapacityId
                    FROM    DIPCapacity
                    WHERE   DIPCapacityId = @I_PKId )
    BEGIN
		IF EXISTS(SELECT 1 FROM DIPCapacity WHERE ProductName=@ProductName)
		BEGIN  
			SET @I_ReturnMessage = 'ServerMessage:已存在'+@ProductName+',不允许重复新增';
			RETURN -1;
		END
         
        INSERT  INTO DIPCapacity ( DIPCapacityId, ProductId, ProductName, WifiCapacity, FunctionalCapacity,
                                   GammaCapacity, KeyCapacity, WifiRightCapacity, Test5Capacity, Test6Capacity,
                                   TestGroup, HighVol, BurnTest, PointUpgrade, HighVolForJX, PointUpgradeForJX, ModifyUserId, ModifyDate, CreateUserId,
                                   CreateDate, TVAutoMateTest,TVHandAllFunctionTest,highPressureTest,TVHandWiting,powerAutomationTest,powerAgingTest,
								   ponWiting,AVPowerOnTest,AVAllFunctionTest,AVUpgradationTest,WIFICalibration,WIFITest,handFunctionTest,
								   pointUpgradeTest,crystalDisplayHighTest,crystalDisplayUpgradeTest,preburningTest )
        VALUES  ( @I_PKId, @ProductId, @ProductName, @WifiCapacity, @FunctionalCapacity, @GammaCapacity, @KeyCapacity,
                  @WifiRightCapacity, @Test5Capacity, @Test6Capacity, @TestGroup, @HighVol, @BurnTest, @PointUpgrade,
                  @HighVolForJX, @PointUpgradeForJX, @ModifyUserId, @ModifyDate, @I_OrBitUserId, GETDATE(), @TVAutoMateTest,
				 @TVHandAllFunctionTest,@highPressureTest,@TVHandWiting,@powerAutomationTest,@powerAgingTest,@ponWiting,@AVPowerOnTest,
				 @AVAllFunctionTest,@AVUpgradationTest,@WIFICalibration,@WIFITest, @handFunctionTest,@pointUpgradeTest,@crystalDisplayHighTest,@crystalDisplayUpgradeTest,
				 @preburningTest );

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

		IF EXISTS(SELECT 1 FROM DIPCapacity WHERE ProductName=@ProductName AND DIPCapacityId <>@I_PKId)
		BEGIN  
			SET @I_ReturnMessage = 'ServerMessage:已存在'+@ProductName+',不允许修改为两笔以上的相同料号';
			RETURN -1;
		END

			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  DIPCapacity
        SET     ProductId = @ProductId, ProductName = @ProductName, WifiCapacity = @WifiCapacity,
                FunctionalCapacity = @FunctionalCapacity, GammaCapacity = @GammaCapacity, KeyCapacity = @KeyCapacity,
                WifiRightCapacity = @WifiRightCapacity, Test5Capacity = @Test5Capacity, Test6Capacity = @Test6Capacity,
                TestGroup = @TestGroup, HighVol = @HighVol, BurnTest = @BurnTest, PointUpgrade = @PointUpgrade,
                HighVolForJX = @HighVolForJX, PointUpgradeForJX = @PointUpgradeForJX,
                ModifyUserId = @I_OrBitUserId, ModifyDate = GETDATE(), CreateUserId = @I_OrBitUserId,
                CreateDate = GETDATE(),TVAutoMateTest = @TVAutoMateTest,TVHandAllFunctionTest = @TVHandAllFunctionTest,
				highPressureTest = @highPressureTest,TVHandWiting = @TVHandWiting,powerAutomationTest = @powerAutomationTest,
				powerAgingTest = @powerAgingTest,ponWiting = @ponWiting,AVPowerOnTest = @AVPowerOnTest,
				AVAllFunctionTest = @AVAllFunctionTest,AVUpgradationTest = @AVUpgradationTest,WIFICalibration = @WIFICalibration,
				WIFITest = @WIFITest,handFunctionTest = @handFunctionTest,pointUpgradeTest = @pointUpgradeTest,crystalDisplayHighTest = @crystalDisplayHighTest,
				crystalDisplayUpgradeTest = @crystalDisplayUpgradeTest,preburningTest = @preburningTest
        WHERE   DIPCapacityId = @I_PKId;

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


