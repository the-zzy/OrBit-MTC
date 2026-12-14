
-- =============================================
-- Author:		<gc3033>
-- Create date: <03  2 2018  9:21AM>
-- Description:	为PretreatmentRework创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PretreatmentReworkRejects2TreeView]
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


	
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.PretreatmentRework INNER JOIN
			--			dbo.WorkflowStep ON dbo.PretreatmentRework.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PretreatmentRework.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.PretreatmentRework INNER JOIN
			--			  dbo.WorkflowStep ON dbo.PretreatmentRework.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PretreatmentRework.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
	if @I_ParentPKId<>''
	begin
							--向前台返回所有的数据时执行
			declare @OrderName nvarchar(50)=''
			declare @SOName nvarchar(50)=''
			create table #Temp(
				LotId char(12),
				PalletSN nvarchar(50),
				BoxSN nvarchar(50),
				LotSN nvarchar(50),
				OQCOrderName nvarchar(50),
				Sources char(1)
			)
			create table #Pallet
			(
				LotId char(12),
				LotSN nvarchar(50),
				BoxSN nvarchar(50),
				PalletSN nvarchar(50)
			)
			create table #PretreatmentReworkItem
			(
				LotId char(12),
				PRName nvarchar(50)
			)
			declare @OQCOrderRejects table(
			  OQCOrderTVId char(12)
			)
			declare @CustomerInspection table(
				CustomerInspectionId char(12)
			)
			declare @Lot table(
				LotId char(12)
			)

			select @OrderName=OrderName,@SOName=SOName from PretreatmentRework where PretreatmentReworkId=@I_ParentPKId

			insert into @Lot(LotId)
			select lotid from Lot where OrderName=@OrderName and LotStatus='1'
			insert into #Pallet(LotId,LotSN,BoxSN,PalletSN)
			select a.lotid,b.LotSN,c.BoxSN,c.PalletSN from @Lot a
			inner join ShipBox b on a.LotId=b.LotId and b.IsCancel=0
			inner join ShipPallet c on b.BoxSN=c.BoxSN and c.IsCancel=0

			--OQC
			insert into @OQCOrderRejects(OQCOrderTVId)
			select OQCOrderTVId from OQCOrderTV where OrderName=@OrderName and AffirmResult='2' and IsCancel=0
			

			insert into #Temp
			select c.LotId,b.PalletSN,c.BoxSN,c.LotSN,a.OQCOrderTVId as OQCOrderName,'1' 
			from @OQCOrderRejects a
			inner join OQCOrderTVItem b on a.OQCOrderTVId=b.OQCOrderTVId and b.IsCancel=0
			inner join #Pallet c on b.PalletSN=c.PalletSN
			LEFT JOIN #temp e ON e.lotid = c.lotid 
			where e.lotid IS null
			--客验
			insert into @CustomerInspection(CustomerInspectionId)
			select CustomerInspectionId from CustomerInspection where SOName=@SOName

			insert into #Temp
			select c.LotId,c.PalletSN,c.BoxSN,c.LotSN,'','2'
			 from @CustomerInspection a
			inner join CustomerInspectionItem b on a.CustomerInspectionId=b.CustomerInspectionId --and b.JudgementResult='2'
			inner join #Pallet c on b.PalletSN=c.PalletSN
			LEFT JOIN #temp e ON e.lotid = c.lotid 
			where e.lotid IS null
			
			--已添加预返工
			insert into #PretreatmentReworkItem(LotId,PRName)
			select LotId,a.PRName from PretreatmentRework a
			inner join PretreatmentReworkItem b on a.PretreatmentReworkId=b.PretreatmentReworkId and b.IsCancel=0
			where a.OrderName=@OrderName and b.IsCancel=0

			select DISTINCT a.LotId,a.PalletSN,a.BoxSN,a.LotSN,case a.Sources when '1' then 'OQC送检单' when '2' then '客验' end as Sources,
			OQCOrderName,CASE WHEN RTRIM(e.SpecificationName)= '成品出库' THEN '在库' ELSE RTRIM(e.SpecificationName) END AS '当前节点',
			CASE isnull(b.LotId,'') when '' then '' else '已添加' end as IsPreRework,b.PRName,
			 '[IsPreRework:YHZ][PRName:YHZ]' as ColorControlId
			 from #Temp a
			 left join #PretreatmentReworkItem b on a.LotId=b.LotId
			 LEFT JOIN lot c ON(c.lotid = a.lotid)
			 LEFT JOIN dbo.SpecificationRoot e ON(e.DefaultSpecificationId = c.SpecificationId) 
			 order by a.PalletSN,a.BoxSN,a.LotSN

			drop table #Temp
			drop table #Pallet
			drop table #PretreatmentReworkItem

			return 0
	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT  
			PretreatmentReworkItemId,
			PretreatmentReworkId
		FROM   PretreatmentReworkItem
		where  PretreatmentReworkItemId=@I_PKId 
		return 0
	end

	SELECT  
			PretreatmentReworkItemId,
			PretreatmentReworkId
		FROM   PretreatmentReworkItem 
		where  PretreatmentReworkItemId=@I_PKId 
	return 0

END

