
-- =============================================
-- Author:		<yf1002>
-- Create date: <06  8 2018  8:31AM>
-- Description:	为IQCReportSetup创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCReportSetupSaveData] @I_ReturnMessage NVARCHAR(MAX)='' OUTPUT ,  --返回的信息,支持多语言
      @I_IsNewRow BIT=0 OUTPUT ,				--向客户端报告是否是新行
      @I_ExceptionFieldName NVARCHAR(100)='' OUTPUT , --向客户端报告引起冲突的字段
      @I_LanguageId CHAR(1)='1' ,				--客户端传入的语言ID
      @I_PlugInCommand VARCHAR(5)='' ,		--插件命令
      @I_OrBitUserId CHAR(12)='' ,			--用户ID
      @I_OrBitUserName NVARCHAR(100)='' ,	--用户名
      @I_ResourceId CHAR(12)='' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
      @I_ResourceName NVARCHAR(100)='' ,	--资源名
      @I_PKId CHAR(12)='' ,				--主键
      @I_SourcePKId CHAR(12)='' ,			--执行拷贝时传入的源主键  
      @I_ParentPKId CHAR(12)='' ,			--父级主键
      @I_Parameter NVARCHAR(100)='' ,		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
      @Type1 VARCHAR(3)='' ,
      @Value VARCHAR(30)='' ,
      @IQCReportID NCHAR(12)='' ,
      @alarmweek INT=0 ,
      @overdue INT=0 ,
      @overdueCONTROl BIT=0 ,
      @FiledName VARCHAR(20)='' ,
      @DelayOverdue INT=0 ,
      @TestFlag INT=0 ,
      @Uom NVARCHAR(10)='' ,
      @defaultngscore VARCHAR(1)=''


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
      SET NOCOUNT ON;
      SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

      DECLARE @ModifyObject NVARCHAR(50);
      DECLARE @ModifyType NVARCHAR(20);
      DECLARE @return_value INT;
      DECLARE @S_ReturnMessage NVARCHAR(100);

      DECLARE @FieldsValueOld NVARCHAR(MAX);
      DECLARE @FieldsValueNew NVARCHAR(MAX);
      DECLARE @FieldsChanged NVARCHAR(MAX);

      SET @I_ReturnMessage='';
      SET @I_IsNewRow=0;
      SET @I_ExceptionFieldName='';
      SET @ModifyObject='IQCReportSetup';   --这里必须要是当前操作的表名
      SET @ModifyType='';
	
	--没有申请到主键就退出
      IF LTRIM(@I_PKId)=''
         BEGIN
               SET @I_ReturnMessage='No PKId applied';
               RETURN -1;
         END;
      IF LTRIM(@I_ParentPKId)=''
         BEGIN
               SET @I_ReturnMessage='No PARENTPKId applied';
               RETURN -1;
         END;
    
		

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

      IF @Type1='Z01'
         SET @defaultngscore='';


      IF NOT EXISTS ( SELECT IQCReportSetupid
                        FROM dbo.IQCReportSetup
                        WHERE IQCReportSetupid=@I_PKId )
         BEGIN
               IF EXISTS ( SELECT TOP 1 1   FROM dbo.IQCReportSetup
                            WHERE IQCReportID=@I_ParentPKId AND FiledName=@FiledName AND ISNULL(@FiledName, '')<>'' )
                  BEGIN
                        SET @I_ReturnMessage='ServerMessage:已存在重复的VALUE值，不能增加：'+RTRIM(@FiledName)+':已存在'; 
                        RETURN -1;
                  END;
	         --IF EXISTS ( SELECT TOP 1 1   FROM dbo.IQCReportSetup
          --                  WHERE type1 ='Z01' AND Value=@Value AND ISNULL(@Value, '')<>'' )
          --        BEGIN
          --              SET @I_ReturnMessage='ServerMessage:已存在重复的料号值，不能增加：'+RTRIM(@FiledName)+':已存在'; 
          --              RETURN -1;
          --        END;
               INSERT INTO dbo.IQCReportSetup ( Type1, IQCReportSetupid, Value, IQCReportID, alarmweek, overdue,
                                            OverdueControl, FiledName, DelayOverDue, TestFlag, Uom, DefaultNgScore )
                VALUES ( @Type1, @I_PKId, @Value, @I_ParentPKId, @alarmweek, @overdue, @overdueCONTROl, @FiledName,
                         @DelayOverdue, @TestFlag, @Uom, @defaultngscore );

               SET @I_IsNewRow=1;		
               SET @ModifyType='Insert';
			--获取刚刚插入的记录
               EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
               SET @I_ReturnMessage=@I_PKId+@Type1+@Value;
			----set @I_ExceptionFieldName='XXXName'
			--return -1

         END;
      ELSE
         BEGIN
			--获更新前的记录
			 --IF EXISTS ( SELECT TOP 1 1   FROM dbo.IQCReportSetup
    --                        WHERE type1 ='Z01' AND Value=@Value AND ISNULL(@Value, '')<>'' AND IQCReportSetupid <> @I_PKId)
    --              BEGIN
    --                    SET @I_ReturnMessage='ServerMessage:已存在重复的料号值，不能增加：'+RTRIM(@FiledName)+':已存在'; 
    --                    RETURN -1;
    --              END;


               EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;

               UPDATE dbo.IQCReportSetup
                SET Type1=@Type1, DefaultNgScore=@defaultngscore, Value=@Value, alarmweek=@alarmweek, Uom=@Uom,
                    overdue=@overdue, OverdueControl=@overdueCONTROl, FiledName=@FiledName, IQCReportID=@IQCReportID,
                    DelayOverDue=@DelayOverdue, TestFlag=@TestFlag
                WHERE IQCReportSetupid=@I_PKId;

               SET @ModifyType='Update';
			--获更新后的记录,并进行比较
               EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;
               EXEC dbo.SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;

         END;

    	--最后将所做的修改入修改历史中
      IF @FieldsChanged<>''
         EXEC dbo.SysWriteInModifyHistory @ObjectName=@ModifyObject, @TablePKId=@I_PKId, @ModifyType=@ModifyType,
            @UserName=@I_OrBitUserName, @ModifyHistory=@FieldsChanged;

      RETURN 0;

END;