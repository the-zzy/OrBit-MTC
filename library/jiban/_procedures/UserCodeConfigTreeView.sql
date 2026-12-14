




-- =============================================
-- Author:		<Zheng WeiBin>
-- Create date: <2023.01.07>
-- Description:	<获取UserCode导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[UserCodeConfigTreeView]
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
	
   if @I_ParentPKId<>''
	begin
		SELECT     UserCodeId, UserCodeName, UserCodeDescription
		FROM         UserCode
		WHERE     (ParentUserCodeId = @I_ParentPKId)
		ORDER BY UserCodeName
		return 0
	end

	if @I_PKId<>''
	begin
		SELECT     UserCodeId, UserCodeName, UserCodeDescription
		FROM         UserCode
		WHERE     (UserCodeId = @I_PKId)
		ORDER BY UserCodeName
		return 0
	end


	--表中没有数据就直接添加
	--DIV10000000L 这个是SC1101上料的部门ID
	IF NOT EXISTS(SELECT 1 FROM dbo.UserCode WHERE UserCodeId = 'URC100000PGD')
	BEGIN
		INSERT  INTO UserCode ( UserCodeId, UserCodeName, UserCodeDescription, ParentUserCodeId, Divisionid )
		VALUES  ( 'URC100000PGD', '钢网扫描推送', '钢网扫描推送人员', '', 'DIV1000000TZ' );
	END
	

	---通过分类下的子数据部门获取父级分类
    SELECT  UserCodeId, UserCodeName, UserCodeDescription
	INTO #ParentClass1
    FROM    UserCode
    WHERE   UserCodeId IN (  SELECT DISTINCT ParentUserCodeId
                            FROM    dbo.UserCode
                            INNER JOIN dbo.SysUser ON UserCode.Divisionid = SysUser.DivisionId
                            WHERE   UserName = @I_OrBitUserName )
    ORDER BY UserCodeName;

	--SELECT * FROM #ParentClass1
	--RETURN 0


	---直接通过部门直接获取父级分类
	SELECT  UserCodeId, UserCodeName, UserCodeDescription
	INTO #ParentClass2
    FROM    UserCode
    WHERE   UserCodeId IN (  SELECT DISTINCT UserCodeId
                            FROM    dbo.UserCode
                            INNER JOIN dbo.SysUser ON UserCode.Divisionid = SysUser.DivisionId
                            WHERE   UserName = @I_OrBitUserName AND ParentUserCodeId='' )
    ORDER BY UserCodeName;

	--两个临时表数据上下拼接
	select *  from #ParentClass1 union select *  from #ParentClass2


    RETURN 0;
END;















