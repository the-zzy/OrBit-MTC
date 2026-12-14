-- =============================================
-- Author:		<yf1002>
-- Create date: <11 11 2017  4:56PM>
-- Description:	为VendorDeliveryRes创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryResTreeView]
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

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @Divisionid NVARCHAR(12);
    DECLARE @ServicsDivisionid NVARCHAR(12);
    DECLARE @subuserid VARCHAR(12)= '';
    DECLARE @IsUpdate INT = 0;
		  DECLARE @90DayAgo date = DATEADD(DAY, -90, GETDATE());


    SELECT  @Divisionid = DivisionId
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId; 
	
    SELECT  @ServicsDivisionid = ServiceDivisionid
    FROM    Division
    WHERE   DivisionId = @Divisionid;

    --SELECT  @IsUpdate = 1
    --FROM    dbo.IQCCheckinLot a WITH ( NOLOCK )
    --INNER JOIN dbo.VendorDeliveryRes b WITH ( NOLOCK ) ON b.VendorDeliveryResID = a.VendorDeliveryresID
    --WHERE   a.IsSAP IN ( 1, 6 ) AND a.IsCheck = 1 AND ISNULL(ABS(a.CheckQty), 0) > 0 AND b.CreateDate > GETDATE() - 90
    --GROUP BY a.VendorDeliveryresID, b.SapReceivedqty
    --HAVING  ISNULL(b.SapReceivedqty, 0) <> SUM(ABS(a.CheckQty));

    --IF ( @IsUpdate > 0 )
    --BEGIN 

    --    DECLARE @TempInStock TABLE
    --        (
    --          VendorDeliveryresID VARCHAR(12) ,
    --          InQTY NUMERIC(18, 4)
    --        );
    --    INSERT  INTO @TempInStock ( VendorDeliveryresID, InQTY )
    --            SELECT  a.VendorDeliveryresID, SUM(ABS(a.CheckQty)) AS InQTY
    --            FROM    dbo.IQCCheckinLot a WITH ( NOLOCK )
    --            INNER JOIN dbo.VendorDeliveryRes b WITH ( NOLOCK ) ON b.VendorDeliveryResID = a.VendorDeliveryresID
    --            WHERE   a.IsSAP IN ( 1, 6 ) AND a.IsCheck = 1 AND ISNULL(ABS(a.CheckQty), 0) > 0 AND b.CreateDate > GETDATE() - 90
    --            GROUP BY a.VendorDeliveryresID, b.SapReceivedqty
    --            HAVING  ISNULL(b.SapReceivedqty, 0) <> SUM(ABS(a.CheckQty));

    --    UPDATE  b
    --    SET     b.SapReceivedqty = a.InQTY
    --    FROM    @TempInStock a
    --    INNER JOIN dbo.VendorDeliveryRes b ON b.VendorDeliveryResID = a.VendorDeliveryresID;

    --END; 

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行  0 点收中  6 处理完成 8 MRB待办 2 入库错误 5 入库完成
    BEGIN
        SELECT  a.VendorDeliveryResID, LEFT(Deliveryordername, 5) AS Vendorcode, a.Vendorname, a.DeliveryQty AS '计划数量',
                a.ReceivedQty, a.QcCheckqty AS '判定数量',
                CASE WHEN ISNULL(a.Status, '0') = '9' THEN '免检'
					 WHEN ISNULL(a.Status, '0') = '50' THEN '入库完成'
                     WHEN ISNULL(a.Status, '0') = '6' THEN '处理完成'
                     WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.DeliveryQty, 0) > 0 AND ISNULL(a.ReceivedQty,
                                                                                                        0) > 0
                     THEN '入库完成'
                     WHEN ISNULL(a.Status, '0') = '8' THEN 'MRB特办'
                     WHEN ISNULL(a.Status, '0') = '2' AND ISNULL(a.SapReceivedqty, 0) < ISNULL(a.ReceivedQty, 0)
                     THEN '入库错误'
                     WHEN ISNULL(a.DeliveryQty, 0) > ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '点收中'
                     WHEN ISNULL(a.DeliveryQty, 0) = ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '已报检'
                     WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0
                     THEN '检验完成'
                     WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0
                     THEN '部分检验'
                     WHEN ISNULL(a.ReceivedQty, 0) > 0 AND ISNULL(a.SapReceivedqty, 0) = 0 THEN '已报检'
                     WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0
                     THEN '点收完'
                END AS '状态',  
						--   case when a.IQCMove = 1 then '已报' else '未报' end as '送检',
                CONVERT(CHAR, a.CreateDate, 23) AS '送货日期', b.DivisionName, c.UserDescription,
                a.SapReceivedqty AS 'SAP入库数量',
                CASE WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YDZ]'
                     WHEN ISNULL(a.Status, '0') = '2' THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YEZ]'
                     WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0
                     THEN '[RowColor:YAZ]'
                     WHEN ISNULL(a.IQCMove, 0) = 1 THEN '[RowColor:Y5Z]'
                     WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:000]'
                END ColorControlId
        FROM    VendorDeliveryRes a WITH ( NOLOCK )
        LEFT JOIN dbo.Division b WITH ( NOLOCK ) ON ( b.DivisionId = a.Divisionid )
        LEFT JOIN dbo.SysUser c WITH ( NOLOCK ) ON ( c.UserId = a.Createuserid )
        WHERE   a.VendorDeliveryResID = @I_PKId
        ORDER BY a.CreateDate DESC;
        RETURN 0;
    END;
   
    IF @I_PlugInCommand = 'IQCRE'
    BEGIN
        SELECT  a.VendorDeliveryResID, CASE WHEN ISNULL(a.DeliveryType, '') = 'B102' THEN LEFT(a.Deliveryordername, 30)
                                            ELSE a.Deliveryordername
                                       END AS 参照号, a.Vendorname, a.DeliveryQty AS '计划数量', a.ReceivedQty,
                a.QcCheckqty AS '判定数量',
                CASE WHEN ISNULL(a.Status, '0') = '9' THEN '免检'
					 WHEN ISNULL(a.Status, '0') = '50' THEN '返检OK'
                     WHEN ISNULL(a.Status, '0') = '6' THEN '处理完成'
                     WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.DeliveryQty, 0) > 0 AND ISNULL(a.ReceivedQty,
                                                                                                        0) > 0
                     THEN '返检OK'
                     WHEN ISNULL(a.Status, '0') = '8' THEN 'MRB特办'
                     WHEN ISNULL(a.Status, '0') = '2' AND ISNULL(a.SapReceivedqty, 0) < ISNULL(a.ReceivedQty, 0)
                     THEN '返检NG'
                     WHEN ISNULL(a.rejectqty, 0) > 0 AND ISNULL(a.rejectqty, 0) <> ISNULL(a.ReceivedQty, 0) THEN '部分验退'
                     WHEN ISNULL(a.rejectqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.rejectqty, 0) > 0 THEN '全部验退'
                     WHEN ISNULL(a.DeliveryQty, 0) > ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '点收中'
                     WHEN ISNULL(a.DeliveryQty, 0) = ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '待返检'
                     WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0
                     THEN '检验完成'
                     WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0 THEN '待检'
                     WHEN ISNULL(a.ReceivedQty, 0) > 0 AND ISNULL(a.SapReceivedqty, 0) = 0 THEN '待返检'
                     WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0
                     THEN '点收完'
                END AS '状态',  
						-- case when a.IQCMove = 1 then '已报' else '未报' end as '送检', 
                CONVERT(CHAR, a.CreateDate, 23) AS '送货日期', a.SapReceivedqty + ISNULL(a.SrmPostQty, 0) AS 'SAP入库数量',
                b.DivisionName, c.UserDescription,
                CASE WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YDZ]'
                     WHEN ISNULL(a.Status, '0') = '2' THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YEZ]'
                     WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0
                     THEN '[RowColor:YAZ]'
                     WHEN ISNULL(a.IQCMove, 0) = 1 THEN '[RowColor:Y5Z]'
                     WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:000]'
                END ColorControlId
        FROM    VendorDeliveryRes a WITH ( NOLOCK )
        INNER JOIN dbo.SysUser c WITH ( NOLOCK ) ON ( c.UserId = a.Createuserid )
        LEFT JOIN dbo.Division b WITH ( NOLOCK ) ON ( b.DivisionId = a.Divisionid )
        WHERE   a.CreateDate > DATEADD(YEAR, -2, GETDATE()) -- AND a.Divisionid IN ( 'DIV10000000T' )
                AND a.Deliveryordername LIKE 'IQCReCheck%' AND IQCMove = 1
        ORDER BY a.CreateDate DESC;

        RETURN 0;
    END;

    IF @I_OrBitUserName IN ( 'YF1002', 'IT1003', '1001714', 'liaodm', '1001942', '1001570', 'hualei01', 'hualei02',
                             '1002731', '1002714', '1002603', 'CK1072', '1002877', '1002873', '2061399', '1003144','1003153' )
    BEGIN
      --  SELECT  a.VendorDeliveryResID, CASE WHEN ISNULL(a.DeliveryType, '') = 'B102' THEN LEFT(a.Deliveryordername, 30)
      --                                      ELSE a.Deliveryordername
      --                                 END AS 参照号, a.Vendorname, a.DeliveryQty AS '计划数量', a.ReceivedQty,
      --          a.QcCheckqty AS '判定数量',
      --          CASE WHEN ISNULL(a.Status, '0') = '9' THEN '免检'
      --               WHEN ISNULL(a.Status, '0') = '50' THEN '入库完成'
      --               WHEN ISNULL(a.Status, '0') = '6' THEN '处理完成'
      --               WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.DeliveryQty, 0) > 0 AND ISNULL(a.ReceivedQty,
      --                                                                                                  0) > 0
      --               THEN '入库完成'
      --               WHEN ISNULL(a.Status, '0') = '8' THEN 'MRB特办'
      --               WHEN ISNULL(a.Status, '0') = '2' AND ISNULL(a.SapReceivedqty, 0) < ISNULL(a.ReceivedQty, 0)
      --               THEN '入库错误'
      --               WHEN ISNULL(a.rejectqty, 0) > 0 AND ISNULL(a.rejectqty, 0) <> ISNULL(a.ReceivedQty, 0) THEN '部分验退'
      --               WHEN ISNULL(a.rejectqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.rejectqty, 0) > 0 THEN '全部验退'
      --               WHEN ISNULL(a.DeliveryQty, 0) > ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '点收中'
      --               WHEN ISNULL(a.DeliveryQty, 0) = ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '已报检'
      --               WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0
      --               THEN '检验完成'
      --               WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0 THEN '待检'
      --               WHEN ISNULL(a.ReceivedQty, 0) > 0 AND ISNULL(a.SapReceivedqty, 0) = 0 THEN '已报检'
      --               WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0
      --               THEN '点收完'
      --          END AS '状态',  
						---- case when a.IQCMove = 1 then '已报' else '未报' end as '送检', 
      --          CONVERT(CHAR, a.CreateDate, 23) AS '送货日期', a.SapReceivedqty + ISNULL(a.SrmPostQty, 0) AS 'SAP入库数量',
      --          b.DivisionName, c.UserDescription,
      --          CASE WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YDZ]'
      --               WHEN ISNULL(a.Status, '0') = '2' THEN '[RowColor:Y4Z]'
      --               WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YEZ]'
      --               WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0
      --               THEN '[RowColor:YAZ]'
      --               WHEN ISNULL(a.IQCMove, 0) = 1 THEN '[RowColor:Y5Z]'
      --               WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:000]'
      --          END ColorControlId
      --  FROM    VendorDeliveryRes a WITH ( NOLOCK )
      --  INNER JOIN dbo.SysUser c WITH ( NOLOCK ) ON ( c.UserId = a.Createuserid )
      --  LEFT JOIN dbo.Division b WITH ( NOLOCK ) ON ( b.DivisionId = a.Divisionid )
      --  WHERE   a.CreateDate > GETDATE() - 90 -- AND a.Divisionid IN ( 'DIV10000000T' )
      --          AND a.VendorDeliveryResID LIKE 'V%' AND LEFT(a.Deliveryordername, 10) <> 'IQCReCheck'
      --  ORDER BY a.CreateDate DESC;



