




-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取UserCode导航树>
-- Rev: 10.00
-- =============================================
create PROCEDURE [dbo].[VendorBoxlevelTreeView]
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED; 
    DECLARE @Divisionid VARCHAR(12)= '';
    SELECT  @Divisionid = DivisionId
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId; 


	
    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  UserCodeId, UserCodeName, UserCodeDescription,b.DivisionName
        FROM    UserCode a
		   left JOIN dbo.Division b ON b.DivisionId = a.Divisionid
        WHERE   ( ParentUserCodeId = @I_ParentPKId )
        ORDER BY UserCodeName;
        RETURN 0;
    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT  UserCodeId, UserCodeName, UserCodeDescription,b.DivisionName
        FROM    UserCode a
		left JOIN dbo.Division b ON b.DivisionId = a.Divisionid
        WHERE   ( UserCodeId = @I_PKId )
        ORDER BY UserCodeName;
        RETURN 0;
    END;

	 SELECT  UserCodeId, UserCodeName, UserCodeDescription
        FROM    UserCode a
        WHERE   ParentUserCodeId = 'URC1000002KD'  
        ORDER BY UserCodeName;
		
	--处理UserCode中的只能编辑具体的某个父项,以便实现对UserCode分插件及权根管理
   
    RETURN 0;
END;









--SELECT * FROM dbo.Parameter WHERE ParameterName ='[UCOD:ProductStauts]'