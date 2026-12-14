
-- =============================================
-- Author:		<benson>
-- Create date: <06 22 2016  2:03PM>
-- Description:	为Model_CollectSetting创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Model_CollectSettingTreeView]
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

	if @I_ParentPKId<>''
	begin
		SELECT 
			TA.Model_CollectSettingId,
			TA.Sequence,
			SpecificationRoot.SpecificationName,
			CollectItem.CollectItemName,
			TA.IsEqual,
			TA.IsSole,
		CAST(CASE (select top 1 COUNT(Model_CollectSettingCheckId) from Model_CollectSettingCheck 
			where Model_CollectSettingId=TA.Model_CollectSettingId) when 0 then 0 else 1 end as bit) as IsSetting,
			TA.ModifyDate
		FROM   Model_CollectSetting TA
		inner join CollectItem on CollectItem.CollectItemId=TA.CollectItemId
		inner join Specification on Specification.SpecificationId=TA.SpecificationId
		inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
		where TA.ProductModelId=@I_ParentPKId
		order by TA.SpecificationId,CAST(TA.Sequence as int)

		return 0
	end

	if @I_PKId<>''
	begin
		SELECT 
			TA.Model_CollectSettingId,
			TA.Sequence,
			SpecificationRoot.SpecificationName,
			CollectItem.CollectItemName,
			TA.IsEqual,
			TA.IsSole,
		CAST(CASE (select top 1 COUNT(Model_CollectSettingCheckId) from Model_CollectSettingCheck 
			where Model_CollectSettingId=TA.Model_CollectSettingId) when 0 then 0 else 1 end as bit) as IsSetting,
			TA.ModifyDate
		FROM   Model_CollectSetting TA
		inner join CollectItem on CollectItem.CollectItemId=TA.CollectItemId
		inner join Specification on Specification.SpecificationId=TA.SpecificationId
		inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
		where TA.Model_CollectSettingId=@I_PKId
		order by TA.SpecificationId,CAST(TA.Sequence as int)

		return 0
	end

	SELECT 
		TA.Model_CollectSettingId,
		TA.Sequence,
		SpecificationRoot.SpecificationName,
		CollectItem.CollectItemName,
			TA.IsEqual,
			TA.IsSole,
		CAST(CASE (select top 1 COUNT(Model_CollectSettingCheckId) from Model_CollectSettingCheck 
			where Model_CollectSettingId=TA.Model_CollectSettingId) when 0 then 0 else 1 end as bit) as IsSetting,
		TA.ModifyDate
	FROM   Model_CollectSetting TA
	inner join CollectItem on CollectItem.CollectItemId=TA.CollectItemId
	inner join Specification on Specification.SpecificationId=TA.SpecificationId
	inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	order by TA.SpecificationId,CAST(TA.Sequence as int)

	return 0
END