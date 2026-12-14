
-- =============================================
-- Author:		<yf1002>
-- Create date: <10 27 2020 10:22PM>
-- Description:	为ForCastorItemCal创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ForCastorItemCalTreeView]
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

   --    SELECT     a.ForCastorItemCalId,b.ModelName,b.Productname,b.ForcastQty,a.Remark,a.PlanDate,a.PlanQty
			--FROM        forCastorItemCal a
			--   INNER JOIN dbo.ForCastorItem b ON b.ForCastoritemId = a.ForCastoritemid
			--where b.ForCastorId='FCTR000000RV' 

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     a.ForCastorItemCalId,b.ModelName,b.Productname,b.ForcastQty,a.Remark,a.PlanDate,a.PlanQty
			FROM        forCastorItemCal a
			   INNER JOIN dbo.ForCastorItem b ON b.ForCastoritemId = a.ForCastorItemid
			where a.ForCastorItemId=@I_PKId 
			return 0
	end
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
    

			SELECT * FROM (SELECT     b.ModelName,b.Productname AS '组测包',a.Productname AS '计划料号',LEFT(CONVERT(CHAR,a.PlanDate,23),7) AS '计划月份',
			b.ForcastQty-ISNULL(c.DonQty,0) AS '计划数量' ,a.Remark AS '备注', 'D'+CONVERT(CHAR,DAY(a.PlanDate)) AS daynum,a.PlanQty
			FROM        forCastorItemCal a
			   INNER JOIN dbo.ForCastoritem b ON b.ForCastoritemId = a.ForCastoritemid
			   INNER JOIN dbo.ForCastorBom c ON c.ForCastorBomid = a.ForCastorBomid 
			where b.ForCastorId=@I_ParentPKId ) t
			PIVOT (MAX(t.PlanQty) FOR t.daynum IN(D1,D2,D3,D4,D5,D6,D7,D8,D9,D10,D11,D12,D13,D14,D15,D16,D17,D18,D19,D20,D21,D22,D23,D24,D25,D26,D27,D28,D29,D30,D31)) AS a
			RETURN 0
   end
		
			
			--向前台返回所有的数据时执行
			SELECT     *
			FROM        ForCastorItemCal
			return 0
END

--SELECT * FROM mo WHERE moname ='001010460828'
--SELECT * FROM dbo.Customer WHERE CustomerId ='CUS1000004PA'

--UPDATE  forCastorItemCal  SET PlanDate ='2020-12-02' WHERE ForCastorItemCalId ='FCTC000001WU'

--SELECT * FROM moitemlot WHERE CreateDate >='2020-11-23'

--SELECT * FROM mo WHERE moid ='MOD1000081O1'


--SELECT * FROM (SELECT     b.ModelName,b.Productname AS '组测包',a.Productname AS '计划料号',LEFT(CONVERT(CHAR,a.PlanDate,23),7) AS '计划月份',
--			b.ForcastQty-ISNULL(c.DonQty,0) AS '计划数量' ,a.Remark , 'D'+CONVERT(CHAR,DAY(a.PlanDate)) AS daynum,a.PlanQty
--			FROM        forCastorItemCal a
--			   INNER JOIN dbo.ForCastoritem b ON b.ForCastoritemId = a.ForCastoritemid
--			   INNER JOIN dbo.ForCastorBom c ON c.ForCastorBomid = a.ForCastorBomid 
--  ) t
--			PIVOT (MAX(t.PlanQty) FOR t.daynum IN(D1,D2,D3,D4,D5,D6,D7,D8,D9,D10,D11,D12,D13,D14,D15,D16,D17,D18,D19,D20,D21,D22,D23,D24,D25,D26,D27,D28,D29,D30,D31)) AS a