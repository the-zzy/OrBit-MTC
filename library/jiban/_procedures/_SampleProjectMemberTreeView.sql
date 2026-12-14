

-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取_SampleProjectMember导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[_SampleProjectMemberTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	if @I_PKId<>''
	begin
			SELECT     SampleProjectMemberId,MemberName
			FROM         _SampleProjectMember
			where SampleProjectMemberId=@I_PKId
			ORDER BY MemberName

			return 0
	end

--set @I_FiltCondition='2' +'SPM900000001'+'SPM900000003'

if ltrim(@I_FiltCondition)=''
begin
	SELECT     SampleProjectMemberId,MemberName
	FROM         _SampleProjectMember
	ORDER BY MemberName
	return 0
end

--开始处理分页模式,所有的分页实现必须基于PKID
--@I_FiltCondition传回的分页数据格式为 @PageMode + @TopId +@EndId


declare @PageMode char(1) --翻页模式 0-首次执行,1-下翻一页,2-上翻一页,3-刷新当前页
declare @TopId char(12)   --由前台返回的首行PKID
declare @EndId char(12)   --由前台反回的末行PKID

set @PageMode=substring(@I_FiltCondition,1,1)
set @TopId=substring(@I_FiltCondition,2,12)
set @EndId=substring(@I_FiltCondition,14,12)


--首次执行
if @PageMode='0'
begin
	SELECT top 3    SampleProjectMemberId,MemberName
	FROM         _SampleProjectMember
	ORDER BY SampleProjectMemberId
	return 0
end


----下一页
if @PageMode='1'
begin
	if exists(Select top 1 SampleProjectMemberId from _SampleProjectMember 
				where SampleProjectMemberId>@EndId)
	begin
		SELECT top 3    SampleProjectMemberId,MemberName
		FROM         _SampleProjectMember
		where SampleProjectMemberId>@EndId
		ORDER BY SampleProjectMemberId
		return 0
	end
end

--上一页
if @PageMode='2'
begin
	if exists(Select top 1 SampleProjectMemberId from _SampleProjectMember 
			where SampleProjectMemberId<@TopId)
	begin 
		select * from (
			SELECT top 3    SampleProjectMemberId,MemberName
			FROM         _SampleProjectMember
			where SampleProjectMemberId<@TopId
			ORDER BY SampleProjectMemberId desc
			) as xTable 
			Order by SampleProjectMemberId
			return 0
	end
end


--刷新相当页
SELECT top 3    SampleProjectMemberId,MemberName
FROM         _SampleProjectMember
where SampleProjectMemberId>=@TopId
ORDER BY SampleProjectMemberId
return 0


END


