
-- =============================================
-- Author:		<Chay>
-- Create date: <2017.11.02>
-- Description:	摆板采集打印
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_DCPalletALLOffLinePrint]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',      --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@Operator nvarchar(50)='',
@PalletBoxQty int=0,                   --实际箱数
@ScanSN nvarchar(50)='',
@OrderName nvarchar(50)='',
@BoxStr nvarchar(max)=''

AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @return_value int
	declare @TxnCode nvarchar(20)
	declare @LotId char(12)
	declare @LotSN nvarchar(50)
	declare @LotStatus nvarchar (10)
	declare @LotProductId char(12)
	declare @LotSpecificationId char(12)
	declare @ShipPalletId char(12)
	declare @PBoxSN nvarchar(50)	
	declare @WorkcenterId char(12)
	declare @PalletProductId char(12)
	declare @ShipBoxId char(12)
	declare @IsTempPallet bit                 --是否临时卡板
	declare @ScanQty int
	declare @ProductId char(12)
	declare @ProductName nvarchar(50)
	declare @MESTxnObjectName nvarchar(100)
	declare @SinglePack char(1)
	declare @i int
	declare @FirstBoxSN nvarchar(50)
	declare @BoxSN nvarchar(50)
	declare @PalletSN nvarchar(50)
	declare @POrderName nvarchar(50)=''
	declare @FirstSN nvarchar(50)
	declare @LastSN nvarchar(50)
	declare @PalletContinuous int
	declare @slidewayId nvarchar(12)
	declare @moid nvarchar(12)
	declare @soname char(30)
	declare @fboxsn nvarchar(50)
	DECLARE @Customerid VARCHAR(12)=''
	DECLARE @StartDate DATETIME = RTRIM(CONVERT(CHAR,GETDATE(),23)) + ' ' + CONVERT(CHAR(2),DATENAME(HH,GETDATE())) + ':00:00.000'


 
	DECLARE @TempBox TABLE(
		LotId char(12),
		LotSN nvarchar(50)
	)

	CREATE TABLE #PalletTemp(
		ID int,
		BoxSN nvarchar(50)
	)

	declare @OrderBox table(
		ID int identity(1,1),
		BoxSN nvarchar(50)
	)

	set @return_value=-1
	set @TxnCode='DC'
	set @I_ExceptionFieldName='ScanSN'
	set @MESTxnObjectName='DC PalletAllOffLinePrint'
	set @PalletContinuous=0
	set @FirstSN=''
	set @LastSN=''
	set @LotId=''
	set @LotStatus=''
	set @ShipPalletId=''
	set @PBoxSN=''
	set @ProductName=''
	set @WorkcenterId=''
	set @LotSN=''
	set @PalletProductId=''
	set @ShipBoxId=''
	set @IsTempPallet=0
	set @ScanQty=0
	set @ProductId=''
	set @SinglePack=''
	set @LotSpecificationId=''
	set @i=0
	set @FirstBoxSN=''
	set @BoxSN=''
	set @PalletSN=''

	set @ScanSN=UPPER(LTRIM(RTRIM(@ScanSN)))

	--如果参数不为空，则写入表变量
	if ISNULL(@BoxStr,'')<>''
	begin
		set @i=0
		declare cursor1 cursor for 
		select parameter_Value from dbo.ConvertParameterToTable(@BoxStr,';')
		open cursor1
		fetch next from cursor1 
		into @PBoxSN
		while @@fetch_status=0     
		begin	
			set @i=@i+1
						
			--写入表变量数据
			insert into #PalletTemp(
					ID,
					BoxSN)
				values(
					@i,
					@PBoxSN
					)
				
			fetch next from cursor1 
			into @PBoxSN
		end 
		close cursor1
		deallocate cursor1 
	end

	if ISNULL(@I_ResourceId,'')=''
	begin
		select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
		select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
		set @I_ReturnMessage='ServerMessage:资源 ['+@I_ResourceName+'] 未在MES系统中登记，不允许装栈操作!'
		return -1
	end

	if ISNULL(@I_OrBitUserId,'')=''
	begin
		select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
		select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
		set @I_ReturnMessage='ServerMessage:无法获取登录用户，不允许装栈操作，可重新打开插件(或重新登录)解决问题，请到网络信号良好的地方扫描！'
		return -1
	end

	--清除数据
	if ISNULL(@I_Sender,'')='DATACLEAR'
	begin
		delete #PalletTemp

		select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
		select '' as ScanSN,'' as BoxStr,'Empty.png' as WarnImage,'0' as IsPrint
		set @I_ReturnMessage='ServerMessage:数据清除成功，请重新扫描箱号!'
		set @I_ExceptionFieldName='ScanSN'
		return 0
	end

	if ISNULL(@Operator,'')=''
	begin
		select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
		select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
		set @I_ReturnMessage='ServerMessage:请扫描员工工号!'
		set @I_ExceptionFieldName='Operator'
		return -1
	end

	if not exists(select 1 from PersonInfo where PersonNumber=@Operator and IsActivity=1)
	begin
		select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
		select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
		set @I_ReturnMessage='ServerMessage:员工工号 ['+@Operator+'] 无效，请检查!'
		set @I_ExceptionFieldName='Operator'
		return -1
	end
	
	
	--每板箱数是否大于0
	if ISNULL(@PalletBoxQty,0)<1
	begin
		select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
		select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
		set @I_ReturnMessage='ServerMessage:每板箱数必须大于零 !'
		set @I_ExceptionFieldName='PalletBoxQty'
		return -1
	end

	--获取已扫描数
	set @ScanQty=0
	select @ScanQty=ISNULL(COUNT(BoxSN),0) from #PalletTemp

	--扫描栈板号
	
	if exists(select 1 from PalletInfo where PalletSN=@ScanSN)
	begin
		set @PalletSN=@ScanSN

		if ISNULL(@PalletSN,'')=''
		begin
			--返回界面数据
			select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:请扫描栈板条码!'
			return -1
		end

		if not exists(select 1 from #PalletTemp)
		begin
			--返回界面数据
			select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:外箱已扫描数为零，请先扫描外箱!'
			return -1
		end

		--获取卡板信息
		select 
			@PalletProductId=ProductId,
			@POrderName=OrderName
		from PalletInfo 
		where PalletSN=@PalletSN

		select top 1 @PBoxSN=BoxSN from #PalletTemp

		select top 1 
			@ProductId=ShipBox.ProductId
		from ShipBox
		where BoxSN=@PBoxSN

		if ISNULL(@ProductId,'')=''
		begin
			select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:通过栈板号 ['+@PalletSN+'] 未找到对应的成品品号，请检查!'
			return -1
		end

		if ISNULL(@PalletProductId,'')<>''
		begin
			if ISNULL(@PalletProductId,'')<>ISNULL(@ProductId,'')
			begin
				select BoxSN as BSN from #PalletTemp
				select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:栈板 ['+@PalletSN+'] 对应的品号与外箱品号不一致，不允许使用!'
				return -1
			end
		end

		if ISNULL(@POrderName,'')=''
		begin
			select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:栈板 ['+@PalletSN+'] 不属于订单['+@OrderName+']，请检查!'
			return -1
		end
		if ISNULL(@POrderName,'')<>@OrderName
		begin
			select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:栈板 ['+@PalletSN+']的订单['+@POrderName+']与所选订单['+@OrderName+']不一致，请检查!'
			return -1
		end

		--获取产品信息

		select 
			@ProductName=ProductRoot.ProductName,@Customerid = Customerid
		from Product 
		inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		where ProductId=@ProductId



		--栈板号是否已被使用
		if exists(select 1 from ShipPallet where PalletSN=@PalletSN and IsCancel=0)
		begin
			select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:栈板号 ['+@PalletSN+'] 已被使用，不允许操作!'
			return -1
		end

		--小于标准箱数
		if ISNULL(@ScanQty,0)<ISNULL(@PalletBoxQty,0)
		begin
			--返回界面数据
			select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:外箱数量未达到 ['+CAST(@PalletBoxQty as varchar)+']，当前 ['+CAST(@ScanQty as varchar)+']，请继续扫描外箱号!'
			return -1
		end

		--超出标准箱数
		if ISNULL(@ScanQty,0)>ISNULL(@PalletBoxQty,0)
		begin
			--返回界面数据
			select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:外箱数已超出 ['+CAST(@PalletBoxQty as varchar)+']，请清空数据，重新扫描箱号!'
			return -1
		END
        IF EXISTS(SELECT TOP 1 1 FROM @TempBox a
		         INNER JOIN dbo.ShipPallet b ON b.BoxSN = a.lotsn AND b.IsCancel =0 AND b.PalletSN <> @PalletSN)
	    BEGIN
           select BoxSN as BSN from #PalletTemp
			select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:部分批号已线了栈板不能重复绑不同的栈板！!'
			return -1

		end


		--检查是否连续装栈
		select 
			@PalletContinuous=ISNULL(PalletContinuous,0) 
		from OrderFieldSetting 
		where OrderName=@OrderName

		--要求连续装栈
		if ISNULL(@PalletContinuous,0)=1
		begin
			select top 1 @FirstSN=BoxSN from #PalletTemp order by BoxSN
			select top 1 @LastSN=BoxSN from #PalletTemp order by BoxSN desc

			insert into @OrderBox(BoxSN)
			select distinct top (@PalletBoxQty) BoxSN from BoxInfo where OrderName=@OrderName and BoxSN>=@FirstSN and IsCancel=0

			--检查最后一箱是否一致
			if not exists(select ID from @OrderBox where ID=@PalletBoxQty and BoxSN=@LastSN)
			begin
				--返回界面数据
				select @ScanQty as ScanQty,'' as ScanSN
				set @I_ReturnMessage='ServerMessage:系统检测到没按 [装栈连续] 要求装栈，请检查! 当前首箱 ['+@FirstSN+'] 尾箱 ['+@LastSN+'].'
				return -1
			end
		end

		--游标循环写入外箱数据
		declare cursor2 cursor for 
		select distinct BoxSN from #PalletTemp
		open cursor2
		fetch next from cursor2 
		into @PBoxSN
		while @@fetch_status=0     
		begin				
			--解除外箱与栈板的关系
			if exists(select 1 from ShipPallet where BoxSN=@PBoxSN and IsCancel=0)
				update ShipPallet set IsCancel=1,PalletSN=PalletSN+'_BK',BoxSN=BoxSN+'_BK' where BoxSN=@PBoxSN and IsCancel=0
				
			--select * from ShipPallet
			
			exec SysGetObjectPKId '','ShipPallet',@ShipPalletId output
			insert into ShipPallet(
					ShipPalletId,
					PalletSN,
					BoxSN,
					ProductId,
					ResourceId,
					UserId
					)
				values(
					@ShipPalletId,
					@PalletSN,
					@PBoxSN,
					@ProductId,
					@I_ResourceId,
					@I_OrBitUserId
					)

			-- 增加原始表
		    SET @ShipPalletId =''
			exec SysGetObjectPKId '','OrigShipPallet',@ShipPalletId output
			insert into OrigShipPallet(
					OrigShipPalletId,
					PalletSN,
					BoxSN,
					ProductId,
					ResourceId,
					UserId
					)
				values(
					@ShipPalletId,
					@PalletSN,
					@PBoxSN,
					@ProductId,
					@I_ResourceId,
					@I_OrBitUserId
					)
            set @workcenterid = ''
			
			--select top 10 * from lot where ordername <>'' 
		  declare mycursor cursor for select lotid,lotsn from shipbox where boxsn =  @Pboxsn and iscancel = 0
		  open mycursor 
          fetch next from mycursor into  @lotid, @lotsn
          while @@fetch_status=0 
          begin
			select @workcenterid = workcenterid from TVAssembleOffline where lotsn = @lotsn
			select @moid = moid,@ordername= OrderName from lot where lotsn = @lotsn
			select @ordername = soname from mo where moid = @moid 
            if not exists(select  slidewayid from slideway where lotsn = @lotSN)
			begin
			   exec SysGetObjectPKId '','slideway',@slidewayId output
			   insert into slideway(slideWayID,MOID,Lotid,Lotsn,boxsn,WorkCenterid,Ordername,Userid,Productid,palletsn,ModifyDate,ObjctName)
			   values(@slidewayId,@moid,@lotid,@lotsn,@PBoxSN,@workcenterid,@ordername,@I_OrBitUserId,@productid,@PalletSN,getdate(),'Txn_DCPalletALLOffLinePrint')
			end
			else
			begin
			   update slideway set palletsn = @PalletSN,
			                       modifydate =getdate() 
				where lotsn = @LotSN
			end
			fetch next from mycursor into  @lotid, @lotsn
		   end
		   close mycursor
		   deallocate mycursor 
		  fetch next from cursor2 
		  into @PBoxSN
		end 
		close cursor2
		deallocate cursor2 

		--删除中间表数据
		delete #PalletTemp

		--获取产品信息	
		select 
			@ProductName=ProductRoot.ProductName
		from Product 
		inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		where ProductId=@ProductId

		--返回界面数据
		select '' as BSN
		select @PalletSN as PalletSN,0 as ScanQty,'' as ScanSN,'' as BoxStr,'1' as IsPrint,'ok.png' as WarnImage
		set @I_ReturnMessage='ServerMessage:栈板 ['+@PalletSN+'] 下线完成，请继续装下一栈板!'

		return 0
	end
	else
	begin
		set @BoxSN=@ScanSN

		if ISNULL(@BoxSN,'')=''
		begin
			select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
			select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:请扫描箱号!'
			return -1
		end
		


		--如果外箱号不存在,则检查是否扫描成品号
		if not exists(select top 1 ShipBoxId from ShipBox where BoxSN=@BoxSN and IsCancel=0)
		begin		
			set @LotSN=@BoxSN

			--是否成品号
			if not exists(select 1 from Lot where LotSN=@BoxSN)
			begin
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 成品 ['+@LotSN+'] 不存在!'
				return -1
			end

			--查询整机 Lot 信息
			select 
				@LotId=LotId,
				@LotStatus=LotStatus,
				@POrderName=Ordername,
				@LotProductId=ProductId
			from  Lot 
			where LotSN=@LotSN

		DECLARE @customer TABLE(Customerid VARCHAR(12))
		SELECT DISTINCT b.CustomerId INTO #Customer FROM dbo.mo  a
	    INNER JOIN dbo.Customer b ON b.CustomerId = a.CustomerId
	    WHERE b.CustomerName LIKE '%MI%'
	   
	    SELECT @Customerid = customerid FROM product WITH(NOLOCK) WHERE ProductId = @LotProductId
				
		IF ISNULL(@Customerid,'')=''
		BEGIN
           SELECT  @Customerid = CustomerId FROM so WITH(NOLOCK) WHERE SOName = LEFT(@OrderName,10)
		END
        ---小米不良机OQC 抽检10% mhy
		IF (EXISTS(SELECT TOP 1 1 FROM #Customer WHERE CustomerId = @Customerid) AND 
		   EXISTS(SELECT  TOP 1 1 FROM dbo.DCRepairRecord WITH(NOLOCK) WHERE lotsn = @lotsn))
		BEGIN
		  DECLARE @ngqty  INT = 0
		  DECLARE @oqcqty INT = 0
		  SELECT TOP 1  @WorkcenterId = Workcenterid FROM dbo.LotFirstMove  WITH(INDEX (IX_LotFirstMove_LotId) NOLOCK) WHERE LotId = @lotid
          SELECT @ngqty= COUNT(1),@oqcqty = SUM(CASE WHEN ISNULL(a.oqcchecking,0) = 1 THEN 1 ELSE 0 END)  FROM dbo.DCRepairRecord a WITH(NOLOCK)
		      INNER JOIN dbo.LotFirstMove b WITH(NOLOCK) ON b.lotid = a.lotid 
		      WHERE a.CreateDate >= @StartDate AND a.ProductId = @LotProductId AND b.WorkcenterId = @WorkcenterId
		  IF @ngqty - (@oqcqty * 10) >=5 
		  BEGIN
            SET @I_ReturnMessage ='ServerMessage:超出修理抽检比例,不能摆板采集，请OQC 先抽检！' 
			--SET @I_ExceptionFieldName ='ScanSn'
			--RETURN -1
		  END
             
		 END


			--获取产品信息
			select 
				@SinglePack=ISNULL(Product.SinglePack,'N')
			from Product 
			where ProductId=@LotProductId

			if ISNULL(@LotStatus,'')<>'1'
			begin
				--返回界面
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 成品 ['+@LotSN+'] 状态不可用!'
				return -1
			end
			if ISNULL(@POrderName,'')=''
			begin
				select BoxSN as BSN from #PalletTemp
				select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:成品 ['+@LotSN+'] 不属于订单['+@OrderName+']，请检查!'
				return -1
			end
			if ISNULL(@POrderName,'')<>@OrderName
			begin
				select BoxSN as BSN from #PalletTemp
				select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:成品 ['+@LotSN+']的订单['+@POrderName+']与所选订单['+@OrderName+']不一致，请检查!'
				return -1
			end
			--非单个装箱
			if ISNULL(@SinglePack,'')='N'
			begin
				--返回界面
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 无效，请检查!'
				return -1
			end
			
			 
			--是否单个装箱
			if ISNULL(@SinglePack,'')='Y'
			begin
				--如果没有装箱的成品，则默认为一箱一个成品
				exec SysGetObjectPKId '','ShipBox',@ShipBoxId output
				insert into ShipBox(
						ShipBoxId,
						BoxSN,
						LotId,
						LotSN,
						ProductId,
						ResourceId,
						UserId
						)
					values(
						@ShipBoxId,
						@BoxSN,
						@LotId,
						@LotSN,
						@LotProductId,
						@I_ResourceId,
						@I_OrBitUserId
						)
            --2017-12-14  mhy
			set @workcenterid = ''

		declare mycursor cursor for select lotid,lotsn from shipbox where boxsn =  @boxsn and iscancel = 0
		open mycursor 
        fetch next from mycursor into  @lotid, @lotsn
        while @@fetch_status=0 
        begin
			select @workcenterid = workcenterid from TVAssembleOffline where lotsn = @lotsn
			select @moid = moid,@ordername= OrderName from lot where lotsn = @lotsn
			select @ordername = soname from mo where moid = @moid 
            if not exists(select  slidewayid from slideway where lotsn = @LotSN)
			begin
			   exec SysGetObjectPKId '','slideway',@slidewayId output
			   insert into slideway(slideWayID,MOID,Lotid,Lotsn,boxsn,WorkCenterid,Ordername,Userid,Productid,palletsn,ModifyDate,ObjctName)
			   values(@slidewayId,@moid,@lotid,@lotsn,@BoxSN,@workcenterid,@ordername,@I_OrBitUserId,@productid,@PalletSN,getdate(),'Txn_DCPalletALLOffLinePrint')
			end
			else
			begin
			   update slideway set palletsn = @PalletSN,
			                       modifydate =getdate() 
				where lotsn = @lotsn
			end
			fetch next from mycursor into  @lotid, @lotsn
		 end
		 close mycursor
		 deallocate mycursor 
	   end
     end

		--如果扫描成品号，则根据成品号找到对应的成品品号
		if not exists(select top 1 ShipBoxId from ShipBox where BoxSN=@BoxSN and IsCancel=0)
		begin
			select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc	
			select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:扫描的箱号 ['+@BoxSN+'] 无效，请检查!'+@LotSN
			return -1
		end

		--获取品号
		select top 1
			@ProductId=ProductId
		from ShipBox 
		where BoxSN=@BoxSN and IsCancel=0

		if ISNULL(@ProductId,'')=''
		begin
			select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
			select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:通过箱号 ['+@BoxSN+'] 未找到对应的成品品号，请检查!'+@LotProductId
			return -1
		end
	
		--获取产品信息
		select 
			@ProductName=ProductRoot.ProductName,
			@SinglePack=SinglePack
		from Product 
		inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		where ProductId=@ProductId

		--获取已扫描数
		set @ScanQty=0
		select @ScanQty=ISNULL(COUNT(BoxSN),0) from #PalletTemp

		--已等于，则提示扫描栈板号
		if ISNULL(@ScanQty,0)=ISNULL(@PalletBoxQty,0)
		begin	
			select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc	
			select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,'scanPalletSN.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:外箱已扫描完成，请扫描栈板条码!'
			return 0
		end

		--检查外箱是否已扫描
		if exists(select 1 from #PalletTemp where BoxSN=@BoxSN)
		begin
			select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
			select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:外箱号 ['+@BoxSN+'] 已扫描，请检查!'
			return -1
		end

		--检查外箱是否已装卡板
		if exists(select top 1 ShipPalletId from ShipPallet where BoxSN=@BoxSN and IsCancel=0)
		begin
			select 
				@IsTempPallet=PalletInfo.IsTemp 
			from ShipPallet 
			inner join PalletInfo on PalletInfo.PalletSN=ShipPallet.PalletSN
			where ShipPallet.BoxSN=@BoxSN and ShipPallet.IsCancel=0

			--非临时卡板
			if ISNULL(@IsTempPallet,0)=0
			begin
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select @ProductName as ProductName,@ScanQty as ScanQty, '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱号 ['+@BoxSN+'] 已装卡板，请检查!3'
				return -1
			end

			--如果已装卡板，则检查成品是否已出库
			--游标写入数据
			DECLARE cursor1 CURSOR FOR  
			select LotId,LotSN from ShipBox where BoxSN=@BoxSN and IsCancel=0
			OPEN cursor1
			fetch next from cursor1 
			into @LotId,@LotSN
			while @@FETCH_STATUS = 0 
			begin
				--检查外箱中成品是否已出库，已出库则不允许重装卡板
				if exists(select 1 from WW_FGInventory where LotId=@LotId and StorageStatus='2' and IsCancel=0)
				begin
					select BoxSN as BSN from #PalletTemp
					select @ProductName as ProductName,@ScanQty as ScanQty, '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
					set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 中成品 ['+@LotSN+'] 已出库，不允许栈板扫描!'
					return -1
				end

				fetch next from cursor1 
				into @LotId,@LotSN
			end
			CLOSE cursor1
			DEALLOCATE cursor1 
		end

		--检查箱号所属品号,节点,订单号是否一致
		if ISNULL(@ScanQty,0)>0
		begin
			select top 1 @FirstBoxSN=BoxSN from #PalletTemp

			if not exists(select 1 from ShipBox where BoxSN=@FirstBoxSN and ProductId=@ProductId and IsCancel=0)
			begin
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱号 ['+@BoxSN+'] 与已扫描外箱品号不一致，不允许装栈!'
				return -1
			end

			select LotId into #Temp from ShipBox where BoxSN in (@BoxSN,@FirstBoxSN)

			--检查当前外箱与首箱的所有成品，当前节点是否一致
			if (select COUNT(distinct Lot.SpecificationId) from Lot where Lot.LotId in (select LotId from #Temp))>1
			begin
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 与已扫描外箱 成品节点 不一致，不允许装栈!'
				return -1
			end

			--检查当前外箱与首箱的所有成品，当前订单号是否一致
			if (select COUNT(distinct ordername) from BoxInfo where BoxSN in (@BoxSN,@FirstBoxSN))>1
			begin
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 与已扫描外箱订单不一致，不允许装栈!'
				return -1
			end
		end

		--获取外箱对应的成品
		insert into @TempBox(LotId,LotSN) 
		select LotId,LotSN from ShipBox where BoxSN=@BoxSN and ISNULL(@BoxSN,'')<>'' and IsCancel=0

		--检查当前外箱与首箱的所有成品，当前节点是否一致

		--游标写入数据
		DECLARE cursor1 CURSOR FOR  
		select LotId,LotSN from @TempBox
		OPEN cursor1
		fetch next from cursor1 
		into @LotId,@LotSN
		while @@FETCH_STATUS = 0 
		begin
			set @LotStatus=''
			set @LotProductId=''
			set @LotSpecificationId=''

			--查询整机 Lot 信息
			select 
				@LotStatus=LotStatus,
				@LotProductId=ProductId,
				@POrderName=OrderName,
				@LotSpecificationId=SpecificationId
			from  Lot 
			where LotId=@LotId

			if ISNULL(@LotStatus,'')<>'1'
			begin
				--返回界面
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 成品 ['+@LotSN+'] 状态不可用!'
				return -1
			end

			--检查产品是否一致
			if @ProductId<>@LotProductId
			begin
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 成品 ['+@LotSN+'] 不属于此产品 ['+@ProductName+']，请检查!'
				return -1
			end
			
			if ISNULL(@POrderName,'')<>@OrderName
			begin
				select BoxSN as BSN from #PalletTemp
				select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage='ServerMessage:外箱 ['+@BoxSN+'] 成品 ['+@LotSN+'] 不属于订单 ['+@OrderName+']，请检查!'
				return -1
			end

			--检查资源或者用户是否允许操作此规程
			exec @return_value=dbo.[SysCheckSpecification]
				@I_ReturnMessage=@I_ReturnMessage output,
				@I_OrBitUserId=@I_OrBitUserId,
				@I_OrBitUserName=@I_OrBitUserName,
				@I_ResourceId=@I_ResourceId,
				@I_ResourceName=@I_ResourceName,
				@LotId=@LotId,
				@SpecificationId=@LotSpecificationId,
				@MESTxnObjectName=@MESTxnObjectName

			if @return_value=-1
			begin
				select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
				select '' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
				set @I_ReturnMessage=@I_ReturnMessage
				return -1
			end

			fetch next from cursor1 
			into @LotId,@LotSN
		end
		CLOSE cursor1
		DEALLOCATE cursor1 
		
		--小于标准箱数 或 小于尾数
		if ISNULL(@ScanQty,0)<ISNULL(@PalletBoxQty,0)
		begin
			if ISNULL(@BoxStr,'')=''
				set @BoxStr=@BoxSN
			else
				set @BoxStr=@BoxStr+';'+@BoxSN
		     --2017-12-13  mhy 单箱保存
			  set @workcenterid = ''
			  set @moid = ''
			  --select @workcenterid = workcenterid,@lotid=lotid from TVAssembleOffline where lotsn = @BoxSN
			  --elect @moid = moid ,@soname = ordername,@productid = productid from lot where lotid = @lotid 
			  --select * from TVAssembleOffline
			  -- select top 10  * from shipbox order by createdate desc
		  declare mycursor cursor for select lotid,lotsn,ProductId from shipbox where boxsn =  @boxsn and iscancel = 0
		  open mycursor 
          fetch next from mycursor into  @lotid, @lotsn,@productid
          while @@fetch_status=0 
          begin
			select @workcenterid = workcenterid from TVAssembleOffline where lotsn = @lotsn
			select @moid = moid,@ordername= OrderName from lot where lotsn = @lotsn
			select @ordername = soname from mo where moid = @moid 
			if not exists(select  slidewayid from slideway where lotsn = @LotSN)
			begin
			   exec SysGetObjectPKId '','slideway',@slidewayId output
			   insert into slideway(slideWayID,MOID,Lotid,Lotsn,boxsn,WorkCenterid,Ordername,Userid,Productid,CreateDate,ObjctName)
			   values(@slidewayId,@moid,@lotid,@lotsn,@BoxSN,@workcenterid,@soname,@I_OrBitUserId,@ProductId,getdate(),'Txn_DCPalletALLOffLinePrint')
			end
			fetch next from mycursor into  @lotid, @lotsn,@productid
		  end
		  close mycursor
		  deallocate mycursor 
		  delete #PalletTemp

			--如果参数不为空，则写入表变量
			if ISNULL(@BoxStr,'')<>''
			begin
				set @i=0
				declare cursor1 cursor for 
				select parameter_Value from dbo.ConvertParameterToTable(@BoxStr,';')
				open cursor1
				fetch next from cursor1 
				into @PBoxSN
				while @@fetch_status=0     
				begin	
					set @i=@i+1
								
					--写入表变量数据
					insert into #PalletTemp(
							ID,
							BoxSN)
						values(
							@i,
							@PBoxSN
							)
				
					fetch next from cursor1 
					into @PBoxSN
				end 
				close cursor1
				deallocate cursor1 
			end
		end

		--获取已扫描数
		set @ScanQty=0
		select @ScanQty=ISNULL(COUNT(BoxSN),0) from #PalletTemp

		--已超出每板标准数，则要求重新扫描
		if ISNULL(@ScanQty,0)>ISNULL(@PalletBoxQty,0)
		begin
			select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
			select @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,@BoxStr as BoxStr,'error.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:实际箱数 ['+CAST(@ScanQty as varchar)+'] 已大于 ['+CAST(@PalletBoxQty as varchar)+']，请清空数据，重新扫描 !'
			return -1
		end

		--已等于每板标准数
		if ISNULL(@ScanQty,0)=ISNULL(@PalletBoxQty,0)
		begin
			--返回界面数据
			select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
			select '' as PalletSN, @ScanQty as ScanQty,'' as ScanSN,@BoxStr as BoxStr,'right.png' as WarnImage,'0' as IsPrint
			set @I_ReturnMessage='ServerMessage:外箱已扫描完成，请扫描栈板条码!'
			return 0
		end	

		--返回界面数据	
		select ID as Sequence, BoxSN as BSN from #PalletTemp order by ID desc
		select '' as PalletSN, @ProductName as ProductName,@ScanQty as ScanQty,'' as ScanSN,@BoxStr as BoxStr,'right.png' as WarnImage,'0' as IsPrint
		set @I_ReturnMessage='ServerMessage:请继续扫描外箱条码! 已扫描 '+CAST(@ScanQty as varchar)+' 箱. '+@BoxSN+' 请扫描'+CAST(@ScanQty+1 as varchar)+' 箱. '
		return 0
	end

	--返回界面
	select BoxSN as BSN from #PalletTemp
	select @ScanQty as ScanQty,'' as ScanSN,'error.png' as WarnImage,'0' as IsPrint
	set @I_ReturnMessage='ServerMessage:条码 ['+@ScanSN+'] 无效，请检查!'
	return -1

END
