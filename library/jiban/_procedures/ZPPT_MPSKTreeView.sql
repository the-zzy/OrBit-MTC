
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 17 2022 10:50AM>
-- Description:	为ZPPT_MPSK创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ZPPT_MPSKTreeView]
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
    DECLARE @MpsNo VARCHAR(50)= '';
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  *
        FROM    ZPPT_MPSK
        WHERE   ZPPT_MPSKId = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        --SELECT @MpsNo =MPSNO FROM dbo.ZPPT_MPSK WHERE ZPPT_MPSKId = @I_ParentPKId
        --SELECT  @MpsNo = ZPP_MPSNO
        --FROM    dbo.ZPPT_MPS
        --WHERE   ZPPT_MPSID = @I_ParentPKId; --dongl

        SELECT  ZPPT_MPSKId, MPSNO, AUFNR, ARBPL, SEQNO, MPSST, VBELN, POSNR, LINE_TYPE, GEN_DATE, WERKS, MATNR, MENGE,
                KUNNR, PERSN, SALS_CRY, MC_TYPE, PP_SCREEN, GR_QTY, GI_DATE, STOCK, GSMNG, MEINS, OK_QTY, NG_QTY, SOFT,
                MAT_ZK, SPLIT, MAKTX, MATKL, NAME1, PLNUM, SDATE, FDATE, OBJNR, ERDAT, CY_SEQNR, GEN_USER, GEN_TIME,
                APP_USER, APP_DATE, APP_TIME, DISPO, DELFLG, SORTX, ZZFAS, RECODE, ModifyDate, CreateDate, MPSAB
        FROM    ZPPT_MPSK
        WHERE   ZPPT_MPSID=@I_ParentPKId

        RETURN 0;
    END;	
			
			--向前台返回所有的数据时执行
    SELECT  ZPPT_MPSKId, MPSNO, AUFNR, ARBPL, SEQNO, MPSST, VBELN, POSNR, LINE_TYPE, GEN_DATE, WERKS, MATNR, MENGE,
            KUNNR, PERSN, SALS_CRY, MC_TYPE, PP_SCREEN, GR_QTY, GI_DATE, STOCK, GSMNG, MEINS, OK_QTY, NG_QTY, SOFT,
            MAT_ZK, SPLIT, MAKTX, MATKL, NAME1, PLNUM, SDATE, FDATE, OBJNR, ERDAT, CY_SEQNR, GEN_USER, GEN_TIME,
            APP_USER, APP_DATE, APP_TIME, DISPO, DELFLG, SORTX, ZZFAS, RECODE, ModifyDate, CreateDate, MPSAB
    FROM    ZPPT_MPSK;
    RETURN 0;
END;

 