;WITH base AS
(
    /* 第一步：只扫索引，快速拿到 90 天且 V% 的送货记录 */
    SELECT  v.VendorDeliveryResID,
            v.Deliveryordername,
            v.DeliveryType,
            v.Vendorname,
            v.DeliveryQty,
            v.ReceivedQty,
            v.QcCheckqty,
            v.SapReceivedqty,
            v.SrmPostQty,
            v.rejectqty,
            v.Status,
            v.IQCMove,
            v.CreateDate,
            v.Divisionid,
            v.Createuserid
    FROM dbo.VendorDeliveryRes v
    WHERE v.CreateDate >= @90DayAgo
      AND v.VendorDeliveryResID LIKE 'V%'
      AND LEFT(v.Deliveryordername, 10) <> 'IQCReCheck'
),
iq AS
(
    /* 第二步：一次性 GROUP BY 拿到 SAP 检验数量 */
    SELECT  VendorDeliveryresID,
            SUM(CheckQty) AS CheckQty_Sum
    FROM dbo.IQCCheckinLot
    WHERE IsSAP = 1
    GROUP BY VendorDeliveryresID
)
SELECT  b.VendorDeliveryResID,
        /* 参照号 */
        CASE WHEN b.DeliveryType = 'B102' THEN LEFT(b.Deliveryordername, 30)
             ELSE b.Deliveryordername END AS 参照号,
        b.Vendorname,
        b.DeliveryQty                                       AS 计划数量,
        b.ReceivedQty,
        b.QcCheckqty                                        AS 判定数量,
        /* 中文状态 */
        CASE
            WHEN b.Status = 9 THEN '免检'
            WHEN b.Status = 50 THEN '入库完成'
			 WHEN b.DeliveryQty = ISNULL(iq.CheckQty_Sum, 0) AND b.DeliveryQty > 0 THEN '入库完成'

            WHEN b.Status = 6 THEN '处理完成'
            WHEN b.Status = 8 THEN 'MRB特办'
            WHEN b.Status = 2 AND ISNULL(b.SapReceivedqty,0) < b.ReceivedQty THEN '入库错误'
           -- WHEN b.Status = 2 THEN '入库完成'
           
            WHEN b.rejectqty > 0 AND b.rejectqty < b.ReceivedQty THEN '部分验退'
            WHEN b.rejectqty >= b.ReceivedQty THEN '全部验退'
            WHEN b.DeliveryQty > b.ReceivedQty AND b.QcCheckqty = 0 THEN '点收中'
            WHEN b.DeliveryQty = b.ReceivedQty AND b.QcCheckqty = 0 THEN '已报检'
            WHEN b.QcCheckqty >= b.ReceivedQty AND b.ReceivedQty > 0 THEN '检验完成'
            WHEN b.QcCheckqty > 0 AND b.QcCheckqty < b.ReceivedQty THEN '待检'
            WHEN b.ReceivedQty > 0 AND b.SapReceivedqty = 0 THEN '已报检'
            WHEN b.ReceivedQty >= b.DeliveryQty AND b.ReceivedQty > 0 THEN '已报检' --点收完归于已报检
            ELSE '未知'
        END AS 状态,
        CONVERT(char(10), b.CreateDate, 23) AS 送货日期,
        b.SapReceivedqty + ISNULL(b.SrmPostQty, 0) AS SAP入库数量,
        d.DivisionName,
        u.UserDescription,
        /* 行颜色 */
        CASE
            WHEN b.SapReceivedqty >= b.DeliveryQty THEN '[RowColor:YDZ]'
            WHEN b.Status = 2 THEN '[RowColor:Y4Z]'
            WHEN b.QcCheckqty >= b.DeliveryQty THEN '[RowColor:YEZ]'
            WHEN b.QcCheckqty > 0 AND b.QcCheckqty < b.DeliveryQty THEN '[RowColor:YAZ]'
            WHEN b.IQCMove = 1 THEN '[RowColor:Y5Z]'
            WHEN b.ReceivedQty >= b.DeliveryQty THEN '[RowColor:000]'
            ELSE ''
        END AS ColorControlId
