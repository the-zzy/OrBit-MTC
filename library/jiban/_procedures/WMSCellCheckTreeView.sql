
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 22 2022  3:04PM>
-- Description:	为WMSCellCheck创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WMSCellCheckTreeView]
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
    DECLARE @Ordername VARCHAR(20)= '';
    DECLARE @SynDate DATETIME= NULL;
    DECLARE @syclce TABLE
        (
          WMSCellCheckID VARCHAR(12) ,
          CheckName VARCHAR(20) ,
          Boxsn VARCHAR(50) ,
          ProductDateCode VARCHAR(20) ,
          cellname VARCHAR(40) ,
          Productid VARCHAR(50) ,
          CreateDate DATETIME ,
          Operator VARCHAR(20),
          Resutl NVARCHAR(50) ,
          Sytype NVARCHAR(50) ,
          znum VARCHAR(200)
        );

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  *
        FROM    WMSCellCheck WITH ( NOLOCK )
        WHERE   WMSCellCheckID = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN

        SET @Ordername = '';
        SELECT  @Ordername = DeliveryDate, @SynDate = CreateDate
        FROM    DeliveryReceive WITH ( NOLOCK )
        WHERE   DeliveryReceiveid = @I_ParentPKId;


	
        DECLARE @LIST TABLE
            (
              Boxsn VARCHAR(50) ,
              Result NVARCHAR(30) ,
              qty INT
            );
        INSERT  INTO @LIST ( Boxsn, Result, qty )
                SELECT  Lotsn, Result, COUNT(1)
                FROM    dbo.WMSCellCheck WITH ( NOLOCK )
                WHERE   CheckName = 'CHK' + RTRIM(@Ordername)  AND ISNULL(Lotsn,'')<>'' AND LEN(Lotsn)>10
                GROUP BY Lotsn, Result;
		

        DECLARE @TempDelBoxSN TABLE ( BoxSN VARCHAR(100) );

        --INSERT  INTO @TempDelBoxSN ( BoxSN )
        --        SELECT  a.Boxsn
        --        FROM    @LIST a
        --        LEFT  JOIN dbo.WW_RMInventory b WITH ( NOLOCK ) ON b.BoxSN = a.Boxsn
        --        WHERE   b.BoxSN IS NULL;

        --DELETE  t1
        --FROM    dbo.WMSCellCheck t1
        --INNER JOIN @TempDelBoxSN t2 ON t2.BoxSN = t1.Lotsn;
   
        DECLARE @LIST2 TABLE ( Boxsn VARCHAR(50) );

        INSERT  INTO @LIST2 ( Boxsn )
                SELECT  Boxsn
                FROM    @LIST
                WHERE   Result = '不符';

        INSERT  INTO @syclce ( CheckName, Boxsn, cellname, Productid, CreateDate, Operator, Resutl, Sytype,
                               ProductDateCode, znum )
                SELECT DISTINCT
                        CheckName, Lotsn, a.Cellname, a.Productid AS Productname, CONVERT(CHAR, a.createDate, 23),
                        a.Operator, Result, SyType, a.ProductionDateCode, a.Znum
                FROM    WMSCellCheck a WITH ( NOLOCK )
                WHERE   CheckName = 'CHK' + @Ordername; 


			
			-- 这一句更新超级慢。 
        --UPDATE  a
        --SET     a.Productid = b.ProductId, a.ProductDateCode = b.ProductionDateCode
        --FROM    @syclce a
        --INNER JOIN dbo.WW_RMInventory b WITH ( NOLOCK ) ON b.BoxSN = a.Boxsn
        --WHERE   ISNULL(a.Productid, '') = '';  
		
		
		
   
        INSERT  INTO @syclce ( CheckName, Boxsn, cellname, Productid, CreateDate, Operator, Resutl, Sytype,
                               ProductDateCode, znum )
                SELECT DISTINCT
                        'CHK' + @Ordername, a.BoxSN, a.CellName, a.ProductId, @SynDate, '', '没有盘点到', '实物盘点',
                        a.ProductionDateCode, ''
                FROM    dbo.WW_RMInventory a WITH ( NOLOCK )
                INNER JOIN Cell c WITH ( NOLOCK ) ON c.CellName = a.CellName AND c.IsAGVCell = 1
                LEFT JOIN @syclce b ON b.Boxsn = a.BoxSN
                WHERE   b.Boxsn IS NULL AND a.IsIssueToPickingList = 0;


        SELECT DISTINCT
                CONVERT(CHAR, a.CreateDate, 23) '盘点日期', CheckName, Boxsn, cellname AS '库位', b.prdname AS Productname,
                a.ProductDateCode, Operator, Resutl '盘点结果', b.ProductDescription, a.znum AS '大盘点号'
        FROM    @syclce a
        INNER JOIN Product b WITH ( NOLOCK ) ON b.ProductId = a.Productid;

		 
        RETURN 0;
    END;	


END;










