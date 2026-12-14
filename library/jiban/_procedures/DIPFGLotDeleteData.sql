
-- =============================================
-- Author:		<liaodm>
-- Create date: <05 20 2019 11:49AM>
-- Description:	删除DIPFGLot表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPFGLotDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	--获取删除前的记录	
    DECLARE @FieldsChanged NVARCHAR(MAX);
    EXEC SysGetTableFieldsCombine
        'DIPFGLot' ,
        @I_PKId ,
        @FieldsChanged OUTPUT;

    DECLARE @MOName NVARCHAR(50)= '';
    DECLARE @LotQty INT = 0;
    DECLARE @status INT = 0;
    DECLARE @DIPFGLotSN NVARCHAR(50)= '';
    DECLARE @MBLNR VARCHAR(30)= '';


    SELECT  @status = ISNULL(SyncStatus, 0), @DIPFGLotSN = DIPFGLotSN, @MOName = MOName, @LotQty = ISNULL(LotQty, 0),
            @MBLNR = ISNULL(MBLNR, '')
    FROM    DIPFGLot
    WHERE   DIPFGLotId = @I_PKId;
	

	---执行删除
    IF @status IN ( 9, 3 ) OR ISNULL(@MBLNR, '') = ''
    BEGIN
        DELETE  DIPFGLot
        WHERE   DIPFGLotId = @I_PKId;

        SET @I_ReturnMessage = 'ServerMessage:当前批号[' + @DIPFGLotSN + ']删除成功!';

		-- 0 和9 的状态还没扣入库数 Cancel by Wang AL 2020.06.15
        UPDATE  MO
        SET     MOQtyDone = MOQtyDone - @LotQty
        WHERE   MOName = @MOName;
    END;
    ELSE
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:当前批号[' + @DIPFGLotSN + ']状态不允许删除!';
        RETURN -1;
    END; 
	--将所做的删除写入修改历史中
    EXEC [dbo].[SysWriteInModifyHistory]
        @ObjectName = 'DIPFGLot' ,
        @TablePKId = @I_PKId ,
        @ModifyType = 'Delete' ,
        @UserName = @I_OrBitUserName ,
        @ModifyHistory = @FieldsChanged;

END;



