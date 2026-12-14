
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 25 2017 12:17PM>
-- Description:	为IQCOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCOrderTreeView]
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
	DECLARE @Divisionid VARCHAR(12)=''
	DECLARE @PDate DATETIME = GETDATE() -390
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	SELECT @Divisionid = Divisionid  FROM dbo.SysUser WHERE UserId = @I_OrBitUserId

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   a.iqcorderid,a.iqcorder,c.productname,b.UserDescription as '抽检人',
			a.Checkqty,a.IQCRESULT,a.AcceptQty AS 特采数量
			FROM        IQCOrder a
			left join sysuser b on(b.UserId = a.Createuserid )
			left join productroot c on(c.DefaultProductId = a.productid)
			where IQCOrderId=@I_PKId  
			return 0
	end
    
	--SELECT productid,min(valuecomfirm) AS comfirm,MAX(modifydate) AS modifydate  FROM dbo.IQCReportProduct  WITH(NOLOCK) GROUP BY productid


	 IF @I_OrBitUserName IN('YF1002','1001714','liaodm')
	 BEGIN
	   SELECT   a.iqcorderid,a.iqcorder,a.vendorDeliveryname,c.productname,CONVERT(VARCHAR(10),a.Createdate,120) AS createdate,
           a.IQCRESULT AS IQCRESULT,	
			b.PersonName,a.AcceptQty AS 特采数量
			FROM     IQCOrder a WITH(NOLOCK)
			left join personinfo b on(b.PersonInfoId = a.Personinfoid)
			--LEFT JOIN sysuser    e ON(e.UserId     = a.Personinfoid)
			left join productroot c on(c.DefaultProductId = a.productid)
			WHERE a.Createdate >= @PDate + 200
			ORDER BY a.IQCOrderid desc

	   RETURN 0
	 END
			SELECT   a.iqcorderid,a.iqcorder,a.vendorDeliveryname,c.productname,CONVERT(VARCHAR(10),a.Createdate,120) AS Createdate,
			a.IQCRESULT,	
			b.PersonName,a.AcceptQty AS 特采数量
			FROM     IQCOrder a WITH(NOLOCK)
			left join personinfo b on(b.PersonInfoId = a.Personinfoid)
			--LEFT JOIN V_IQCReportProduct f ON f.Productid = a.productid
			--LEFT JOIN sysuser    e ON(e.UserId     = a.Personinfoid)
			--LEFT JOIN dbo.IQCCheckinLot f ON(f.iqcorderid = a.IQCOrderid) 
			left join productroot c on(c.DefaultProductId = a.productid)
			WHERE  a.Divisionid = @Divisionid AND a.Createdate >= @PDate
			ORDER BY a.IQCOrderid desc
			return 0

END



-----ALTER TABLE IQCOrder ADD Vendordeliveryname varchar(20)

--UPDATE  dbo.SysUser WHERE UserName ='1000594'

--UPDATE  dbo.IQCReport SET Divisionid ='DIV10000000V' WHERE IQCReportid ='QCRT000000XI'




