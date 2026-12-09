-- =============================================
-- Author:		<Billy>
-- Create date: <2020-07-06>
-- Description:	创建库位范围
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Cell_CreateAGVCell_DoMethod]
    @I_Sender NVARCHAR(200) = '' ,                    --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,      --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,                     --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,                --插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,             --过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,                    --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,             --用户名
    @I_ResourceId CHAR(12) = '' ,                     --资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,              --资源名
    @I_PKId CHAR(12) = '' ,                           --主键
    @I_ParentPKId CHAR(12) = '' ,                     --父级主键
    @I_Parameter NVARCHAR(500) = '' ,                   --插件参数
--以上变量为服务固定接口参数，必须在每一个过程中实现。
    @CellNameLft NVARCHAR(50) = '' ,
    @CellType VARCHAR(10) = '' ,
    @MainBeginNO INT = 0 ,
    @MainEndNO INT = 0 ,
    @LayerBeginNO INT = 0 ,
    @LayerEndNO INT = 0 ,
    @LocBeginNO INT = 0 ,
    @LocEndNO INT = 0,
	@CellArea VARCHAR(10) = '',
	@IsSpiltBox NVARCHAR(5)=''

--用户变量结束
AS
BEGIN
    -- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    --执行SaveData,注意：以下过程必须根据业务的需求进行调整
    --如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

    BEGIN TRY
	--获取登陆用户的工厂和部门
        DECLARE @FactoryId CHAR(12) ,
            @DivisionId CHAR(12);
        SELECT  @FactoryId = FactoryId, @DivisionId = DivisionId
        FROM    SysUser
        WHERE   UserId = @I_OrBitUserId;

        DECLARE @CellId CHAR(12);
        DECLARE @CellName NVARCHAR(50);
        DECLARE @CellDescription NVARCHAR(200);
        DECLARE @CellNumber CHAR(3);
		DECLARE @PKlist TABLE(pkid VARCHAR(12))

        DECLARE @LightControlId CHAR(12);
        DECLARE @LightControlBarCode NVARCHAR(50);
		DECLARE @cnt INT =0

        DECLARE @LightControlItemId CHAR(12);
        DECLARE @ItemNumber CHAR(3);
        DECLARE @LCSint INT;
        DECLARE @AGVType CHAR(1)=''
        DECLARE @TCellNameLft NVARCHAR(50) = '';

		IF @I_Sender ='ModemChange'
		BEGIN
		   SELECT @AGVType = AGVType FROM dbo.AGVCAR  
          UPDATE dbo.AGVCAR SET AGVType = IIF(AGVType ='U','D','U') WHERE Siteid = 'SIT10000000N'
		  SET @I_ReturnMessage ='ServerMessage;AGV 车号模式由[' + IIF(@AGVType ='D','下储变成上储','上储变成下储') + '成功'
		  RETURN 0
		end

		IF @I_Sender ='CellIsSplitBoxDefine'
		BEGIN
		   IF ISNULL(@I_Parameter,'') =''
		     SET @I_Parameter = RTRIM(@I_PKId)
		   INSERT INTO @PKlist
		           ( pkid )
			SELECT RTRIM(parameter_Value) FROM dbo.ConvertParameterToTable(@I_Parameter,';') WHERE ISNULL(parameter_Value,'') <> ''
		    IF @IsSpiltBox NOT IN('尾数','整数')
			BEGIN
              SET @I_ReturnMessage = 'ServerMessage:选择储位类弄不对';
               RETURN -1;
			end
		   
		   IF not EXISTS(SELECT TOP 1 1 FROM @PKlist)
		   BEGIN
               SET @I_ReturnMessage = 'ServerMessage:没有选到要更新的储位';
               RETURN -1;
		   end
		   UPDATE  a SET a.IsSpiltBox = CASE WHEN @IsSpiltBox ='尾数' THEN '1' WHEN @IsSpiltBox ='整数' THEN '0' end  FROM cell a
		      INNER JOIN @PKlist b ON b.pkid = a.CellId
		    SELECT @cnt = COUNT(1) FROM @PKlist

			 SET @I_ReturnMessage = 'ServerMessage:' + RTRIM(CAST(@cnt AS CHAR)) + '个储位更新成' + @IsSpiltBox  + '储位';
        
		  RETURN 0
		end




		IF @I_Sender ='CellAreaDefine'
		BEGIN
           IF ISNULL(@I_PKId,'') =''
		   BEGIN
		       SET @I_ReturnMessage = 'ServerMessage:请选择要变更的货架号';
               RETURN -1;
		   end
		   IF NOT EXISTS(SELECT TOP 1 1 FROM cell WHERE cellid = @I_PKId AND IsAGVCell = 1)
		   BEGIN
                SET @I_ReturnMessage = 'ServerMessage:请选择的货架号，不是AGV货架，请检查';
                RETURN -1;
		   END
		   SELECT TOP 1 @CellNameLft = LEFT(CellName,LEN(CellName)- 4) FROM CELL WHERE CellId = @I_PKId
		   IF NOT EXISTS(SELECT TOP 1 1 FROM cell WHERE CellName LIKE @CellNameLft + '%' AND IsAGVCell = 1)
		   BEGIN
              SET @I_ReturnMessage = 'ServerMessage:找不到要定义的清单';
                RETURN -1;
		   END
		   UPDATE cell SET CellType = RTRIM(@CellArea) WHERE CellName LIKE @CellNameLft + '%' AND IsAGVCell = 1
           
           SET @I_ReturnMessage = 'ServerMessage:AGV 区域定义完成';
		   RETURN 0
		end

	   IF ISNULL(@CellNameLft,'')='' OR ISNULL(@CellType,'') =''
	   BEGIN
         SET @I_ReturnMessage = 'ServerMessage:没有输入楼层，和货加类别，请检查';
	     RETURN -1
	   end

	   
        DECLARE @LightControlItem TABLE
            (
              LightControlItemId CHAR(12) ,
              LightControlId CHAR(12) ,
              ItemNumber CHAR(3) ,
              CreateUser NVARCHAR(50) ,
              CreateDate DATETIME DEFAULT GETDATE() ,
              ModifyUser NVARCHAR(50) ,
              ModifyDate DATETIME DEFAULT GETDATE()
            );

        DECLARE @CellTempTable TABLE
            (
              CellId CHAR(12) ,
              CellName NVARCHAR(30) ,
              CellDescription NVARCHAR(50) ,
              FactoryId CHAR(12) ,
              DivisionId CHAR(12) ,
              WorkcenterId CHAR(12) ,
              IsAllProduct BIT ,
              IsSingleProduct BIT ,
              IPAddress NVARCHAR(50) ,
              LightControlItemId CHAR(12) ,
              IsActivity BIT ,
              IsSpiltBox NVARCHAR(20) ,
              IsMobileCell BIT ,
              Cellhead VARCHAR(20) ,
              CellCol INT ,
              CellRow INT ,
              AGVSite VARCHAR(10) ,
              CreateDate DATETIME DEFAULT GETDATE()
            );

		



        DECLARE @Cell_Item TABLE
            (
              CellNumber NVARCHAR(50) ,
              ItemNumber NVARCHAR(50)
            );

        DECLARE @LayerNO INT = 0;
        DECLARE @LocNo INT = 0;
        DECLARE @MainNO INT = 0;
        SET @MainNO = @MainBeginNO;
        WHILE ( @MainNO <= @MainEndNO )
        BEGIN		
            SET @LayerNO = @LayerBeginNO;
            WHILE ( @LayerNO <= @LayerEndNO )
            BEGIN
                SET @LocNo = @LocBeginNO;
                WHILE ( @LocNo <= @LocEndNO )
                BEGIN
                    SET @CellId = '';
                    SET @CellName = '';
                    SET @CellDescription = '';
                    SET @CellNumber = '';
                    SET @LightControlId = '';
                    SET @LightControlBarCode = '';
                    SET @LightControlItemId = '';
                    SET @ItemNumber = '';
                    SET @LCSint = 0;			

			--生成库位编码
                    SET @CellName = RTRIM(LTRIM(@CellNameLft))+ RTRIM(@CellType) + RIGHT('000' + CAST(@MainNO AS NVARCHAR(3)), 3) + RIGHT('00' + CAST(@LayerNO AS NVARCHAR(3)),
                                                                                                        2) + RIGHT('00' + CAST(@LocNo AS NVARCHAR(2)),
                                                                                                        2) ;
                    SET @CellDescription = '1栋2楼' + RTRIM(@CellNameLft) + RIGHT('000' + CAST(@MainNO AS NVARCHAR(3)), 3) + RIGHT('00' + CAST(@LayerNO AS NVARCHAR(2)),
                                                                                                        2) + RIGHT('00' + CAST(@LocNo AS NVARCHAR(2)),
                                                                                                        2) + '货位号' + RTRIM(@CellType) + '类';
			
			--生成货架号
                    SET @CellNumber = RIGHT('000' + CAST(@LayerEndNO AS NVARCHAR(3)), 3);

		--PRINT @CellName
			
			--判断写入库位
                    SELECT  @CellId = CellId
                    FROM    Cell
                    WHERE   CellName = @CellName;
                    IF ISNULL(@CellId, '') = ''
                    BEGIN
                        EXEC SysGetObjectPKId
                            @ObjectId = '' ,
                            @ObjectName = N'Cell' ,
                            @PKID = @CellId OUTPUT; 
                    END;
                    INSERT  INTO @CellTempTable ( CellId, CellName, CellDescription, FactoryId, DivisionId, WorkcenterId,
                                                  IsAllProduct, IsSingleProduct, IPAddress, LightControlItemId,
                                                  IsActivity, IsSpiltbox, IsMobileCell, CellRow, CellCol, AGVSite,
                                                  CreateDate, Cellhead )
                    VALUES  ( @CellId,                   -- CellId - char(12)
                              @CellName,                 -- CellName - nvarchar(30)
                              @CellDescription,          -- CellDescription - nvarchar(50)
                              @FactoryId,                -- FactoryId - char(12)
                              @DivisionId,               -- DivisionId - char(12)
                              '',                        -- WorkcenterId - char(12)
                              1,                         -- IsAllProduct - bit
                              1, N'',                       -- IPAddress - nvarchar(50)
                              @LightControlItemId, -- LightControlId - char(12)
                              1,                         -- IsActivity - bit
                              '正常',                         -- IsSpiltBox - bit
                              0, LEFT(RIGHT(@CellName, 4), 2), RIGHT(@CellName, 2), '', GETDATE(),
                              RTRIM(@CellNameLft) + RTRIM(@CellType) + RTRIM(@MainNO) );
                    SET @LocNo = @LocNo + 1;
                END;           
                SET @LayerNO = @LayerNO + 1;
            END;		
            SET @MainNO = @MainNO + 1;
        END;

		
	--SELECT * FROM @CellTempTable
	--RETURN 0
	

	--更新库位信息
	--if @IsMobileCell=1
        UPDATE  Cell
        SET     Cell.CellDescription = CTT.CellDescription, IsMobileCell = 0, IsSingleProduct = 1,
                LightControlItemId = CTT.LightControlItemId,IsAGVCell = 1
        FROM    Cell
        INNER JOIN @CellTempTable CTT ON CTT.CellId = Cell.CellId;

        INSERT  INTO Cell ( CellId, CellName, CellDescription, factoryid, Divisionid, WorkcenterId, IsAllProduct,
                            IsSingleProduct, IpAddress, LightControlItemId, IsActivity, IsSpiltBox, IsMobileCell, CellRow,
                            CellCol, AGVSite, CreateDate,IsAGVCell,CellHeader )
                SELECT  CellId, CellName, CellDescription, FactoryId, DivisionId, WorkcenterId, IsAllProduct,
                        IsSingleProduct, IPAddress, LightControlItemId, IsActivity, IsSpiltBox, IsMobileCell, CellRow,
                        CellCol, AGVSite, CreateDate,1,CAST(LEFT(RIGHT(cellname,7),3) AS INT)
                FROM    @CellTempTable
                WHERE   CellId NOT IN ( SELECT  CellId
                                        FROM    Cell );

	--UPDATE dbo.Cell SET CellHeader = 
	--	--dbo.Cell.CellHeader = CASE 
	--	--	WHEN ISNULL(1,0) = 0 THEN REPLACE(LEFT(Cell.CellName,CHARINDEX('_',dbo.Cell.CellName)-1 ),'/','') 
	--	--	WHEN ISNULL(1,0) = 1 THEN REPLACE(LEFT(Cell.CellName,CHARINDEX('_',dbo.Cell.CellName)-1 ),'/','')
	--	--	ELSE dbo.Cell.CellHeader end
	--WHERE EXISTS(
	--	SELECT 1
	--	FROM @CellTempTable AS TA
	--	WHERE TA.CellId = dbo.Cell.CellId
	--)

        SET @I_ReturnMessage = 'ServerMessage:库位生成完成!';
        RETURN 0;

    END TRY
    BEGIN CATCH

        SET @I_ReturnMessage = 'ServerMessage:' + CAST(ERROR_LINE() AS NVARCHAR(10)) + ',' + ERROR_MESSAGE();
        RETURN -1;


    END CATCH;
END;


--SELECT * FROM cell 







