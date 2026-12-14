
-- =============================================
-- Author:		<1001942>
-- Create date: <03 16 2020  9:32AM>
-- Description:	为DIPCapacity创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPCapacityTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView


	----------------------------------------raoym 2023-09-27-----------------------------------
	--自动添加料号信息--
	SELECT  b.ProductId,b.prdname INTO #tmpProduct FROM dbo.DIPCapacity a
	RIGHT JOIN (
	SELECT * FROM product WHERE prdname LIKE '511%' AND SUBSTRING(prdname,LEN(prdname)-2,1)='M'
	UNION
	SELECT * FROM product WHERE prdname LIKE '513%' AND SUBSTRING(prdname,LEN(prdname)-2,1)='M'
	UNION
	SELECT * FROM product WHERE prdname LIKE '514%' AND SUBSTRING(prdname,LEN(prdname)-2,1)='M'
	UNION
	SELECT * FROM product WHERE prdname LIKE '515%' AND SUBSTRING(prdname,LEN(prdname)-2,1)='M'
	UNION
	SELECT * FROM product WHERE prdname LIKE '534%' AND SUBSTRING(prdname,LEN(prdname)-2,1)='M'
	)b ON b.ProductId=a.ProductId
	WHERE a.ProductId IS NULL

	DECLARE @tProductId CHAR(12) ='';
	DECLARE @tprdname NVARCHAR(50)='';

	IF EXISTS(SELECT 1 FROM #tmpProduct)
	BEGIN
				DECLARE  cusor1 CURSOR FOR
			   SELECT ProductId,prdname FROM  #tmpProduct    
			OPEN cusor1
					FETCH NEXT FROM cusor1 INTO @tProductId,@tprdname
                                       
			WHILE @@FETCH_STATUS =0
			BEGIN
					DECLARE @PKID CHAR(12);
					EXEC dbo.SysGetObjectPKId @ObjectId = '',      -- char(12)
											  @ObjectName = N'DIPCapacity',   -- nvarchar(100)
											  @PKID = @PKID OUTPUT -- char(12)
			

				  INSERT INTO dbo.DIPCapacity
				  (
					  DIPCapacityId,
					  ProductId,
					  ProductName,
					  WifiCapacity,
					  FunctionalCapacity,
					  GammaCapacity,
					  KeyCapacity,
					  Test5Capacity,
					  Test6Capacity,
					  WifiRightCapacity,
					  TestGroup,
					  ModifyUserId,
					  ModifyDate,
					  CreateUserId,
					  CreateDate,
					  HighVol,
					  BurnTest,
					  PointUpgrade,
					  HighVolForJX,
					  PointUpgradeForJX,
					  TVAutoMateTest,
					  TVHandAllFunctionTest,
					  highPressureTest,
					  TVHandWiting,
					  powerAutomationTest,
					  powerAgingTest,
					  ponWiting,
					  AVPowerOnTest,
					  AVAllFunctionTest,
					  AVUpgradationTest,
					  WIFICalibration,
					  WIFITest
				  )
				  VALUES
				  (  @PKID,        -- DIPCapacityId - char(12)
					  @tProductId,        -- ProductId - char(12)
					  @tprdname,       -- ProductName - nvarchar(50)
					  0,         -- WifiCapacity - int
					  0,         -- FunctionalCapacity - int
					  0,         -- GammaCapacity - int
					  0,         -- KeyCapacity - int
					  0,         -- Test5Capacity - int
					  0,         -- Test6Capacity - int
					  0,         -- WifiRightCapacity - int
					  '',        -- TestGroup - varchar(30)
					  '',        -- ModifyUserId - char(12)
					  GETDATE(), -- ModifyDate - datetime
					  '',        -- CreateUserId - char(12)
					  GETDATE(), -- CreateDate - datetime
					  0,         -- HighVol - int
					  0,         -- BurnTest - int
					  0,         -- PointUpgrade - int
					  0,         -- HighVolForJX - int
					  0,         -- PointUpgradeForJX - int
					  0,         -- TVAutoMateTest - int
					  0,         -- TVHandAllFunctionTest - int
					  0,         -- highPressureTest - int
					  0,         -- TVHandWiting - int
					  0,         -- powerAutomationTest - int
					  0,         -- powerAgingTest - int
					  0,         -- ponWiting - int
					  0,         -- AVPowerOnTest - int
					  0,         -- AVAllFunctionTest - int
					  0,         -- AVUpgradationTest - int
					  0,         -- WIFICalibration - int
					  0          -- WIFITest - int
					  )
		                              
					 FETCH NEXT FROM cusor1 INTO @tProductId,@tprdname
			END

			--释放游标
			CLOSE cusor1
			DEALLOCATE cusor1
	END
    

	-------------------------------------------------------------------------------------------

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     DIPCapacityId,
				 a.ProductName
				 
			FROM        DIPCapacity a
			where DIPCapacityId=@I_PKId 

			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.DIPCapacity INNER JOIN
			--			dbo.WorkflowStep ON dbo.DIPCapacity.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.DIPCapacity.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.DIPCapacity INNER JOIN
			--			  dbo.WorkflowStep ON dbo.DIPCapacity.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.DIPCapacity.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT     DIPCapacityId,
				 a.ProductName
				
			FROM        DIPCapacity a

			return 0
END



