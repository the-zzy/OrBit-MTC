
-- =============================================
-- Author:		<li xian>
-- Create Date: <2021.11.02>
-- Description:	LIXIAN 辅料领料单提交sap
-- =============================================
CREATE  PROCEDURE [dbo].[SAPFuLiangTiJiaODoMethod]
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
    @I_Parameter NVARCHAR(100) = '' 		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
AS
BEGIN
	
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    SET NOCOUNT ON;
		
    DECLARE @ProcName VARCHAR(100)= 'SAPFuLiangTiJiaODoMethod';

    DECLARE @PickingListStates CHAR(12)= '';
    DECLARE @PickingListName NVARCHAR(50)= '';
    DECLARE @SAPUser VARCHAR(20)= '';
    DECLARE @moid VARCHAR(12)= '';
    DECLARE @Issuedqty DECIMAL(18, 4)= 0;
    DECLARE @Productid VARCHAR(12)= '';
    DECLARE @serviceStat INT = 99;
    DECLARE @serviceMsg NVARCHAR(MAX)= '';
    DECLARE @PickingListid VARCHAR(12)= '';
    DECLARE @return_value INT = 0;
    DECLARE @Moname VARCHAR(12)= '';
    DECLARE @PickingListItemId NVARCHAR(20)= '';

    SELECT  @SAPUser = ISNULL(SAPUser, '')
    FROM    dbo.SysUser(NOLOCK)
    WHERE   UserId = @I_OrBitUserId;

    IF ISNULL(@SAPUser, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:用户没有SAP帐号,不能审核!' + '/' + @ProcName;   
        RETURN -1;
    END;

	      --SET @PickingListItemId = @I_PKid; 

       -- SELECT  @I_PKid = a.PickingListId
       -- FROM    dbo.PickingList a WITH ( NOLOCK )
       -- INNER JOIN dbo.PickingListItem b WITH ( NOLOCK ) ON b.PickingListId = a.PickingListId
       -- WHERE   b.PickingListItemId = @I_PKid;

    UPDATE  a
    SET     a.PickingListStates = ISNULL(b.statu, '10')
    FROM    dbo.PickingList a
    LEFT JOIN (
                SELECT  PickingListId, MIN(PickinglistStatus) statu
                FROM    dbo.PickingListItem
                WHERE   PickingListId = @I_PKid
                GROUP BY PickingListId
              ) b ON b.PickingListId = a.PickingListId
    WHERE   a.PickingListId = @I_PKid;
	
    UPDATE  dbo.PickingList
    SET     PickingListStates = '10'
    WHERE   PickingListStates = '';

    SELECT  @PickingListName = PickingListName, @PickingListStates = PickingListStates
    FROM    PickingList
    WHERE   PickingListId = @I_PKid;
    IF ISNULL(@PickingListName, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:领料单不存在,不能审核!' + '/' + @ProcName;   
        RETURN -1;
    END;
	-- 检查单据是否已经审核。
    IF ISNULL(@PickingListStates, '') IN ( '50', '30' )
    BEGIN
        SELECT  @I_ReturnMessage = 'ServerMessage:当前领料单已审核,无法操作此功能!' + '/' + @ProcName;   
        RETURN -1;
    END;
		
    IF NOT EXISTS ( SELECT  1
                    FROM    PickingListItem
                    WHERE   PickingListId = @I_PKid )
    BEGIN
        SELECT  @I_ReturnMessage = 'ServerMessage:当前领料单下无任何领料明细,无法操作此功能!' + '/' + @ProcName;   
        RETURN -1;
    END;




    --IF EXISTS ( SELECT  *
    --            FROM    dbo.PickingListItem
    --            WHERE   PickingListId = @I_PKid AND ISNULL(QtyRequired, 1) < ISNULL(QtyIssued, 2)    ) 
    --BEGIN
    --    SELECT  @I_ReturnMessage = 'ServerMessage:当前领料单下的需求数量不等于已发数量，不可提交sap' + '/' + @I_PKid;   
    --    RETURN -1;

    --END;
    






	--IF ISNULL(@PickingListStates, '') = '40'
	--begin
 --    EXEC SysGetObjectPKId '', 'PickingList', @PickingListid OUTPUT;
	-- UPDATE dbo.PickingListItem SET PickingListId = @PickingListid WHERE PickingListId = @I_PKid
	-- UPDATE dbo.PickingList SET PickingListId = @PickingListid WHERE PickingListId = @I_PKid
	-- SET @I_PKid = @PickingListid
	--end



	--------------------审批撤销
 --   IF ISNULL(@I_Sender, '') = 'PickingListCheckCancel'
 --   BEGIN
 --       IF NOT EXISTS ( SELECT TOP 1
 --                               *
 --                       FROM    dbo.PickingList
 --                       WHERE   PickingListId = @I_PKid AND PickingListStates NOT IN( '10','40') )
 --       BEGIN
 --           SELECT  @I_ReturnMessage = 'ServerMessage:当前领料单已进出库，不能撤消!'; 
 --           RETURN -1;
 --       END;


 --       DECLARE user_cur CURSOR
 --       FOR
 --       SELECT  MOId, ProductId, QtyIssued
 --       FROM    dbo.PickingListItem
 --       WHERE   PickingListId = @I_PKid AND IsSelect = 1;
 --       OPEN user_cur; 
 --       FETCH NEXT FROM user_cur INTO @moid, @Productid, @Issuedqty; 
 --       WHILE @@fetch_status = 0
 --       BEGIN
 --           UPDATE  dbo.MOItem
 --           SET     ItemQtyIssued = ItemQtyIssued - CASE WHEN ItemQtyIssued > @Issuedqty THEN @Issuedqty
 --                                                        ELSE ItemQtyIssued
 --                                                   END,
 --                   ItemQtyDone = ItemQtyDone - CASE WHEN ItemQtyDone > @Issuedqty THEN @Issuedqty
 --                                                    ELSE ItemQtyDone
 --                                               END, @Issuedqty = CASE WHEN ItemQtyIssued > @Issuedqty THEN 0
 --                                                                      ELSE @Issuedqty - ItemQtyIssued
 --                                                                 END
 --           WHERE   MOId = @moid AND ProductId = @Productid;  
			
	--		-- SELECT * FROM moitem WHERE ItemQtyIssued > 0
 --           FETCH NEXT FROM user_cur INTO @moid, @Productid, @Issuedqty;   
 --       END;
 --       CLOSE user_cur;
 --       DEALLOCATE user_cur;



 --       UPDATE  b
 --       SET     b.IsIssueToPickingList = 0, b.IsCancel = 0, b.isissued = 0
 --       FROM    dbo.PickingListItemLot a
 --       INNER JOIN dbo.WW_RMInventory b ON b.LotSN = a.LotSN
 --       INNER JOIN dbo.PickingListItem c ON c.PickingListItemId = a.PickingListItemId
 --       WHERE   c.PickingListId = @I_PKid;

 --       UPDATE  a
 --       SET     a.iscancel = 1
 --       FROM    dbo.PickingListItemLot a
 --       INNER JOIN dbo.PickingListItem c ON c.PickingListItemId = a.PickingListItemId
 --       WHERE   c.PickingListId = @I_PKid;

 --       UPDATE  dbo.PickingListItem
 --       SET     iscancel = 1
 --       WHERE   PickingListId = @I_PKid; 
 --       --UPDATE  dbo.PickingList
 --       --SET     iscancel = 1
 --       --WHERE   PickingListId = @I_PKid;
 --       SELECT  @I_ReturnMessage = 'ServerMessage:当前领料出库扫描撤消完成!'; 
 --       RETURN 0;
 --   END;














	-- 先分配预留号
	
	-- declare user_cur cursor for SELECT DISTINCT b.moname FROM dbo.PickingListItem a
	--     INNER JOIN mo b WITH(NOLOCK) ON b.moid = a.moid  WHERE a.PickingListId = @I_PKid
 --    OPEN user_cur 
	-- fetch next from user_cur into @Moname
 --    WHILE @@fetch_status=0 
 --    BEGIN
    
 
	--   EXEC @return_value= [dbo].[Proc_CallWebServiceReturnMoNum] 
	--        @I_ReturnMessage=@I_ReturnMessage, -- nvarchar(max)
	--        @MethodName=N'GetMONameReturnNum', -- varchar(100)
	--        @Moname=@Moname, -- varchar(30)
	--        @POSNR='001', -- varchar(30)
	--        @SourceID=@PickingListid -- varchar(12)
 --    IF @return_value = -1
	-- BEGIN
 --       SET @I_ReturnMessage ='ServerMessage:错误'+RTRIM(@I_ReturnMessage)
	--	RETURN -1
	-- END
 --     fetch next from user_cur into @Moname
	--END
 --   CLOSE user_cur
	--DEALLOCATE user_cur




    UPDATE  PickingList
    SET     PickingListStates = '20', ApproveUserId = @I_OrBitUserId, ApproveDate = GETDATE()
    WHERE   PickingListId = @I_PKid;

	--PRINT @i_pkid

	----回写SAP
    EXEC @serviceStat= [dbo].[Proc_CallWebServiceSAPMD]
        @I_ReturnMessage = @serviceMsg OUTPUT ,
        @parameter = @I_PKid ,
        @methodName = 'PickingSubmit'; -- 调用 Interface_WSPickingSubmitToSAP 实现
    SET @I_ReturnMessage = 'ServerMessage: SAP错误信息' + @serviceMsg + 'Status:' + CAST(@serviceStat AS VARCHAR(30));

	--EXEC Interface_WSPickingSubmitToSAP
    DECLARE @SAPPickingListStates VARCHAR(20)= '';

	-- 获取SAP回写的状态
    SELECT  @SAPPickingListStates = PickingListStates
    FROM    PickingList
    WHERE   PickingListId = @I_PKid;

    IF ISNULL(@serviceStat, 99) = 0 AND ISNULL(@SAPPickingListStates, '') = '50'   --weservices 执行成功
    BEGIN
        UPDATE  PickingList
        SET     ApproveUserId = @I_OrBitUserId, ApproveDate = GETDATE()
        WHERE   PickingListId = @I_PKid;



        SET @I_ReturnMessage = 'ServerMessage:当前领料单审核成功.' + '/' + @ProcName;   

		
        UPDATE  b
        SET     b.IsClose = 3
        FROM    dbo.PickingListItem a
        INNER JOIN dbo.PickingListItemLot c ON c.PickingListItemId = a.PickingListItemId
        INNER JOIN PreDisassemblyInfoCJ b ON c.LotId = b.LOTID
        WHERE   a.PickingListId = @I_PKid;


   ------更新成出库状态
        UPDATE  b
        SET     b.IsIssueToPickingList = 1, b.isissued = 1, b.issuedoperator = @I_OrBitUserId,
                b.ReceiveUserId = 'IsIsued', b.SendUserId = @I_OrBitUserId
        FROM    dbo.PickingListItem a
        INNER JOIN dbo.PickingListItemLot c ON c.PickingListItemId = a.PickingListItemId
        INNER JOIN dbo.WW_RMInventory b ON b.LotSN = c.LotSN
        WHERE   a.PickingListId = @I_PKid;



	------------寄存仓里面的也要更新成出库状态
        DECLARE @lixianPickingListname NVARCHAR(50);
        SELECT  @lixianPickingListname = PickingListName
        FROM    dbo.PickingList
        WHERE   PickingListId = @I_PKid;
        UPDATE  b
        SET     b.IsIssueToPickingList = 1, b.isissued = 1, b.issuedoperator = @I_OrBitUserId,
                b.ReceiveUserId = 'IsIsued', b.SendUserId = @I_OrBitUserId
        FROM    dbo.WW_RMInventory b
        INNER JOIN dbo.WW_Deposit a ON a.LotSN = b.LotSN
        WHERE   ISNULL(a.PickingListName, '找不到') = @lixianPickingListname;


    END;
    ELSE
    BEGIN
			
        UPDATE  b
        SET     b.IsClose = 4-------提交sap失败
        FROM    dbo.PickingListItem a
        INNER JOIN dbo.PickingListItemLot c ON c.PickingListItemId = a.PickingListItemId
        INNER JOIN dbo.PreDisassemblyInfoCJ b ON c.LotId = b.LOTID
        WHERE   a.PickingListId = @I_PKid;


        SELECT  @I_ReturnMessage = ISNULL(SAPMessage, '')
        FROM    PickingList
        WHERE   PickingListId = @I_PKid;
        SET @I_ReturnMessage = 'ServerMessage:出库失败[' + @I_ReturnMessage + ']' + '/' + @ProcName;   
        RETURN -1;
    END;


    RETURN 0;

END;

--SELECT * FROM dbo.PickingList WHERE PickingListName ='TL1010524358'