FROM base b
LEFT JOIN iq ON iq.VendorDeliveryresID = b.VendorDeliveryResID
LEFT JOIN dbo.Division d ON d.DivisionId = b.Divisionid
LEFT JOIN dbo.SysUser  u ON u.UserId = b.Createuserid
ORDER BY b.CreateDate DESC
OPTION (RECOMPILE);   -- 局部参数嗅探，防止 90 天数据量突变
        RETURN 0;
    END;

    IF LEFT(@I_OrBitUserName, 2) IN ( 'IQ', 'PZ' ) OR @I_OrBitUserId = 'SUR1000005EB'
    BEGIN
        SET @ServicsDivisionid = '';
        SELECT  @ServicsDivisionid = b.Divisionid
        FROM    dbo.SysUser a
        INNER JOIN dbo.Workcenter b ON b.SiteId = a.SiteId
        WHERE   a.UserName = @I_OrBitUserName;
        SELECT  a.VendorDeliveryResID, CASE WHEN ISNULL(a.DeliveryType, '') = 'B102' THEN LEFT(a.Deliveryordername, 10)
                                            ELSE a.Deliveryordername
                                       END AS 参照号, a.Vendorname, a.DeliveryQty AS '计划数量', a.ReceivedQty,
                a.QcCheckqty AS '判定数量',
                CASE WHEN ISNULL(a.Status, '0') = '9' THEN '免检'
					 WHEN ISNULL(a.Status, '0') = '5' THEN '入库完成'
                     WHEN ISNULL(a.Status, '0') = '6' THEN '处理完成'
                     WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.DeliveryQty, 0) > 0 AND ISNULL(a.ReceivedQty,
                                                                                                        0) > 0
                     THEN '入库完成'
                     WHEN ISNULL(a.Status, '0') = '8' THEN 'MRB特办'
                     WHEN ISNULL(a.Status, '0') = '2' AND ISNULL(a.SapReceivedqty, 0) < ISNULL(a.ReceivedQty, 0)
                     THEN '入库错误'
                     WHEN ISNULL(a.rejectqty, 0) > 0 AND ISNULL(a.rejectqty, 0) <> ISNULL(a.ReceivedQty, 0) THEN '部分验退'
                     WHEN ISNULL(a.rejectqty, 0) >= ISNULL(a.ReceivedQty, 0) THEN '全部验退'
                     WHEN ISNULL(a.DeliveryQty, 0) > ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '点收中'
                     WHEN ISNULL(a.DeliveryQty, 0) = ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '已报检'
                     WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0
                     THEN '检验完成'
                     WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0 THEN '待检'
                     WHEN ISNULL(a.ReceivedQty, 0) > 0 AND ISNULL(a.SapReceivedqty, 0) = 0 THEN '已报检'
                     WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0
                     THEN '已报检'
                END AS '状态',  
						-- case when a.IQCMove = 1 then '已报' else '未报' end as '送检', 
                CONVERT(CHAR, a.CreateDate, 23) AS '送货日期', a.SapReceivedqty + ISNULL(a.SrmPostQty, 0) AS 'SAP入库数量',
                b.DivisionName, c.UserDescription,
                CASE WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YDZ]'
                     WHEN ISNULL(a.Status, '0') = '2' THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YEZ]'
                     WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0
                     THEN '[RowColor:YAZ]'
                     WHEN ISNULL(a.IQCMove, 0) = 1 THEN '[RowColor:Y5Z]'
                     WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:000]'
                END ColorControlId
        FROM    VendorDeliveryRes a WITH ( NOLOCK )
        INNER JOIN dbo.SysUser c WITH ( NOLOCK ) ON ( c.UserId = a.Createuserid )
        LEFT JOIN dbo.Division b WITH ( NOLOCK ) ON ( b.DivisionId = a.Divisionid )
        WHERE   a.CreateDate >= GETDATE() - 90 AND (
                                                     b.DivisionId = @Divisionid OR b.DivisionId = @ServicsDivisionid
                                                   ) AND LEFT(a.Deliveryordername, 10) <> 'IQCReCheck'
        ORDER BY a.CreateDate DESC;

        RETURN 0; 
    END; 






    --SELECT  a.VendorDeliveryResID, CASE WHEN ISNULL(a.DeliveryType, '') = 'B102' THEN LEFT(a.Deliveryordername, 10)
    --                                    ELSE a.Deliveryordername
    --                               END AS 参照号, a.Vendorname, a.DeliveryQty AS '计划数量', a.ReceivedQty,
    --        a.QcCheckqty AS '判定数量',
    --        CASE WHEN ISNULL(a.Status, '0') = '9' THEN '免检'
				-- WHEN ISNULL(a.Status, '0') = '5' THEN '入库完成'
				-- WHEN ISNULL(a.Status, '0') = '6' THEN '处理完成'
    --             WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.DeliveryQty, 0) > 0 AND ISNULL(a.ReceivedQty,
    --                                                                                                    0) > 0
    --             THEN '入库完成'
    --             WHEN ISNULL(a.Status, '0') = '8' THEN 'MRB特办'
    --             WHEN ISNULL(a.Status, '0') = '2' AND ISNULL(a.SapReceivedqty, 0) < ISNULL(a.ReceivedQty, 0) THEN '入库错误'
    --             WHEN ISNULL(a.rejectqty, 0) > 0 AND ISNULL(a.rejectqty, 0) <> ISNULL(a.ReceivedQty, 0) THEN '部分验退'
    --             WHEN ISNULL(a.rejectqty, 0) >= ISNULL(a.ReceivedQty, 0) THEN '全部验退'
    --             WHEN ISNULL(a.DeliveryQty, 0) > ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '点收中'
    --             WHEN ISNULL(a.DeliveryQty, 0) = ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) = 0 THEN '已报检'
    --             WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0 THEN '检验完成'
    --             WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.ReceivedQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0 THEN '待检'
    --             WHEN ISNULL(a.ReceivedQty, 0) > 0 AND ISNULL(a.SapReceivedqty, 0) = 0 THEN '已报检'
    --             WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.ReceivedQty, 0) > 0 THEN '点收完'
    --        END AS '状态',  
				--		-- case when a.IQCMove = 1 then '已报' else '未报' end as '送检', 
    --        CONVERT(CHAR, a.CreateDate, 23) AS '送货日期', a.SapReceivedqty + ISNULL(a.SrmPostQty, 0) AS 'SAP入库数量',
    --        b.DivisionName, c.UserDescription,
    --        CASE WHEN ISNULL(a.SapReceivedqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YDZ]'
    --             WHEN ISNULL(a.Status, '0') = '2' THEN '[RowColor:Y4Z]'
    --             WHEN ISNULL(a.QcCheckqty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:YEZ]'
    --             WHEN ISNULL(a.QcCheckqty, 0) <= ISNULL(a.DeliveryQty, 0) AND ISNULL(a.QcCheckqty, 0) > 0
    --             THEN '[RowColor:YAZ]'
    --             WHEN ISNULL(a.IQCMove, 0) = 1 THEN '[RowColor:Y5Z]'
    --             WHEN ISNULL(a.ReceivedQty, 0) >= ISNULL(a.DeliveryQty, 0) THEN '[RowColor:000]'
    --        END ColorControlId
    --FROM    VendorDeliveryRes a WITH ( NOLOCK )
    --INNER JOIN dbo.SysUser c WITH ( NOLOCK ) ON ( c.UserId = a.Createuserid )
    --LEFT JOIN dbo.Division b WITH ( NOLOCK ) ON ( b.DivisionId = a.Divisionid )
    --WHERE   a.CreateDate >= GETDATE() - 90 
	 --AND ( b.DivisionId = @Divisionid OR b.DivisionId = @ServicsDivisionid)
    --        AND LEFT(a.Deliveryordername, 10) <> 'IQCReCheck'
    --ORDER BY a.CreateDate DESC;


	
