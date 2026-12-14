


-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<删除Workcenter表的数据>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[WorkcenterDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个Delete过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;


    SET @I_ReturnMessage = '不允许删除';
    RETURN -1;
	--获取删除前的记录	
 -- 	declare @FieldsChanged nvarchar(max)
	--EXEC	SysGetTableFieldsCombine 'Workcenter',@I_PKId,@FieldsChanged output

	--begin tran
	--	delete from Workcenter where (WorkcenterId = @I_PKId)
	--Commit Tran

	----将所做的删除写入修改历史中
	--EXEC	[dbo].[SysWriteInModifyHistory]
	--		@ObjectName = 'Workcenter',
	--		@TablePKId = @I_PKId ,
	--		@ModifyType = 'Delete',
	--		@UserName = @I_OrBitUserName,
	--	@I_ResourceId=@I_ResourceId,
	--		@ModifyHistory =  @FieldsChanged



END;





