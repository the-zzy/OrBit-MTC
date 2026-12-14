
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 23 2022  5:27PM>
-- Description:	为ZPPT_MPS创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ZPPT_MPSTreeView]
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

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  *
        FROM    ZPPT_MPS
        WHERE   ZPPT_MPSID = @I_PKId; 
        RETURN 0;
    END;


  

	----修改排产主表ZPPT_MPSK数据列ZPPT_MPSID  dongl
 --   UPDATE  a
 --   SET     a.ZPPT_MPSID = b.ZPPT_MPSID
 --   FROM    dbo.ZPPT_MPSK a
 --   LEFT JOIN dbo.ZPPT_MPS b ON a.MPSNO = b.ZPP_MPSNO
 --   WHERE   a.ZPPT_MPSID IS NULL;
	----修改排产明细表ZPPT_MPSP数据列ZPPT_MPSID dongl
 --   UPDATE  a
 --   SET     a.ZPPT_MPSID = b.ZPPT_MPSID
 --   FROM    dbo.ZPPT_MPSP a
 --   LEFT JOIN dbo.ZPPT_MPS b ON a.MPSNO = b.ZPP_MPSNO
 --   WHERE   a.ZPPT_MPSID IS NULL;
	--------------------------------------------------
		
			--向前台返回所有的数据时执行
    SELECT  ZPPT_MPSID, ZPP_MPSNO AS '计划日期', GEN_DATE
    FROM    ZPPT_MPS
    WHERE   ZPP_MPSNO NOT LIKE 'SMT%'
    ORDER BY GEN_DATE DESC; 
    RETURN 0;
END;






