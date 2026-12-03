
-- =============================================
-- Author:		<Andraw>
-- Create date: <12  1 2016  2:54PM>
-- Description:	为CustomerInspectionItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CustomerInspectionItemTreeView]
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

	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT     
            TA.CustomerInspectionItemId,
			TA.CustomerInspectionId,
			TA.IsSelect,
			Workcenter.WorkcenterName,
			TA.PalletSN,
			CONVERT(varchar(16),MAX(ShipPallet.CreateDate),121) as PalletOffLineDate,
            TA.CurrentQty,
            case when TA.IsCancel=1 then '返工' 
				 when TA.JudgementResult='0' then '待判定' 
				when TA.JudgementResult='1' then '合格'
				when TA.JudgementResult='2' then '不合格' end JudgementResult ,
            TA.JudgementDate,
            PersonInfo.PersonName as JudgementOperator,
			case when  TA.JudgementResult='0' then '待判定' 
				when TA.JudgementResult='1' then '合格'
				when TA.JudgementResult='2' then '[RowColor:X4]' end ColorControlId 
		FROM        CustomerInspectionItem TA
		left join PersonInfo on PersonInfo.PersonNumber=TA.JudgementOperator 
		left join Workcenter on TA.WorkcenterId=Workcenter.WorkcenterId
		left join ShipPallet on ShipPallet.PalletSN=TA.PalletSN
		where CustomerInspectionId=@I_ParentPKId 
		group by TA.CustomerInspectionItemId,TA.CustomerInspectionId,TA.IsSelect,Workcenter.WorkcenterName,TA.PalletSN,
			TA.JudgementResult,TA.IsCancel,TA.CurrentQty,TA.JudgementDate,PersonInfo.PersonName
		order by CASE TA.IsSelect when 1 then 0 else 1 end,TA.JudgementResult,Ta.PalletSN

		return 0
	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT     
            TA.CustomerInspectionItemId,
			TA.CustomerInspectionId,
			TA.IsSelect,
			Workcenter.WorkcenterName,
			TA.PalletSN,
            TA.CurrentQty,
			case when TA.IsCancel=1 then '返工' 
                 when  TA.JudgementResult='0' then '待判定' 
				when TA.JudgementResult='1' then '合格'
				when TA.JudgementResult='2' then '不合格' end JudgementResult ,
            TA.JudgementDate,
            PersonInfo.PersonName as JudgementOperator,
			case when  TA.JudgementResult='0' then '待判定' 
				when TA.JudgementResult='1' then '合格'
				when TA.JudgementResult='2' then '[RowColor:X4]' end ColorControlId 
		FROM        CustomerInspectionItem TA
		left join PersonInfo on PersonInfo.PersonNumber=TA.JudgementOperator 
		left join Workcenter on TA.WorkcenterId=Workcenter.WorkcenterId
		where CustomerInspectionItemId=@I_PKId 
		order by TA.IsSelect,TA.JudgementResult,Ta.PalletSN

		return 0
	end

	--向前台返回所有的数据时执行
	SELECT     
		TA.CustomerInspectionItemId,
		TA.CustomerInspectionId,
		TA.IsSelect,
		Workcenter.WorkcenterName,
		TA.PalletSN,
		TA.CurrentQty,
		case when TA.IsCancel=1 then '返工' 
		     when  TA.JudgementResult='0' then '待判定' 
			when TA.JudgementResult='1' then '合格'
			when TA.JudgementResult='2' then '不合格' end JudgementResult ,
		TA.JudgementDate,
		PersonInfo.PersonName as JudgementOperator,
		case when  TA.JudgementResult='0' then '待判定' 
			when TA.JudgementResult='1' then '合格'
			when TA.JudgementResult='2' then '[RowColor:X4]' end ColorControlId 
	FROM        CustomerInspectionItem TA
	left join PersonInfo on PersonInfo.PersonNumber=TA.JudgementOperator 
	left join Workcenter on TA.WorkcenterId=Workcenter.WorkcenterId
	order by TA.IsSelect,TA.JudgementResult,Ta.PalletSN

	return 0
END