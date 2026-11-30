-- =============================================
-- Author:		<LIZH>
-- Create date: <2023.07.28>
-- Update date: <2023.07.28>
-- Description:	<巡检单查询>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE [dbo].[PDA_InspectionRecordQuery]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @InspectionName VARCHAR(20) = '',
    @InspectionKey NVARCHAR(50) = '',
    @InspectionKeyId CHAR(12) = '',
    @InspectionItem NVARCHAR(50) = '',
    @InspectionItemId CHAR(12) = '',
    @InspectionChild NVARCHAR(MAX) = '',
    @InspectionChildId CHAR(12) = '',
    @InspectionResult VARCHAR(20) = '',
    @InspectionChildInfo NVARCHAR(MAX) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
   
    IF EXISTS (
    	 SELECT 1
	    FROM dbo.InspectionRecordItem a
	    INNER JOIN dbo.InspectionRecord b ON a.InspectionRecordId = b.InspectionRecordId
	    WHERE b.InspectionName = @InspectionName
	    AND a.InspectionChild = @InspectionChildInfo
    )
    BEGIN 
    	 SELECT InspectionResult, b.Remark AS InspectionRemark
	    FROM dbo.InspectionRecordItem a
	    INNER JOIN dbo.InspectionRecord b ON a.InspectionRecordId = b.InspectionRecordId
	    WHERE b.InspectionName = @InspectionName
	    AND a.InspectionChild = @InspectionChildInfo
    END
    ELSE
    	SELECT '' AS InspectionResult, '' AS InspectionRemark;  
	
	RETURN 0;     
END;
