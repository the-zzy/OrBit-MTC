
-- =============================================
-- Author:		<OrBit Team Andraw>
-- Create date: <2017.01.07>
-- Update data: <>
-- Description:	客验抽检
-- =============================================
CREATE PROCEDURE  [dbo].[PDA_CustomerInspectionCheckScan]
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
@I_Parameter nvarchar(100)='',       --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@OrderName nvarchar(50)='',
@Operator nvarchar(50)='',
@ScanSN nvarchar(50)='',
@TLotSN nvarchar(50)='',
@TBoxSN nvarchar(50)='',
@OrderType varchar(20)='TV'

AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @DefectCodeName nvarchar(100)=''
	declare @DefectDescription nvarchar(100)
	declare @KDOrderInfoId char(12)
	declare @KDCheckItemId char(12)
	declare @LotSN nvarchar(50)
	declare @LotId char(12)
	declare @BoxSN nvarchar(50)
	declare @PalletSN nvarchar(50)
	declare @CustomerInspectionId char(12)
	declare @CustomerInspectionCheckItemId char(12)
	declare @ordername2 nvarchar(20)

	set @I_ExceptionFieldName='ScanSN'
	set @DefectCodeName=''
	set @DefectDescription=''
	set @KDOrderInfoId=''
	set @KDCheckItemId=''
	set @LotSN=''
	set @LotId=''
	set @BoxSN=''
	set @PalletSN=''
	set @CustomerInspectionId=''
	set @CustomerInspectionCheckItemId=''

	set @ScanSN=UPPER(RTRIM(LTRIM(@ScanSN)))

	declare @temp table(
		ID int identity(1,1),
		LotSN nvarchar(50),
		DefectCode nvarchar(50),
		DefectDesc nvarchar(100)
	)

	--if ISNUll(@OrderName,'')=''
	--begin
	--	select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage
	 --   set @I_ReturnMessage='ServerMessage:请选择订单号!'
	--	set @I_ExceptionFieldName='OrderName'
	--	return -1
	--end
	if isnull(@ScanSN,'') =''
	begin
	    select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage,@OrderName as Ordername
	    set @I_ReturnMessage='ServerMessage:产品编码 ['+@scansn+']不能为空，请检查!'
		set @I_ExceptionFieldName='ScanSN'
		return -1
	end
	if @OrderType = ''
	  begin
	   set @I_ReturnMessage='ServerMessage: 请选择订单类型!' + @ordername
		set @I_ExceptionFieldName='OrderType'
		return -1
	  end
	select @OrderName = b.soname,@ordername2 = a.OrderName  from lot a
	   left join mo b on(b.moid = a.moid)  where a.lotsn = @scansn 
	if isnull(@OrderName,'') = '' 
	   set @OrderName = left(@ordername2,10)
	if isnull(@ordername,'') = ''
	begin
        select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage,@OrderName as Ordername
	    set @I_ReturnMessage='ServerMessage: ['+ rtrim(@scansn) + ']找不到工单号中的订单号，请检查!' + @ordername
		set @I_ExceptionFieldName='ScanSN'
		return -1
	end 

	-- select * from lot a
	  -- left join mo b on(b.moid = a.moid)  where a.lotsn = '1746001749'
	  --select * from WW_FGInventory where lotsn = '1746001749' 
	
	if @OrderType = 'SKD'
	begin
	  if not exists(select 1 from OrderFieldSetting where OrderName=@OrderName)
	   begin
		select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage,@OrderName as Ordername
	    set @I_ReturnMessage='ServerMessage:订单号 ['+@OrderName+'] 不存在，请检查!'
		set @I_ExceptionFieldName='ScanSN'
		return -1
	   end

	--获取订单信息

	   select
	    	@KDOrderInfoId=KDOrderInfoId 
	   from KDOrderInfo 
	   where OrderName=@OrderName

	   insert into @temp(LotSN,DefectCode,DefectDesc)
	  select BoxSN,DefectCodeName,DefectDescription from KDCheckItem where KDOrderInfoId=@KDOrderInfoId and IsCancel=0

	--判断员工是否存在
	  if not exists (select 1 from PersonInfo where PersonNumber=@Operator and IsActivity=1 )
	  begin
		select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
		select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage,@OrderName as Ordername
		set @I_ReturnMessage='ServerMessage:请扫描员工号 或者 扫描的工号 [ '+@Operator+' ] 不存在!'
		set @I_ExceptionFieldName='Operator'
		return -1
	  end
	END
	if ISNULL(@OrderType,'')='AV'
	begin
		if ISNULL(@TBoxSN,'')=''
		begin
			--检查箱号是	否有效
			if not exists(select 1 from BoxInfo where BoxSN=@ScanSN and IsCancel=0)
				and not exists(select 1 from KDBoxInfo where BoxSN=@ScanSN and IsCancel=0)
			begin
				select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
				select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage,@OrderName as Ordername
				set @I_ReturnMessage='ServerMessage:箱号 [ '+@Operator+' ] 无效!'
				set @I_ExceptionFieldName='ScanSN'
				return -1
			end
		end
		
		--箱号有效
		if exists(select 1 from BoxInfo where BoxSN=@ScanSN and IsCancel=0)
			or exists(select 1 from KDBoxInfo where BoxSN=@ScanSN and IsCancel=0)
		begin
			select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
			select @ScanSN as TBoxSN,'' as TLotSN,'' as ScanSN,'ok.png' as WarnImage,@OrderName as Ordername
			set @I_ReturnMessage='ServerMessage:请继续扫描成品号!'
			set @I_ExceptionFieldName='ScanSN'
			return 0
		end
	 end

	--扫描批号
	if exists(select 1 from Lot where LotSN=@ScanSN)  
	begin
		set @LotSN=@ScanSN

		--获取批号信息
		select 
			@LotId=LotId
		from Lot 
		where LotSN=@LotSN

		select top 1
			@PalletSN=ShipPallet.PalletSN,
			@BoxSN=ShipBox.BoxSN
		from ShipBox
		inner join ShipPallet on ShipPallet.BoxSN=ShipBox.BoxSN
		where ShipBox.IsCancel=0 and  ShipBox.LotId=@LotId

		select top 1
			@PalletSN=origShipPallet.PalletSN,
			@BoxSN=ShipBox.BoxSN
		from ShipBox
		inner join origShipPallet on origShipPallet.BoxSN=ShipBox.BoxSN
		where ShipBox.IsCancel=0 and origShipPallet.IsCancel=0 and ShipBox.LotId=@LotId



		if exists(select 1 from CustomerInspectionCheckItem where LotSN=@LotSN and IsCancel=0)
		begin
			select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
			select '' as TLotSN,'' as ScanSN,'error.png' WarnImage,@OrderName as OrderName 
			set @I_ReturnMessage='ServerMessage:扫描的批号 [ '+@LotSN+' ] 已抽检，不允许重复抽检! ' + @OrderName
			set @I_ExceptionFieldName='ScanSN'
			return -1
		end	

		--根据批号获取栈板、外箱信息
		
		--检查该批号是否已送检
		if not exists(select 1 from CustomerInspectionItem where PalletSN=@PalletSN and IsCancel=0)
			or ISNULL(@PalletSN,'')=''
		begin
			select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
			select '' as TLotSN,'' as ScanSN,'error.png' WarnImage,@OrderName as Ordername
			set @I_ReturnMessage='ServerMessage:扫描的批号 ['+@LotSN+'] 未送检，不允许操作!!! '+ @PalletSN+ @lotid
			set @I_ExceptionFieldName='ScanSN'
			return -1
		end	

		--检查箱号是否一致
		if ISNULL(@OrderType,'')='AV'
		begin
			if ISNULL(@BoxSN,'')<>ISNULL(@TBoxSN,'')
		begin
			select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
			select '' as TLotSN,'' as ScanSN,'error.png' WarnImage,@OrderName as Ordername
			set @I_ReturnMessage='ServerMessage:扫描的批号 ['+@LotSN+'] 所属箱号 ['+@BoxSN+'] 与扫描的箱号 ['+@TBoxSN+'] 不一致，不允许操作! '
			set @I_ExceptionFieldName='ScanSN'
			return -1
		end	
		end

		--根据栈板号获取送检单信息
		select 
			@CustomerInspectionId=CustomerInspectionId
		from CustomerInspectionItem 
		where PalletSN=@PalletSN and IsCancel=0

		----申请主PKID
		--IF NOT EXISTS(SELECT TOP 1 lotid FROM CustomerInspectionCheckItem WHERE
  --              CustomerInspectionId = @CustomerInspectionId AND lotsn = @lotsn)
		--BEGIN
  --         	select '' as LotSN,'' as ScanSN,'error.png' WarnImage,@OrderName as Ordername
		--	set @I_ReturnMessage='ServerMessage:扫描的批号 ['+@LotSN+'] 没有进行客验借机处理，不能进行客验扫描! '
		--	set @I_ExceptionFieldName='ScanSN'
		--	return -1

		--end

		--UPDATE CustomerInspectionCheckItem
		--      SET Operator = @Operator,
		--	      CheckDate = GETDATE(),
		--		  DefectCodeName ='000',
		--		  DefectDescription = '良品',
		--		  iscancel = 0
		--		 WHERE  lotsn = @LotSN 
		--		      AND CustomerInspectionId = @CustomerInspectionId 
		--			  AND IsCancel = 1
			     


	    exec SysGetObjectPKid '','CustomerInspectionCheckItem',@CustomerInspectionCheckItemId output
		insert into CustomerInspectionCheckItem(
				CustomerInspectionCheckItemId,
				CustomerInspectionId,
				LotId,
				LotSN,
				DefectCodeName,
				DefectDescription,
				CheckDate,
				Operator
				)
			values(
				@CustomerInspectionCheckItemId,
				@CustomerInspectionId,
				@LotId,
				@LotSN,
				'0000',
				'良品',
				GETDATE(),
				@Operator)	 

		delete @temp

		insert into @temp(LotSN,DefectCode,DefectDesc)
		select LotSN,DefectCodeName,DefectDescription from CustomerInspectionCheckItem where CustomerInspectionId=@CustomerInspectionId and IsCancel=0
	 
		--继续扫描下一个
		--select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
		select @TBoxSN as TBoxSN,@LotSN as TLotSN,'' as ScanSN,'ok.png' as WarnImage,@OrderName as  ordername
		set @I_ReturnMessage='ServerMessage:批号 [ '+@LotSN +' ] 抽检成功,请继续扫描下一台!/或者扫描下不良代码'
		set @I_ExceptionFieldName='ScanSN'
		return 0			   	    
	end

	--扫描不良代码
	if exists(select 1 from DefectCode where DefectCodeName=@ScanSN)
    begin
	    --获取不良代码描述
		set @DefectCodeName=@ScanSN
		if  isnull(@tboxsn ,'') = ''
		begin
		   set @I_ReturnMessage='ServerMessage:!请先扫描产品批号'
		   set @I_ExceptionFieldName='ScanSN'
		   return -1 
		end

		if ISNULL(@TLotSN,'')<>''
		begin
			if not exists(select 1 from DefectCode where DefectCodeName=@DefectCodeName)
			begin
				select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
				select @TLotSN as TLotSN,'' as ScanSN,'error.png' as WarnImage,@OrderName as Ordername
				set @I_ReturnMessage='ServerMessage:扫描的缺陷代码 [ '+@DefectCodeName+' ] 不存在，请检查!'
				set @I_ExceptionFieldName='ScanSN'
				return -1
			end

			select @DefectDescription=DefectCodeDescription from DefectCode where DefectCodeName=@DefectCodeName

			if not exists(select 1 from CustomerInspectionCheckItem where LotSN=@TLotSN and IsCancel=0)
			begin
				select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
				select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage,'' as TBOXSN,''as ordername
				set @I_ReturnMessage='ServerMessage:批号 [ '+@TLotSN+' ] 未抽检，请检查!'
				set @I_ExceptionFieldName='ScanSN'
				return -1
			end

			select @CustomerInspectionId=CustomerInspectionId from CustomerInspectionCheckItem where LotSN=@TLotSN and IsCancel=0

	       	if exists(select 1 from CustomerInspectionCheckItem where LotSN=@TLotSN and DefectCodeName ='0000' and IsCancel=0 )
			begin
				--更新缺陷代码
			    update CustomerInspectionCheckItem set 
					DefectCodeName=@DefectCodeName,
					DefectDescription=@DefectDescription 
				where LotSN=@TLotSN and IsCancel=0

				delete @temp

				insert into @temp(LotSN,DefectCode,DefectDesc)
				select LotSN,DefectCodeName,DefectDescription from CustomerInspectionCheckItem where CustomerInspectionId=@CustomerInspectionId and IsCancel=0

				select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
				select @TLotSN as TLotSN,'' as ScanSN,'ok.png' as WarnImage,'' as TBOXSN,''as ordername
				set @I_ReturnMessage='ServerMessage:扫描的不良代码 [ '+@DefectCodeName +' ] 提交成功!'
				set @I_ExceptionFieldName='ScanSN'
			    return 0
			end
			else
			begin
			    if exists(select 1 from CustomerInspectionCheckItem where LotSN=@TLotSN 
					and DefectCodeName like '%'+@DefectCodeName+'%' and Iscancel=0 )
				begin
					select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
					select @TLotSN as TLotSN,'' as ScanSN,'error.png' as WarnImage,@OrderName as Ordername
					set @I_ReturnMessage='ServerMessage:扫描的不良代码 [ '+@DefectCodeName +' ] 提交重复!'
					set @I_ExceptionFieldName='ScanSN'
					return -1
				end
				else
				begin
					update CustomerInspectionCheckItem set 
						DefectCodeName=DefectCodeName+','+@DefectCodeName,
						DefectDescription=DefectDescription+','+@DefectDescription 
					where LotSN=@TLotSN and IsCancel=0

					delete @temp

					insert into @temp(LotSN,DefectCode,DefectDesc)
					select LotSN,DefectCodeName,DefectDescription from CustomerInspectionCheckItem where CustomerInspectionId=@CustomerInspectionId and IsCancel=0

					select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
					select @TLotSN as TLotSN,'' as ScanSN,'ok.png' as WarnImage,'' as TBOXSN,''as ordername
					set @I_ReturnMessage='ServerMessage:扫描的不良代码 [ '+@DefectCodeName +' ] 提交成功!'
					set @I_ExceptionFieldName='ScanSN'
					return 0
				end
			end	
		end

		select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
		select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage,'' as TBOXSN,''as ordername
		set @I_ReturnMessage='ServerMessage:请优先扫描批号!'
		set @I_ExceptionFieldName='ScanSN'
		return -1

	end

	select ID as Sequence,LotSN,DefectCode,DefectDesc from @temp
	select '' as TLotSN,'' as ScanSN,'error.png' as WarnImage,'' as TBOXSN,''as ordername
	set @I_ReturnMessage='ServerMessage:请扫描有效的成品批号!'
	set @I_ExceptionFieldName='ScanSN'

	return -1

END
