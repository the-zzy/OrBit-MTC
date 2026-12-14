 
CREATE PROCEDURE [dbo].[GageSongJianingTreeView]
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
 
	
	 IF @I_PKId>''
	 BEGIN
SELECT   Equipment.EquipmentId, Equipment.GageSongJianSN AS '送检单号', Equipment.CaliUnit AS '检定单位', 
                Equipment.EquipmentNumber AS '量具仪器编号', Equipment.FixedAssetNumber AS '资产号', 
                Product.ProductDescription AS '名称', Product.ProductDescription_1 AS '型号', 
                Equipment.NextCheckDate AS '上次送检时间', Workcenter.WorkcenterName AS '库房', 
                SysUser.UserName AS '领用人工号', SysUser.UserDescription AS '领用人', CONVERT(NVARCHAR(20),Equipment.LentDate,120) AS '领用时间'
FROM      Equipment INNER JOIN
                Product ON Equipment.EquipmentNOId = Product.ProductId LEFT OUTER JOIN
                SysUser ON Equipment.LeadingPersonId = SysUser.UserId LEFT OUTER JOIN
                Workcenter ON Equipment.workcenterId = Workcenter.WorkcenterId
				WHERE Equipment.EquipmentId=@I_PKId
	 RETURN 0
     end
		 
SELECT   Equipment.EquipmentId, Equipment.GageSongJianSN AS '送检单号', Equipment.CaliUnit AS '检定单位', 
                Equipment.EquipmentNumber AS '量具仪器编号', Equipment.FixedAssetNumber AS '资产号', 
                Product.ProductDescription AS '名称', Product.ProductDescription_1 AS '型号', 
                Equipment.NextCheckDate AS '上次送检时间', Workcenter.WorkcenterName AS '库房', 
                SysUser.UserName AS '领用人工号', SysUser.UserDescription AS '领用人', CONVERT(NVARCHAR(20),Equipment.LentDate,120) AS '领用时间'
FROM      Equipment INNER JOIN
                Product ON Equipment.EquipmentNOId = Product.ProductId LEFT OUTER JOIN
                SysUser ON Equipment.LeadingPersonId = SysUser.UserId LEFT OUTER JOIN
                Workcenter ON Equipment.workcenterId = Workcenter.WorkcenterId
				WHERE CONVERT(DATE,Equipment.NextCheckDate) <=CONVERT(DATE,GETDATE() )

	 
END



