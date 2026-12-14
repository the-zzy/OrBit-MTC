
-- =============================================
-- Author:		<YF1002>
-- Create date: <11 19 2020  2:44PM>
-- Description:	为ForCastorBom创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ForCastorBomTreeView]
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
	DECLARE @ForCastorId VARCHAR(12)=''
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	---SELECT *FROM dbo.ForCastorBom WHERE ISNULL(Capacity,0) = 0 AND PrdType = 'M'
	-- 更新产能
	UPDATE a SET a.Capacity = b.StandardCapacity,a.MachineModel = b.WorkCenterModel 	 
		   FROM  ForCastorBom  a
		      INNER JOIN dbo.SMTCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0 AND LEFT(a.Productname,3) ='515' AND b.WorkCenterModel LIKE 'X4I%' AND a.PrdType ='S'
		  UPDATE a SET a.Capacity = b.StandardCapacity,a.MachineModel = b.WorkCenterModel 	   	 
		   FROM  ForCastorBom  a
		      INNER JOIN dbo.SMTCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0 AND LEFT(a.Productname,3) IN('514','511') AND b.WorkCenterModel LIKE 'D4I%' AND a.PrdType ='S'

	     UPDATE a SET a.Capacity = b.StandardCapacity,a.MachineModel = b.WorkCenterModel 	 
		   FROM  ForCastorBom  a
		      INNER JOIN dbo.SMTCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0 AND  a.PrdType ='S'

		UPDATE a SET a.Capacity =    b.WifiCapacity,a.MachineModel = 'DIP' 	   	 
		   FROM  ForCastorBom  a
		      INNER JOIN dbo.DIPCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0
		  
	  UPDATE a SET  a.Capacity =  b.Capacity,a.MachineModel='DIP'  	 
		   FROM  ForCastorBom  a
		      INNER JOIN dbo.ProductCapacity b ON b.ProductId = a.Productid
			  WHERE ISNULL(a.Capacity,0) = 0 



	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   a.ForCastorBomid,b.ModelName,b.Productname AS '主测包',a.ProductName AS '组件号',a.BomQty AS '组件用量',
			a.forcastQty,a.donqty,a.StartDate,a.Capacity,a.PlandDays,a.PlanDayQty
			FROM        ForCastorBom a
			    INNER JOIN dbo.ForCastorItem b ON b.ForCastorItemid = a.ForCastorItemID
			where a.ForCastorBomId=@I_PKId AND A.PrdType ='S'
			return 0
	END
    if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
           SELECT @ForCastorId = ForCastorId FROM  dbo.ForCastoritem WHERE ForCastorItemid = @I_ParentPKId
			SELECT   a.ForCastorBomid,b.ModelName,b.Productname AS '主测包',a.ProductName AS '组件号',a.BomQty AS '组件用量',
			a.forcastQty,a.donqty,a.StartDate,a.Capacity,a.PlandDays,a.PlanDayQty
			FROM        ForCastorBom a
			    INNER JOIN dbo.ForCastorItem b ON b.ForCastorItemid = a.ForCastorItemID
			where b.ForCastorId=@ForCastorId AND a.PrdType ='S'
			return 0
	end

	SELECT @ForCastorId = ForCastorId FROM dbo.ForCastorItem WHERE ForCastorItemid = @I_ParentPKId
			
			--向前台返回所有的数据时执行
		SELECT   a.ForCastorBomid,b.ModelName,b.Productname AS '主测包',a.ProductName AS '组件号',a.BomQty AS '组件用量',
			a.forcastQty,a.donqty,a.StartDate,a.Capacity,a.PlandDays,a.PlanDayQty
			FROM        ForCastorBom a
			    INNER JOIN dbo.ForCastorItem b ON b.ForCastorItemid = a.ForCastorItemID
			WHERE b.ForCastorId = @ForCastorId AND a.PrdType ='S'


			return 0
END