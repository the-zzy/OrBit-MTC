-- =============================================
-- Author:		<1001714>
-- Create date: <03  3 2020 11:01AM>
-- Description:	为MIPOProduct创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROC dbo.XMUpLoadErrorSaveData
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT ,				--向客户端报告是否是新行
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_SourcePKId CHAR(12) = '' ,			--执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
    @小米批次号 VARCHAR(20) = '' ,
    @报工类型 VARCHAR(20) = '' ,
    @未上传 VARCHAR(20) = '' ,
    @小米单号 VARCHAR(20) = '' ,
    @兆驰单号 VARCHAR(20) = '' ,
    @备注1 NVARCHAR(2000) = '' ,
    @备注2 NVARCHAR(2000) = '' ,
    @备注 VARCHAR(2000) = '' ,
    @小米返回报错信息 NVARCHAR(2000) = '' ,
	@busi_type VARCHAR(20)='',
    @FailNum INT = 0

--用户变量结束
AS
BEGIN
		
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

   
    DECLARE @XMStockMoveDetailId CHAR(12)= '';
    DECLARE @XMStockMoveMasterId CHAR(12)= '';


    IF EXISTS ( SELECT  *
                FROM    [172.16.9.164].MID.dbo.XMStockMoveMaster
                WHERE   XMStockMoveMasterId = @I_PKId )
    BEGIN 
        UPDATE  [172.16.9.164].MID.dbo.XMStockMoveMaster
        SET     FailNum = @FailNum, busi_type=@busi_type
        WHERE   XMStockMoveMasterId = @I_PKId AND IsUpload = 0;
    END;



    RETURN 0;

END;

