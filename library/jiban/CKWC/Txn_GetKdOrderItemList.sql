
-- =============================================
-- Author:		<Wang RT>
-- Create date: <2021.04.28>
-- Description:	获取散件订单组件明细
-- =============================================
CREATE PROCEDURE [dbo].[Txn_GetKdOrderItemList]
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
    @MatIssueNo NVARCHAR(50) = '' ,
    @WeightBoxsn NVARCHAR(50) = '' ,
    @Operator VARCHAR(20) = '',
	@BrazilMatIssueId VARCHAR(12)='',
	@BoxWeight  VARCHAR(20)='0.0'
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF @I_Sender = 'CheckOperator'
    BEGIN
		
        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.PersonInfo
                        WHERE   PersonNumber = @Operator AND IsActivity = 1 )
        BEGIN
            SELECT  '' AS Operator;
            SET @I_ReturnMessage = 'ServerMessage:操作员工号不存在请检查！';
            SET @I_ExceptionFieldName = 'Operator';
            RETURN -1;
        END;
        SET @I_ExceptionFieldName = 'OrderName';
        RETURN 0;
    END;

    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.BrazilMatIssue
                    WHERE   BrazilMatIssueId = @BrazilMatIssueId )
    BEGIN
        SELECT  '' AS MatIssueNo;
        SET @I_ReturnMessage = 'ServerMessage:订单号不存在请检查！';
        SET @I_ExceptionFieldName = 'MatIssueNo';
        RETURN -1;
    END;

    IF @I_Sender = 'GetKdOrderItem'
    BEGIN
       SELECT a.CKDPackingBoxId,a.BoxSN,b.BoxType,b.BoxTypeDesc,e.ProductName,c.lotqty,a.UnitNet,a.GrossWT,a.TotalNet FROM dbo.CKDPackingBox a
		 INNER JOIN dbo.KDBoxType b ON b.KDBoxTypeId = a.KDBoxTypeid
		 INNER JOIN (SELECT CKDPackingBoxID,ProductID,SUM(lotqty) AS lotqty  FROM dbo.CKDPacking 
		  WHERE BrazilMatIssuedId = @BrazilMatIssueId GROUP BY CKDPackingBoxID,ProductID) c ON c.CKDPackingBoxID = a.CKDPackingBoxId
		 LEFT JOIN productroot e ON e.DefaultProductId = c.ProductID
		 WHERE a.BrazilMatIssueId = @BrazilMatIssueId

        RETURN 0;
    END; 

    IF @I_Sender = 'GetKdOrderItem2'
    BEGIN
	    IF ISNULL(@BoxWeight,'')='' 
		   SET @BoxWeight ='0.0'

	    IF CONVERT(DECIMAL(18,4),ISNULL(@BoxWeight,'')) = 0
		BEGIN	

        SELECT a.CKDPackingBoxId,a.BoxSN,b.BoxType,b.BoxTypeDesc,e.ProductName,c.lotqty,a.UnitNet,a.GrossWT,a.TotalNet FROM dbo.CKDPackingBox a
		 INNER JOIN dbo.KDBoxType b ON b.KDBoxTypeId = a.KDBoxTypeid
		 INNER JOIN (SELECT CKDPackingBoxID,ProductID,SUM(lotqty) AS lotqty  FROM dbo.CKDPacking 
		  WHERE BrazilMatIssuedId = @BrazilMatIssueId GROUP BY CKDPackingBoxID,ProductID) c ON c.CKDPackingBoxID = a.CKDPackingBoxId
		 LEFT JOIN productroot e ON e.DefaultProductId = c.ProductID
		 WHERE a.BrazilMatIssueId = @BrazilMatIssueId

		   SELECT '' AS WeightBoxsn,'' AS HBOXSN
		   SET @I_ReturnMessage ='ServerMessage: 请先输入去皮的重量'
		   SET @I_ExceptionFieldName ='BoxWeight'
		   RETURN -1
		END



         SELECT a.CKDPackingBoxId,a.BoxSN,b.BoxType,b.BoxTypeDesc,e.ProductName,c.lotqty,a.UnitNet,a.GrossWT,a.TotalNet FROM dbo.CKDPackingBox a
		 INNER JOIN dbo.KDBoxType b ON b.KDBoxTypeId = a.KDBoxTypeid
		 INNER JOIN (SELECT CKDPackingBoxID,ProductID,SUM(lotqty) AS lotqty  FROM dbo.CKDPacking 
		  WHERE BrazilMatIssuedId = @BrazilMatIssueId GROUP BY CKDPackingBoxID,ProductID) c ON c.CKDPackingBoxID = a.CKDPackingBoxId
		 LEFT JOIN productroot e ON e.DefaultProductId = c.ProductID
		 WHERE a.BrazilMatIssueId = @BrazilMatIssueId
		SELECT DISTINCT b.ProductName,@WeightBoxsn AS HBoxsn,'0.0' AS gWeight FROM dbo.CKDPacking a
		    INNER JOIN productroot b ON b.DefaultProductId = a.ProductID WHERE  a.CKDBoxSN = @WeightBoxsn
        RETURN 0;
    END;

    RETURN 0;
END;





--SELECT * FROM dbo.CKDPackingBox WHERE boxsn ='GBR0120200106001_S002'





















