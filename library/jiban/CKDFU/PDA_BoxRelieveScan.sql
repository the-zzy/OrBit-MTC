--exec PDA_KDPalletScan02
--@I_Sender = 'PalletQtyShow',
--@PalletSN='PZZ213000063200002'
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2019.12.10>
-- Description:	散件装栈扫描
-- =============================================
CREATE PROCEDURE [dbo].[PDA_BoxRelieveScan]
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
    @I_Parameter NVARCHAR(100) = '' ,      --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @Operator NVARCHAR(50) = '' ,
    @CkdBoxSN NVARCHAR(50) = '' ,
    @ScanSn NVARCHAR(50) = '' ,
    @ScanStr NVARCHAR(MAX) = '' ,
    @IsUnBindPallet BIT = 0,
    @IsUnBindMatIssue BIT = 0
AS
    BEGIN
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	
        DECLARE @Enter NVARCHAR(50)= '';
        DECLARE @MOId NCHAR(12)= '';
        DECLARE @MOName NVARCHAR(50)= '';
        DECLARE @LGORT NVARCHAR(50)= '';
        DECLARE @KDShipPalletScanId NVARCHAR(50)= '';
        DECLARE @KDShipPalletScanItemId NVARCHAR(50)= '';
        DECLARE @ProductName NVARCHAR(50)= '';
        DECLARE @SONameQty INT= 0;
        DECLARE @PalletSNQty INT= 0;
        DECLARE @NowDate DATETIME= CONVERT(NVARCHAR, GETDATE(), 23);
        DECLARE @PalletSN VARCHAR(50);
		DECLARE @BrazilMatIssuedId CHAR(12);


        IF @I_Sender = 'BoxRelieveScanShow'
        BEGIN
            IF NOT EXISTS ( SELECT TOP 1
                                    1
                            FROM    dbo.PersonInfo
                            WHERE   PersonNumber = @Operator
                                    AND IsActivity = 1 )
                BEGIN
                    SET @I_ReturnMessage = 'ServerMessage:请输入有效的操人员工号'
                        + @Enter;
                    RETURN -1;
                END;
            SELECT  PersonName AS PersonName
            FROM    dbo.PersonInfo
            WHERE   PersonNumber = @Operator;
            RETURN 0;
        END;
       
        IF NOT EXISTS ( SELECT TOP 1
                                1
                        FROM    dbo.CKDPackingBox
                        WHERE   boxsn = @ScanSn )
            AND ISNULL(@CkdBoxSN, '') = ''
        BEGIN
            SELECT  '' AS CKDBOXSN ,
                    '' AS Scansn;
            SET @I_ReturnMessage = 'ServerMessage:请输入要解绑箱号' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSn';
            RETURN -1;
        END;
	
	--add by LZH 2023.08.13 解绑栈板
        IF @IsUnBindPallet = 1
            BEGIN				
                IF NOT EXISTS ( SELECT  1
                                FROM    dbo.CKDPackingBox
                                WHERE   BoxSn = @ScanSn
                                        AND IsCancel = 0
                                        AND ISNULL(KDPalletInfoId, '') <> '' )
                BEGIN
                    SELECT  '' AS CKDBOXSN ,
                            '' AS Scansn ,
                            '' AS ScanStr;
                    SET @I_ReturnMessage = 'ServerMessage:该箱号没有绑定栈板，请检查！';
                    SET @I_ExceptionFieldName = 'ScanSn';
                    RETURN -1;
                END;
		
                SELECT  @PalletSN = b.PalletSN
                FROM    dbo.CKDPackingBox a
                        INNER JOIN dbo.KDPalletInfo b ON a.KDPalletInfoId = b.KDPalletInfoId
                WHERE   BoxSn = @ScanSn;
		
                UPDATE  dbo.CKDPackingBox
                SET     KDPalletInfoId = ''
                WHERE   BoxSn = @ScanSn;
                UPDATE  dbo.ShipPallet
                SET     BoxSn = BoxSN + '_bak' ,
                        IsCancel = 1
                WHERE   PalletSN = @PalletSN
                        AND BoxSN = @ScanSn;
	
                SELECT  '' AS CKDBOXSN ,
                        '' AS Scansn ,
                        '' AS ScanStr;
                SET @I_ReturnMessage = 'ServerMessage:箱号[' + @ScanSn
                    + ']解绑栈板[' + @PalletSN + ']成功!';
                RETURN 0;
            END;
	
	
        DECLARE @cnt INT = 0;
        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.CKDPackingBox
                    WHERE   boxsn = @ScanSn )
        BEGIN
            IF ISNULL(@ScanStr, '') = ''
                SET @ScanStr = RTRIM(@ScanSn);
            ELSE
                SET @ScanStr = RTRIM(@ScanStr) + ';' + @ScanSn;
            SELECT  @ScanSn AS CKDBOXSN ,
                    '' AS Scansn ,
                    @ScanStr AS ScanStr;
            SELECT  @cnt = COUNT(parameter_Value)
            FROM    dbo.ConvertParameterToTable(@ScanStr, ';')
            WHERE   ISNULL(parameter_Value, '') <> ''; 
            IF @cnt <= 2
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:请输入要解绑的批号'
                    + @Enter;
                SET @I_ExceptionFieldName = 'ScanSn';
                RETURN 0;
            END;
        END;
        IF ISNULL(@CkdBoxSN, '') = ''
        BEGIN
            SELECT  '' AS Scansn;
            SET @I_ReturnMessage = 'ServerMessage:请输入要解绑的箱号' + @Enter;
            SET @I_ExceptionFieldName = 'ScanSn';
            RETURN -1;
        END;
	
        CREATE TABLE #isslotsn
            (
              lotsn VARCHAR(50) ,
              boxsn VARCHAR(50) ,
              objectid VARCHAR(12) ,
              pickinglistName NVARCHAR(50) ,
              lotqty DECIMAL(18, 4) ,
              productid VARCHAR(12) ,
              BrazilMatIssuedId VARCHAR(12) ,
              PickingListid VARCHAR(12) ,
              CKDPackingBoxId VARCHAR(12) ,
              CKDBOXSN VARCHAR(50)
            );
           
        IF @IsUnBindMatIssue = 0
        BEGIN
        	IF @cnt = 3
	        BEGIN
	            INSERT  INTO #isslotsn
	                    ( lotsn ,
	                      boxsn ,
	                      productid
	                    )
	                    SELECT  lotsn ,
	                            b.MBoxSN ,
	                            b.ProductId
	                    FROM    CKDPacking b
	                    WHERE   ISNULL(b.lotqty, 0) > 0
	                            AND b.ckdboxsn = @CkdBoxSN;
	        END;
	        ELSE
	        BEGIN
	            IF LEFT(@ScanSn, 1) = 'B'
	            BEGIN
	                IF EXISTS ( SELECT TOP 1
	                                    1
	                            FROM    dbo.WW_RMInventory
	                            WHERE   boxsn = @ScanSn
	                                    AND IsIssueToPickingList = 0 )
	                BEGIN
	                    SET @I_ReturnMessage = 'ServerMessage：箱号：'
	                        + @ScanSn + '部份批号没出库，不能按箱入！';
	                    SET @I_ExceptionFieldName = 'ScanSN';
	                    RETURN -1;
	                END;
	                INSERT  INTO #isslotsn
	                        ( lotsn ,
	                          boxsn ,
	                          productid
	                        )
	                        SELECT  lotsn ,
	                                boxsn ,
	                                productid
	                        FROM    dbo.WW_RMInventory
	                        WHERE   boxsn = @ScanSn
	                                AND IsCancel = 0;
	            END; 
	            ELSE
	            BEGIN
	                INSERT  INTO #isslotsn
	                        ( lotsn ,
	                          boxsn ,
	                          productid
	                        )
	                        SELECT  lotsn ,
	                                boxsn ,
	                                productid
	                        FROM    dbo.WW_RMInventory
	                        WHERE   lotsn = @ScanSn
	                                AND IsCancel = 0;
	            END;
	        END;
        END
        
        IF @IsUnBindMatIssue = 1
        BEGIN
        	--先解绑栈板再解绑批号
	        SELECT @BrazilMatIssuedId = BrazilMatIssuedId FROM dbo.CKDPacking WHERE CKDBoxSN = @ScanSn;
			UPDATE a
			SET a.BoxSN = a.BoxSN + '_bak', a.IsCancel = 1
			FROM dbo.ShipPallet a
			INNER JOIN dbo.KDPalletInfo b ON a.PalletSN = b.PalletSN
			INNER JOIN dbo.CKDPackingBox c ON b.KDPalletInfoId = c.KDPalletInfoId
			WHERE c.BrazilMatIssueId = @BrazilMatIssuedId AND ISNULL(c.KDPalletInfoId, '') <> ''
			
			UPDATE dbo.CKDPackingBox SET KDPalletInfoId = '' 
			WHERE BrazilMatIssueId = @BrazilMatIssuedId AND ISNULL(KDPalletInfoId, '') <> ''
			
			INSERT  INTO #isslotsn
	                        ( lotsn ,
	                          boxsn ,
	                          productid
	                        )
	                        SELECT  a.lotsn ,
	                                a.boxsn ,
	                                a.productid
	                        FROM    dbo.WW_RMInventory a
	                        INNER JOIN dbo.CKDPacking b ON a.LotSN = b.LotSN
	                        WHERE b.BrazilMatIssuedId = @BrazilMatIssuedId AND a.IsCancel = 0;
        END
        
        
        IF ( SELECT COUNT(1)
             FROM   #isslotsn
           ) <= 0
        BEGIN
            INSERT  INTO #isslotsn
                    ( lotsn ,
                      boxsn ,
                      productid
                    )
                    SELECT  lotsn ,
                            '' ,
                            productid
                    FROM    dbo.BrazilMatIssueSplitLot
                    WHERE   lotsn = @ScanSn
                            AND IsCancel = 0;
        END;
        IF ( SELECT COUNT(1)
             FROM   #isslotsn
           ) <= 0
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage：箱号：' + @ScanSn
                + '没有找到已入栈的批次号！';
            SET @I_ExceptionFieldName = 'ScanSN';
            RETURN -1;
        END;

        IF @IsUnBindMatIssue = 0
        BEGIN
        	UPDATE  a
	        SET     a.lotqty = b.lotqty ,
	                a.BrazilMatIssuedId = b.BrazilMatIssuedId ,
	                a.CKDPackingBoxId = b.CKDPackingBoxId ,
	                a.CKDBOXSN = b.CKDBOXSN
	        FROM    #isslotsn a
	                INNER JOIN dbo.CKDPacking b ON b.lotsn = a.lotsn
	                                               AND ISNULL(b.lotqty, 0) > 0
	                                               AND b.CKDBOXSN = @CkdBoxSN;
        END
        ELSE
        BEGIN
        	UPDATE  a
	        SET     a.lotqty = b.lotqty ,
	                a.BrazilMatIssuedId = b.BrazilMatIssuedId ,
	                a.CKDPackingBoxId = b.CKDPackingBoxId ,
	                a.CKDBOXSN = b.CKDBOXSN
	        FROM    #isslotsn a
	                INNER JOIN dbo.CKDPacking b ON b.lotsn = a.lotsn
	                                               AND ISNULL(b.lotqty, 0) > 0;
        END
        
        
        
	   
        DELETE  #isslotsn
        WHERE   ISNULL(BrazilMatIssuedId, '') = '';

        DELETE  FROM #isslotsn
        WHERE   lotqty <= 0;
		
        IF NOT EXISTS ( SELECT  1
                        FROM    #isslotsn )
        BEGIN
            SELECT  '' AS ScanSn;
            SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}没有找到已做绑定箱号的批号';
            SET @I_ExceptionFieldName = 'ScanSn';
            RETURN -1;
        END;
	--- 还原数据
        UPDATE  a
        SET     a.usedqty = 0 ,
                a.CKDPackingBoxid = ''
        FROM    PickingListItemLot a
                INNER JOIN #isslotsn b ON b.lotsn = a.lotsn
                                          AND a.moid = b.BrazilMatIssuedId
        WHERE   a.PickingListType = 'BR'; 

	--alter table  BrazilMatIssueSplitLot add CKDPackingBoxid varchar(12) default ''

        UPDATE  a
        SET     a.useqty = 0 ,
                a.CKDPackingBoxid = ''
        FROM    BrazilMatIssueSplitLot a
                INNER JOIN #isslotsn b ON b.lotsn = a.lotsn
                                          AND a.CKDPackingBoxid = b.BrazilMatIssuedId;

        DECLARE @I INT = 0;

	 	--- 保存出库记录
        DECLARE @lotsn TABLE
            (
              id INT IDENTITY(1, 1) ,
              lotsn VARCHAR(30) ,
              objectid VARCHAR(12)
            );
        INSERT  INTO @lotsn
                ( lotsn
                )
                SELECT DISTINCT
                        lotsn
                FROM    #isslotsn;

	 ---生成IDKEY
        SELECT  @I = MAX(id)
        FROM    @lotsn;


        DECLARE @idobject TABLE
            (
              id INT ,
              objectid VARCHAR(12)
            );
        INSERT  INTO @idobject
                ( id ,
                  objectid
                )
                EXEC dbo.SysGetObjectPKIdBatch @ObjectId = '',
                    @ObjectName = N'CKDPackingHis', @RowCount = @I;  

  
        UPDATE  a
        SET     a.objectid = b.objectid
        FROM    @lotsn a
                INNER JOIN @idobject b ON b.id = a.id; 

        UPDATE  a
        SET     a.objectid = b.objectid
        FROM    #isslotsn a
                INNER JOIN @lotsn b ON b.lotsn = a.lotsn; 
	--- 保存
	  	
        INSERT  INTO dbo.CKDPackinghis
                ( CKDPackinghisId ,
                  CKDBoxSN ,
                  MBoxSN ,
                  BrazilMatIssuedId ,
                  LotId ,
                  LotSN ,
                  ProductID ,
                  LotQty ,
                  CreateDate ,
                  ReferenId
                )
                SELECT  a.objectid ,
                        CKDBOXSN ,
                        a.boxsn ,
                        a.BrazilMatIssuedId ,
                        '' ,
                        a.lotsn ,
                        a.productid ,
                        a.lotqty ,
                        GETDATE() ,
                        ''
                FROM    #isslotsn a;

        DELETE  a
        FROM    dbo.CKDPacking a
                INNER JOIN #isslotsn b ON b.lotsn = a.LotSN
                                          AND a.CKDBoxSN = b.CKDBOXSN
                                          AND b.BrazilMatIssuedId = a.BrazilMatIssuedId;

        UPDATE  a
        SET     a.moid = '' ,
                a.UsedQty = 0
        FROM    dbo.PickingListItemLot a
                INNER JOIN #isslotsn b ON b.lotsn = a.lotsn
                                          AND b.CKDPackingBoxId = a.CKDPackingBoxID;
	

        IF @IsUnBindMatIssue = 0
	        SET @I_ReturnMessage = 'ServerMessage:批号解除成功 [' + @CkdBoxSN + '] 成功!'
	            + @Enter;
	    ELSE
	    	SET @I_ReturnMessage = 'ServerMessage:发料计划单批号解除成功成功!'
	            + @Enter;
        SELECT  '' AS palletSN ,
                '' AS Qty ,
                '' AS Scansn;
        SET @I_ExceptionFieldName = 'ScanSn';
        RETURN 0;
    END;