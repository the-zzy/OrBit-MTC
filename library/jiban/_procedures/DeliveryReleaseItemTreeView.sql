
-- =============================================
-- Author:		<phoenix>
-- Create date: <03 21 2017  2:34PM>
-- Description:	为DeliveryReleaseItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryReleaseItemTreeView]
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
			a.DeliveryReleaseItemId,
            [dbo].[RemoveZero](a.LineSequence) as LineSequence,
			[dbo].[RemoveZero](e.ProductName) as ProductName,
			d.ProductDescription,
            Convert(float,a.Qty) as Qty,
            a.ModifyDate
		FROM        DeliveryReleaseItem a
		left join SO b on a.SOId=b.SOId
		left join SOItem c on a.SOItemId= c.SOItemId
		left join Product d on a.ProductId=d.ProductId
		left join ProductRoot e on d.ProductRootId=e.ProductRootId
		where DeliveryReleaseId=@I_ParentPKId 
		order by A.LineSequence

		return 0
	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT     
			a.DeliveryReleaseItemId,
            [dbo].[RemoveZero](a.LineSequence) as LineSequence,
			[dbo].[RemoveZero](e.ProductName) as ProductName,
			e.ProductName,
			d.ProductDescription,
            a.Qty,
            a.ModifyDate
		FROM        DeliveryReleaseItem a
		left  join SO b on a.SOId=b.SOId
		left join SOItem c on a.SOItemId= c.SOItemId
		left join Product d on a.ProductId=d.ProductId
		left join ProductRoot e on d.ProductRootId=e.ProductRootId
		where DeliveryReleaseItemId=@I_PKId 
		return 0
	end
			
	--向前台返回所有的数据时执行
	SELECT     
		a.DeliveryReleaseItemId,
        a.LineSequence,
		b.SOName,
		e.ProductName,
		d.ProductDescription,
        a.Qty,
        a.ModifyDate
	FROM        DeliveryReleaseItem a
	left  join SO b on a.SOId=b.SOId
	left join SOItem c on a.SOItemId= c.SOItemId
	left join Product d on a.ProductId=d.ProductId
	left join ProductRoot e on d.ProductRootId=e.ProductRootId
	where DeliveryReleaseId=@I_ParentPKId
	return 0
END