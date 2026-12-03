-- =============================================
-- Author:		<OrBit Phoenix>
-- Create Date: <2017.03.07>
-- Description:	TV 预入库重新确认
-- =============================================
/*
	修改日志： 2019.05.25  不需要再次去确认MO, MO完工数量在预入库时已经扣除
*/
CREATE PROCEDURE dbo.Txn_PredictInStorageReAffirmDoMethod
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
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
    @CheckQty DECIMAL(18, 4) = 0 ,
    @SpiltQty DECIMAL(18, 4) = 0,
	@LGORT VARCHAR(20)='',
	@Moname VARCHAR(12)='',
	@Remark NVARCHAR(200)=''

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--基本信息

    DECLARE @return_value INT= -1;
    DECLARE @moid CHAR(12)= '';
    DECLARE @ProductId CHAR(12)= '';
    DECLARE @Interface_MOInStorageId CHAR(12)= '';
	DECLARE @PredictInStorageId VARCHAR(12)=''
   
    DECLARE @SoName NVARCHAR(50)= '';
    DECLARE @MOQtyDone DECIMAL(18, 4)= 0;
    DECLARE @MOQtyRequired DECIMAL(18, 4)= 0;
    DECLARE @InStorageQty DECIMAL(18, 4)= 0;       --确认入库数量



	------检查元对象方法用户授权
    EXEC @return_value= [dbo].[MetadataPermissionCheckDoMethod]
        @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
        @I_OrBitUserId = @I_OrBitUserId ,
        @I_OrBitUserName = @I_OrBitUserName ,
        @I_Sender = @I_Sender;

    IF @return_value = -1
    BEGIN
        SET @I_ReturnMessage = @I_ReturnMessage;
        RETURN -1;
    END;


    IF @I_Sender = 'ChangeMoname'
    BEGIN
        DECLARE @cnt INT = 0;
        IF ISNULL(@I_PKid, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:没有找到对应的批号!';
            RETURN 1;
        END;
		IF  EXISTS(SELECT TOP 1 1 FROM dbo.Interface_MOInStorage WHERE Interface_MOInStorageId = @I_PKid AND ExecStatus = 1)
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:该记录已进行SAP 过帐!';
            RETURN 1;
        END;
		IF ISNULL(@Moname, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:要更换的工单不能为空!';
            RETURN 1;
        END;
		IF ISNULL(@LGORT, '') <> '' AND NOT EXISTS(SELECT TOP 1 1 FROM dbo.Workcenter WHERE WorkcenterName = @LGORT)
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:仓位不存在，请检查';
            RETURN 1;
        END;

		SET @ProductId =''
        SELECT  @SoName = SOName, @ProductId = ProductId,@PredictInStorageId=a.PredictInStorageId

        FROM    dbo.Interface_MOInStorage a
		   INNER JOIN mo b ON b.MOName = a.MOName		   
        WHERE   Interface_MOInStorageId = @I_PKid;
        IF NOT EXISTS(SELECT TOP 1 1 FROM mo WHERE RIGHT(MOName,10) =RIGHT(@Moname,10) AND ProductId = @ProductId)
		BEGIN
            SET @I_ReturnMessage = 'ServerMessage:工单的料号与原料号不一致!';
            RETURN 1;
		END
		SELECT @moid = moid FROM mo WHERE RIGHT(MOName,10) = RIGHT(@Moname,10)
		UPDATE dbo.Interface_MOInStorage SET MOName = right('0000'+ @Moname,12),lgort = IIF(isnull(@LGORT,'') <>'',@lgort,lgort) WHERE Interface_MOInStorageId = @I_PKid
		UPDATE dbo.PredictInStorage SET moid = @moid,SOName = @SoName,AffirmResult = 1 WHERE PredictInStorageId = @PredictInStorageId
        SET @I_ReturnMessage = 'ServerMessage:工单变更成功，请提交入库';
		RETURN 0



    END;

    IF @I_Sender = 'SpiltMoInstorageQty'
    BEGIN
        IF ISNULL(@I_PKid, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:没有找到对应的批号!';
            RETURN 1;
        END;
      
        IF NOT EXISTS ( SELECT  1
                        FROM    Interface_MOInStorage
                        WHERE   (ExecStatus = 2 OR ExecStatus = 5) AND Interface_MOInStorageId = @I_PKid )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:没有找到可拆分的批号!';
            RETURN 1;
        END;
        IF ISNULL(@SpiltQty, 0) >= ISNULL(@CheckQty, 0)
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:拆分的数量大于入库数量!';
            RETURN 1;
        END; 
        EXEC SysGetObjectPKId
            '' ,
            'Interface_MOInStorage' ,
            @Interface_MOInStorageId OUTPUT;  

        SELECT  *
        INTO    #temp
        FROM    Interface_MOInStorage
        WHERE   (ExecStatus = 2 OR ExecStatus = 5) AND Interface_MOInStorageId = @I_PKid; 

        UPDATE  Interface_MOInStorage
        SET     InStorageQty = InStorageQty - @SpiltQty, ExecStatus = 5
        WHERE   (ExecStatus = 2 OR ExecStatus = 5) AND Interface_MOInStorageId = @I_PKid; 

        UPDATE  #temp
        SET     Interface_MOInStorageId = @Interface_MOInStorageId, InStorageQty = @SpiltQty, ExecStatus = 5;

        INSERT  INTO Interface_MOInStorage
                SELECT  *
                FROM    #temp;

        DROP TABLE #temp;
        SET @I_ReturnMessage = 'ServerMessage:拆分成功!';
        RETURN 0;

    END;

	

  IF @I_Sender ='ReAffirm'
  BEGIN
   		IF EXISTS (
   			SELECT 1
   			FROM dbo.Interface_MOInStorage
   			WHERE Interface_MOInStorageId = @I_PKid AND ExecStatus = 9
   		)
   		BEGIN
   			SET @I_ReturnMessage = 'ServerMessage:当前工单不允许提交SAP入库，请联系管理员!';
   			RETURN 1;
   		END;
   		

		-- 不需要再次去确认MO, MO完工数量在预入库时已经扣除  Modify by Wang AL 2019.05.25
	   IF @I_OrBitUserName  IN ('YF1002', '1001714')
	   BEGIN
	     EXEC SysGetObjectPKId
            '' ,
            'Interface_MOInStorage' ,
            @Interface_MOInStorageId OUTPUT;   

        UPDATE  Interface_MOInStorage
        SET     ExecStatus = 0, ModifyDate = GETDATE(), Rxml = '', Msg = '重新确认',LGORT = IIF(ISNULL(@LGORT,'') ='',LGORT,@LGORT),
                Remarks = RTRIM(Remarks) + '/' + @I_PKid, Interface_MOInStorageId = @Interface_MOInStorageId
        WHERE   ExecStatus IN('0','2', '5') AND Interface_MOInStorageId = @I_PKid;

		UPDATE  dbo.PredictInStorage
        SET     Remark=@Remark
        WHERE   PredictInStorageId = @I_ParentPKId;;
        SET @I_ReturnMessage = 'ServerMessage:重新入库确认成功!请稍等几分钟,系统更新到SAP后再操作!';

	   END
	   ELSE
	   BEGIN
        EXEC SysGetObjectPKId
            '' ,
            'Interface_MOInStorage' ,
            @Interface_MOInStorageId OUTPUT;   

        UPDATE  Interface_MOInStorage
        SET     ExecStatus = 0, ModifyDate = GETDATE(), Rxml = '', Msg = '重新确认',
		        LGORT = IIF(ISNULL(@LGORT,'') ='',LGORT,@LGORT),
                Remarks = RTRIM(Remarks) + '/' + @I_PKid, Interface_MOInStorageId = @Interface_MOInStorageId
        WHERE   ExecStatus in ('5','2') AND Interface_MOInStorageId = @I_PKid;
		UPDATE  dbo.PredictInStorage
        SET     Remark=@Remark,UserId=@I_OrBitUserId
        WHERE   PredictInStorageId = @I_ParentPKId;
        SET @I_ReturnMessage = 'ServerMessage:重新入库确认成功!请稍等几分钟,系统更新到SAP后再操作!';


        RETURN 0;	
		END
	  END
		-- 在当前工单不够扣的情况 下， 才会继续下一步
		--获取入库数量不足的工单
  --      INSERT  INTO @MoTemp
  --              SELECT  MOId, MOName, ISNULL(MOQtyRequired, 0), ISNULL(MOQtyDone, 0)
  --              FROM    MO
  --              WHERE   SOName = @SoName AND ISNULL(MOQtyRequired, 0) > ISNULL(MOQtyDone, 0) AND MOERPStatus = '已释放' AND ProductId = @ProductId AND MOName != @MoName
  --              ORDER BY MOName;

  --      SELECT  @moid = '', @MoName = '';
  --      DECLARE cursor4 CURSOR
  --      FOR
  --      SELECT  moid, Moname, MOQtyRequired, MOQtyDone
  --      FROM    @MoTemp;
  --      OPEN cursor4; 
  --      FETCH NEXT FROM cursor4 
		--INTO @moid, @MoName, @MOQtyRequired, @MOQtyDone;
  --      WHILE @@FETCH_STATUS = 0
  --      BEGIN 
  --          IF @MOQtyRequired >= @MOQtyDone + @InStorageQty
  --          BEGIN
  --      EXEC SysGetObjectPKId
  --                  '' ,
  --                  'Interface_MOInStorage' ,
  --                  @Interface_MOInStorageId OUTPUT;   
  --              INSERT  INTO Interface_MOInStorage ( Interface_MOInStorageId, PredictInStorageId, MOName, MoveType,
  --                                                   InStorageQty, ModifyDate, CreateDate )
  --              VALUES  ( @Interface_MOInStorageId, @I_ParentPKId, @MoName, '101', @InStorageQty, GETDATE(), GETDATE() );
  --              BREAK;
  --          END;
  --          ELSE
  --          BEGIN
  --              EXEC SysGetObjectPKId
  --                  '' ,
  --                  'Interface_MOInStorage' ,
  --                  @Interface_MOInStorageId OUTPUT;   
  --              INSERT  INTO Interface_MOInStorage ( Interface_MOInStorageId, PredictInStorageId, MOName, MoveType,
  --                                                   InStorageQty, ModifyDate, CreateDate )
  --              VALUES  ( @Interface_MOInStorageId, @I_ParentPKId, @MoName, '101', @MOQtyRequired - @MOQtyDone,
  --                        GETDATE(), GETDATE() );
				
  --              SET @InStorageQty = @InStorageQty - ( @MOQtyRequired - @MOQtyDone );	
					
  --          END;
  --          FETCH NEXT FROM cursor4 
		--	INTO @moid, @MoName, @MOQtyRequired, @MOQtyDone;
  --      END;
  --      CLOSE cursor4; 
  --      DEALLOCATE cursor4; 
		
  --      SET @I_ReturnMessage = 'ServerMessage:重新入库确认成功!请稍等几分钟,系统更新到SAP后再操作!';
  --  END;
  --  ELSE
  --  BEGIN
  --      SET @I_ReturnMessage = 'ServerMessage:没有需要入库确认的记录!请检查!';
  --  END;

    RETURN 0;

END;