;WITH base AS
(
    /* 第一步：只扫索引，快速拿到 90 天且 V% 的送货记录 */
    SELECT  v.VendorDeliveryResID,
            v.Deliveryordername,
            v.DeliveryType,
            v.Vendorname,
            v.DeliveryQty,
            v.ReceivedQty,
            v.QcCheckqty,
            v.SapReceivedqty,
            v.SrmPostQty,
            v.rejectqty,
            v.Status,
            v.IQCMove,
            v.CreateDate,
            v.Divisionid,
            v.Createuserid
    FROM dbo.VendorDeliveryRes v
    WHERE v.CreateDate >= @90DayAgo
      AND v.VendorDeliveryResID LIKE 'V%'
      AND LEFT(v.Deliveryordername, 10) <> 'IQCReCheck'
),
iq AS
(
    /* 第二步：一次性 GROUP BY 拿到 SAP 检验数量 */
    SELECT  VendorDeliveryresID,
            SUM(CheckQty) AS CheckQty_Sum
    FROM dbo.IQCCheckinLot
    WHERE IsSAP = 1
    GROUP BY VendorDeliveryresID
)
SELECT  b.VendorDeliveryResID,
        /* 参照号 */
        CASE WHEN b.DeliveryType = 'B102' THEN LEFT(b.Deliveryordername, 30)
             ELSE b.Deliveryordername END AS 参照号,
        b.Vendorname,
        b.DeliveryQty                                       AS 计划数量,
        b.ReceivedQty,
        b.QcCheckqty                                        AS 判定数量,
        /* 中文状态 */
        CASE
            WHEN b.Status = 9 THEN '免检'
            WHEN b.Status = 50 THEN '入库完成'
			 WHEN b.DeliveryQty = ISNULL(iq.CheckQty_Sum, 0) AND b.DeliveryQty > 0 THEN '入库完成'

            WHEN b.Status = 6 THEN '处理完成'
            WHEN b.Status = 8 THEN 'MRB特办'
            WHEN b.Status = 2 AND ISNULL(b.SapReceivedqty,0) < b.ReceivedQty THEN '入库错误'
           -- WHEN b.Status = 2 THEN '入库完成'
           
            WHEN b.rejectqty > 0 AND b.rejectqty < b.ReceivedQty THEN '部分验退'
            WHEN b.rejectqty >= b.ReceivedQty THEN '全部验退'
            WHEN b.DeliveryQty > b.ReceivedQty AND b.QcCheckqty = 0 THEN '点收中'
            WHEN b.DeliveryQty = b.ReceivedQty AND b.QcCheckqty = 0 THEN '已报检'
            WHEN b.QcCheckqty >= b.ReceivedQty AND b.ReceivedQty > 0 THEN '检验完成'
            WHEN b.QcCheckqty > 0 AND b.QcCheckqty < b.ReceivedQty THEN '待检'
            WHEN b.ReceivedQty > 0 AND b.SapReceivedqty = 0 THEN '已报检'
            WHEN b.ReceivedQty >= b.DeliveryQty AND b.ReceivedQty > 0 THEN '点收完'
            ELSE '未知'
        END AS 状态,
        CONVERT(char(10), b.CreateDate, 23) AS 送货日期,
        b.SapReceivedqty + ISNULL(b.SrmPostQty, 0) AS SAP入库数量,
        d.DivisionName,
        u.UserDescription,
        /* 行颜色 */
        CASE
            WHEN b.SapReceivedqty >= b.DeliveryQty THEN '[RowColor:YDZ]'
            WHEN b.Status = 2 THEN '[RowColor:Y4Z]'
            WHEN b.QcCheckqty >= b.DeliveryQty THEN '[RowColor:YEZ]'
            WHEN b.QcCheckqty > 0 AND b.QcCheckqty < b.DeliveryQty THEN '[RowColor:YAZ]'
            WHEN b.IQCMove = 1 THEN '[RowColor:Y5Z]'
            WHEN b.ReceivedQty >= b.DeliveryQty THEN '[RowColor:000]'
            ELSE ''
        END AS ColorControlId
FROM base b
LEFT JOIN iq ON iq.VendorDeliveryresID = b.VendorDeliveryResID
LEFT JOIN dbo.Division d ON d.DivisionId = b.Divisionid
LEFT JOIN dbo.SysUser  u ON u.UserId = b.Createuserid 
WHERE   b.Createuserid = @I_OrBitUserId
ORDER BY b.CreateDate DESC
OPTION (RECOMPILE);   -- 局部参数嗅探，防止 90 天数据量突变

    RETURN 0;
END;


