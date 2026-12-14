
-- =============================================
-- Author:		<Orbit andraw>
-- Create date: <2016.08.12>
-- Description:	为OrderFieldSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingAVTreeView]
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
	--取消翻页的显示
	--SET @I_ReturnMessage = @I_FiltCondition
	--SELECT @I_FiltCondition,@I_Parameter
	--RETURN 0

	if ltrim(@I_FiltCondition)=''
	begin
				if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
				begin
					SELECT    
						OFS.OrderFieldSettingId,  
						OFS.OrderName,           
						OFS.ModelSettingId,
						OFS.ProductName,
						MDS.ModelName,
					    OFS.MOName, 
						OFS.WorkflowStatus 
					FROM        OrderFieldSetting OFS
					INNER JOIN DBO.ModelSetting MDS ON OFS.ModelSettingId=MDS.ModelSettingId
					INNER JOIN DBO.SysUser SU ON OFS.CreateUserId=SU.UserId
					--LEFT JOIN MO on MO.MOId=OFS.MOId
					--LEFT JOIN Product PT ON PT.ProductId=MO.ProductId
					--LEFT JOIN Productroot PR on PR.DefaultProductId=PT.ProductId
					where OFS.OrderFieldSettingId=@I_PKId and OFS.OrderType='AV'
					ORDER BY OFS.CreateDate desc

					return 0
				end


				if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
				begin
					set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
				    if exists(select 1 from dbo.OrderFieldSetting where OrderFieldSetting.IsHdden=1 and OrderType='AV')
					begin
					      SELECT   COUNT(OrderFieldSetting.OrderFieldSettingId) AS OrderFieldSettingId
							FROM      dbo.OrderFieldSetting 
							INNER JOIN dbo.WorkflowStep ON dbo.OrderFieldSetting.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId 
							INNER JOIN dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
							WHERE  dbo.Spec_User.UserId = @I_OrBitUserId and dbo.OrderFieldSetting.WorkflowStepId =@I_Parameter  and OrderFieldSetting.OrderType='AV'and OrderFieldSetting.IsClose=0   			

							return 0

					end
					else
					begin
					        SELECT   COUNT(OrderFieldSetting.OrderFieldSettingId) AS OrderFieldSettingId
							FROM      dbo.OrderFieldSetting 
							INNER JOIN dbo.WorkflowStep ON dbo.OrderFieldSetting.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId 
							INNER JOIN dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
							WHERE  dbo.Spec_User.UserId = @I_OrBitUserId and dbo.OrderFieldSetting.WorkflowStepId =@I_Parameter  and OrderFieldSetting.OrderType='AV'				

							return 0

					end
			
				end
			
				if ltrim(@I_Parameter)<>''  
				begin
				     if exists(select 1 from dbo.OrderFieldSetting where OrderFieldSetting.IsHdden=1 and OrderType='AV')
					 begin
							SELECT 
								OrderFieldSetting.OrderFieldSettingId,
								OrderFieldSetting.OrderName,
								OrderFieldSetting.ProductName,
								MDS.ModelName,
								OrderFieldSetting.MOName,            
								OrderFieldSetting.ModelSettingId
								--OrderFieldSetting.WorkflowStatus 
							FROM     dbo.OrderFieldSetting 
							INNER JOIN DBO.ModelSetting MDS ON OrderFieldSetting.ModelSettingId=MDS.ModelSettingId
							INNER JOIN DBO.SysUser SU ON OrderFieldSetting.CreateUserId=SU.UserId
							--LEFT JOIN MO on MO.MOId=OrderFieldSetting.MOId
							--LEFT JOIN Product PT ON PT.ProductId=MO.ProductId
							--LEFT JOIN Productroot PR on PR.DefaultProductId=PT.ProductId
							INNER JOIN  dbo.WorkflowStep ON dbo.OrderFieldSetting.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId
							INNER JOIN dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
							WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.OrderFieldSetting.WorkflowStepId =@I_Parameter and OrderFieldSetting.OrderType='AV'	 
									   and OrderFieldSetting.IsClose=0   
							ORDER BY dbo.OrderFieldSetting.CreateDate desc
				 
							return 0	

	　　　			end
					else
					begin
							SELECT 
								OrderFieldSetting.OrderFieldSettingId,
								OrderFieldSetting.OrderName,
								OrderFieldSetting.ProductName,
								MDS.ModelName,
								OrderFieldSetting.MOName,            
								OrderFieldSetting.ModelSettingId
								--OrderFieldSetting.WorkflowStatus 
							FROM     dbo.OrderFieldSetting 
							INNER JOIN DBO.ModelSetting MDS ON OrderFieldSetting.ModelSettingId=MDS.ModelSettingId
							INNER JOIN DBO.SysUser SU ON OrderFieldSetting.CreateUserId=SU.UserId
							--LEFT JOIN MO on MO.MOId=OrderFieldSetting.MOId
							--LEFT JOIN Product PT ON PT.ProductId=MO.ProductId
							--LEFT JOIN Productroot PR on PR.DefaultProductId=PT.ProductId
							INNER JOIN  dbo.WorkflowStep ON dbo.OrderFieldSetting.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId
							INNER JOIN dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
							WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.OrderFieldSetting.WorkflowStepId =@I_Parameter and OrderFieldSetting.OrderType='AV'	
								
							ORDER BY dbo.OrderFieldSetting.CreateDate desc
							return 0

				　　　	end

				end 


					SELECT    
					OFS.OrderFieldSettingId,  
					OFS.OrderName,
					OFS.ProductName,
					MDS.ModelName,
					OFS.MOName,
					OFS.ModelSettingId,
					OFS.WorkflowStatus
				FROM        OrderFieldSetting OFS
				INNER JOIN DBO.ModelSetting MDS ON OFS.ModelSettingId=MDS.ModelSettingId
				--LEFT JOIN MO on MO.MOId=OFS.MOId
				--LEFT JOIN Product PT ON PT.ProductId=MO.ProductId
				--LEFT JOIN Productroot PR on PR.DefaultProductId=PT.ProductId
				where OFS.OrderType='AV'
				order by OFS.CreateDate desc
				 return 0
		
		
	  end
	 

END
