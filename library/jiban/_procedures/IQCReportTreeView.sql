
-- =============================================
-- Author:		<yf1002>
-- Create date: <06  7 2018  9:28PM>
-- Description:	为IQCReport创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCReportTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    DECLARE @Divisionid VARCHAR(12) = '';

    SELECT  @Divisionid = DivisionId
    FROM    dbo.SysUser
    WHERE   UserId = @I_OrBitUserId;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  *
        FROM    IQCReport
        WHERE   IQCReportid = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.IQCReport INNER JOIN
			--			dbo.WorkflowStep ON dbo.IQCReport.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.IQCReport.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.IQCReport INNER JOIN
			--			  dbo.WorkflowStep ON dbo.IQCReport.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.IQCReport.WorkflowStepId =@I_Parameter			
			--	return 0
			--end
			--SELECT * FROM dbo.SysUser WHERE UserName ='PZ3102'
			--SELECT * FROM dbo.Division WHERE DivisionId ='DIV100000008'
            --    UPDATE  iqcreport SET Divisionid = 'DIV100000008' WHERE  iqcreportid = 'QCRT000000SO'



    IF @I_OrBitUserName IN ( '1001714', 'YF1002','1002443','1001942', '1002877', '1002873','1002731','2061399' ,'1003153')
    BEGIN
        SELECT  *
        FROM    IQCReport; 

        RETURN 0;

    END;
			
			--向前台返回所有的数据时执行
    SELECT  *
    FROM    IQCReport
    WHERE   Divisionid = @Divisionid;
    RETURN 0;
END;

--SELECT * FROM dbo.Division WHERE DivisionId ='DIV10000000T'

--SELECT * FROM dbo.Division WHERE DivisionName ='基板品质部'   DIV100000008,DIV10000000N

-- UPDATE dbo.IQCReport SET Divisionid ='DIV10000000N'

--SELECT * FROM vendordelivery WHERE vendordeliveryname ='22004070615'
--SELECT * FROM dbo.VendorDeliveryItem WHERE VendorDeliveryId ='VDD10000JD6W'

--SELECT * FROM dbo.VendorDeliveryRes WHERE CreateDate >= '2020-04-08' AND Remark LIKE '%22004070615%'

--SELECT *  FROM dbo.Vendordeliveryresitem   WHERE Vendordeliveryresid ='VDRS00000W2A'
--SELECT * FROM product WHERE productid ='PRD100000UQ4'

--SELECT * FROM dbo.VendorDelivery WHERE VendorDeliveryName ='22004070610'
--SELECT * FROM dbo.VendorDeliveryItem WHERE VendorDeliveryId ='VDD10000JD6D'
--SELECT * FROM dbo.VendorDeliveryItemLot WHERE VendorDeliveryItemId ='VDI10024Q40B'
--SELECT * FROM dbo.VendorDeliveryItemLot WHERE poitemid ='POI10001KKEU'

--UPDATE dbo.VendorDeliveryRes SET IQCMove = 1 WHERE Deliveryordername ='DPA00/20200400001'




