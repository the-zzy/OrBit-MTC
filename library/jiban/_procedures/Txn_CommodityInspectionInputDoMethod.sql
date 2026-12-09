
-- =============================================
-- Author:		<OrBit Andraw>
-- Create Date: <2016.09.23>
-- Description:	商检报告录入
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_CommodityInspectionInputDoMethod]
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
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@IsOriginal bit=0,
@IsAtt bit=0,
@PersonNumber  nvarchar(100)='',
@Models  nvarchar(100)='',
@SerialNumber  nvarchar(100)='',
@ReturnedMaterialBadnessReason  nvarchar(100)='',
@RealBadnessReason  nvarchar(100)='',
@IdentifyTheSingle  nvarchar(100)='',
@AppearanceProblem  nvarchar(100)='',
@SwingingBase   bit=1,
@RemoteControl   bit=1,
@InstructionBook   bit=1,
@Remarks  nvarchar(100)='',
@BatchNumber nvarchar(100)='',
@ObligateOptions1  nvarchar(100)='',
@ObligateOptions2   nvarchar(100)='',
@ObligateOptions3  nvarchar(100)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED


	---- add by wang rt 2020.7.20 校验机型 begin ----
	DECLARE @ProductDescription NVARCHAR(500) = '';
	DECLARE @ProductDescription2 NVARCHAR(500) = '';

	IF LEFT(@SerialNumber,3) IN ('JVC','FUN')
	BEGIN
		--SELECT @ProductDescription = b.ProductDescription
		--FROM dbo.OrderFieldSetting a
		--LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
		--WHERE a.SOName = SUBSTRING(@SerialNumber,4,10)
		SELECT @ProductDescription = b.ProductDescription FROM dbo.OrderFieldSetting a
		LEFT JOIN dbo.Product b ON a.ProductId = b.ProductId
		WHERE a.OrderName = SUBSTRING(@SerialNumber,4,10) + '00'
	END
	ELSE
	BEGIN
		SELECT @ProductDescription2 = b.ProductDescription
		FROM dbo.Lot a
		LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
		WHERE a.LotSN = @SerialNumber
	END

	IF ISNULL(@ProductDescription2,'') = ''
	BEGIN
		SELECT @ProductDescription2 = b.ProductDescription
		FROM [172.16.9.34].OrBitXIZC.dbo.Lot a
		LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
		WHERE a.LotSN = @SerialNumber
	END

	IF CHARINDEX(@Models,@ProductDescription) < 1 AND LEFT(@SerialNumber,3) IN ('JVC','FUN') AND ISNULL(@ProductDescription,'') <> '' AND @PersonNumber <> '1001953'
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:机型不匹配！'
		RETURN -1;
	END

	IF CHARINDEX(@Models,@ProductDescription2) < 1 AND LEFT(@SerialNumber,2) = 'DH' AND @PersonNumber <> '1001953'
	BEGIN
		SET @I_ReturnMessage = 'ServerMessage:机型不匹配！'
		RETURN -1;
	END
	---- add by wang rt 2020.7.20 校验机型 end ----


	declare @CommodityInspectionItemId char(12)=''
	declare @CommodityInspectionName char(12)=''
	declare @TModels nvarchar(50)=''
	declare @TSwingingBase nvarchar(50)=''
	declare @TRemoteControl nvarchar(50)=''
	declare @TInstructionBook nvarchar(50)=''
	declare @CommodityInspectionWIPId char(12)=''
	declare @SN nvarchar(100),@CodeContent nvarchar(100)='',@BT_MAC nvarchar(100)='',@Assm_MN nvarchar(100)='',@Assm_SN nvarchar(100)='',@ETH_MAC nvarchar(100)='',
			@CommodityInspectionItemInfoId char(12)=''

	--小米机型附件采集数据
	declare @ItemName nvarchar(200)='',
			@CollectSN nvarchar(200)='',
			@EMRAssemblyId char(12)='',
			@LotId char(12)='',
			@i int =0,
			@Rows int =0,
			@CourrRows int =0

	create table #Assembly
	(
		rownum int identity(1,1) primary key, --自增列
		ItemName nvarchar(200),
		CollectSN nvarchar(200)
	)

    if ISNULL (@PersonNumber,'')='' 
	begin
	      set @I_ReturnMessage='ServerMessage:必须输入员工号！'
	      return 0
	end
	----增加员工后，启用
	if not exists (select 1 from EMR_PersonInfo inner join PersonInfo on PersonInfo.PersonInfoId=EMR_PersonInfo.PersonInfoId
					where PersonInfo.PersonNumber=@PersonNumber and PersonInfo.IsActivity=1)
	begin
	      set @I_ReturnMessage='ServerMessage:非EMR员工或已离职,不允许操作'
	      return 0
	end

    if ISNULL (@SerialNumber,'')='' 
	begin
	      set @I_ReturnMessage='ServerMessage:请输入整机条码！'
	      return 0
	end
	if ISNULL (@RealBadnessReason,'')=''
	begin
	      set @I_ReturnMessage='ServerMessage:请输入实际不良原因！'
	      return 0
	end
	if @SwingingBase=1
	begin
	   set @TSwingingBase='√'
	end
	else
	begin
	   set @TSwingingBase='×'
	end
		
	if @RemoteControl=1
	begin
	   set @TRemoteControl='√'
	end
	else
	begin
	   set @TRemoteControl='×'
	end

	if @InstructionBook=1
	begin
	   set @TInstructionBook='√'
	end
	else
	begin
	   set @TInstructionBook='×'
	end


	 --@CommodityInspectionName
	 select @CommodityInspectionName =CommodityInspectionName from CommodityInspection where CommodityInspectionId=@I_ParentPKId

	 if  exists(SELECT CommodityInspectionItemId  from CommodityInspectionItem  where SerialNumber=@SerialNumber and IsCancel=0)
	 begin
				if ISNULL(@I_ParentPKId,'')='CMDS0000001C'  ---判断是否为小米
				begin
					set @I_ReturnMessage='ServerMessage:小米整机条码：'+@SerialNumber +' 信息已经存在，不可录入！'
					return -1
				end
			    --获更新前的记录
			   select @TModels = Models from CommodityInspectionItem  where SerialNumber=@SerialNumber and IsCancel=0 

			 
				Update CommodityInspectionItem set 
			    ReturnedMaterialBadnessReason=@ReturnedMaterialBadnessReason,
			    RealBadnessReason=@RealBadnessReason,
			    IdentifyTheSingle=@IdentifyTheSingle,
			    AppearanceProblem=@AppearanceProblem,
				BatchNumber=@BatchNumber,
			    Remarks=@Remarks,
				IsOriginal=@IsOriginal,
				IsAtt=@IsAtt,modifydate = GETDATE(),
			    ResourceId=@I_ResourceId,
			    UserId=@I_OrBitUserId,
				CommodityInspectionDate=CONVERT(varchar(100), GETDATE(), 111),
				SwingingBase=@TSwingingBase,
			    RemoteControl=@TRemoteControl,
				InstructionBook=@TInstructionBook,
				CommodityInspectionPerson=@PersonNumber,
				ObligateOptions1=@ObligateOptions1,
				ObligateOptions2=@ObligateOptions2,
				ObligateOptions3=@ObligateOptions3  where SerialNumber=@SerialNumber and IsCancel=0

		
		       select @CommodityInspectionName as CommodityInspectionName,@TModels as Models,@SerialNumber as SerialNumber,@ReturnedMaterialBadnessReason as ReturnedMaterialBadnessReason,@RealBadnessReason as RealBadnessReason
				
				set @I_ReturnMessage='ServerMessage:整机条码：'+@SerialNumber +' 信息录入更新成功！'
				return 0

	end
	else
	begin
		if exists(select 1 from CommodityInspectionItem where SerialNumber=@SerialNumber AND IsCancel = 0)
		begin
			set @I_ReturnMessage='ServerMessage：您输入的SN号已经存在！'
			return -1
		end
		
		if ISNULL(@I_ParentPKId,'')='CMDS0000001C'  ---如果为小米机型，需要将生产信息写至CommodityInspectionItemInfo 及附件采集项表 EMRAssembly
		begin
			select @SN=SN,@CodeContent=CodeContent,@BT_MAC=BT_MAC,@Assm_MN=Assm_MN,@Assm_SN=Assm_SN,@ETH_MAC=ETH_MAC 
			 from OrderSetItem where Assm_SN=@SerialNumber	
			



			IF NOT EXISTS(SELECT TOP 1 1 FROM OrderSetItem WITH(NOLOCK) where Assm_SN=@SerialNumber	)
			BEGIN
				
				IF NOT EXISTS ( SELECT TOP 1 1 FROM dbo.CommodityInspectionPack a
								INNER JOIN dbo.OrderSetItem b ON Assm_SN = a.SerialNumber
								WHERE NewSerialNumber = @SerialNumber )
				BEGIN
					SET @I_ReturnMessage='ServerMessage：您输入的小米ASN码不存在生产记录，不可录入！！'
					return -1
				END
			end
			--插入一行数据
    		EXEC [dbo].[SysGetObjectPKId] @ObjectName = 'CommodityInspectionItem', @PKID=@CommodityInspectionItemId OUTPUT
			Insert into CommodityInspectionItem(
					 CommodityInspectionItemId,
					 CommodityInspectionId,
					 Models,
					 SerialNumber,
					 IsOriginal,
					 IsAtt,
					 ReturnedMaterialBadnessReason,
					 RealBadnessReason,
					 IdentifyTheSingle,
					 BatchNumber,
					 AppearanceProblem,
					 Remarks,
					 CommodityInspectionPerson,
					 ResourceId,
					 UserId,
					 CommodityInspectionDate,
					 SwingingBase,
					 RemoteControl,
					 InstructionBook,
					 ObligateOptions1,
					 ObligateOptions2,
					 ObligateOptions3,modifydate
		  )Values(
					 @CommodityInspectionItemId,
					 @I_ParentPKId,
					 @Models,
					 @SerialNumber,
					 @IsOriginal,
					 @IsAtt,
					 @ReturnedMaterialBadnessReason,
					 @RealBadnessReason,
					 @IdentifyTheSingle,
					 @BatchNumber,
					 @AppearanceProblem,
					 @Remarks,
					 @PersonNumber,
					 @I_ResourceId,
					 @I_OrBitUserId,
					 CONVERT(varchar(100), GETDATE(), 111),
					 @TSwingingBase,
					 @TRemoteControl,
					 @TInstructionBook,
					 @ObligateOptions1,
					 @ObligateOptions2,
					 @ObligateOptions3,GETDATE())

			--写入CommodityInspectionItemInfo
			EXEC [dbo].[SysGetObjectPKId] @ObjectName = 'CommodityInspectionItemInfo', @PKID=@CommodityInspectionItemInfoId OUTPUT
			insert into CommodityInspectionItemInfo(
						CommodityInspectionItemInfoId,
						CommodityInspectionItemId,
						SN,CodeContent,BT_MAC,Assm_MN,Assm_SN,ETH_MAC 
						)
						values(
						@CommodityInspectionItemInfoId,
						@CommodityInspectionItemId,
						@SN,@CodeContent,@BT_MAC,@Assm_MN,@Assm_SN,@ETH_MAC 
						)
			---获取批号ID
			select @LotId=ISNULL(LotId,'') from Lot where LotSN=@SerialNumber
			---获取附件采集数据
			insert into #Assembly(ItemName,CollectSN)
			select DataChainAssembly.ItemName,DataChainAssembly.CollectSN from DataChainAssembly 
			inner join Workcenter on Workcenter.WorkcenterId=DataChainAssembly.WorkcenterId
			where Workcenter.SiteId in('SIT100000011','SIT100000012','SIT100000013','SIT10000001A') 
			and DataChainAssembly.SpecificationId='SPE1000001BH'
		    and LotId=@LotId

			---写入附件采集项表 EMRAssembly  select * from EMRAssembly
			if exists(select 1 from #Assembly)
			begin
				set @i=0
				select @Rows=count(ItemName)  from #Assembly
				while (@i<@Rows)
				begin
			      set @i=@i+1
					select top 1 @ItemName=ItemName,@CollectSN=CollectSN,@CourrRows=rownum from #Assembly
					EXEC [dbo].[SysGetObjectPKId] @ObjectName = 'EMRAssembly', @PKID=@EMRAssemblyId OUTPUT
					insert into EMRAssembly(
										EMRAssemblyId,
										CommodityInspectionItemId,
										ItemName,
										OldCollectSN,
										NewCollectSN,
										IsCancel,
										CreateDate
									)
									values
									(
										@EMRAssemblyId,
										@CommodityInspectionItemId,
										@ItemName,
										@CollectSN,
										@CollectSN,
										0,
										GETDATE()
									)				
					delete #Assembly where rownum=@CourrRows   
				end
			end

		end
		else
		begin
			--插入一行数据
    		EXEC [dbo].[SysGetObjectPKId] @ObjectName = 'CommodityInspectionItem', @PKID=@CommodityInspectionItemId OUTPUT
			Insert into CommodityInspectionItem(
					 CommodityInspectionItemId,
					 CommodityInspectionId,
					 Models,
					 SerialNumber,
					 IsOriginal,
					 IsAtt,
					 ReturnedMaterialBadnessReason,
					 RealBadnessReason,
					 IdentifyTheSingle,
					 BatchNumber,
					 AppearanceProblem,
					 Remarks,
					 CommodityInspectionPerson,
					 ResourceId,
					 UserId,
					 CommodityInspectionDate,
					 SwingingBase,
					 RemoteControl,
					 InstructionBook,
					 ObligateOptions1,
					 ObligateOptions2,
					 ObligateOptions3
		  )Values(
					 @CommodityInspectionItemId,
					 @I_ParentPKId,
					 @Models,
					 @SerialNumber,
					 @IsOriginal,
					 @IsAtt,
					 @ReturnedMaterialBadnessReason,
					 @RealBadnessReason,
					 @IdentifyTheSingle,
					 @BatchNumber,
					 @AppearanceProblem,
					 @Remarks,
					 @PersonNumber,
					 @I_ResourceId,
					 @I_OrBitUserId,
					 CONVERT(varchar(100), GETDATE(), 111),
					 @TSwingingBase,
					 @TRemoteControl,
					 @TInstructionBook,
					 @ObligateOptions1,
					 @ObligateOptions2,
					 @ObligateOptions3)

		end
				 --插入工序状态
				 if not exists(select 1 from CommodityInspectionWIP where SerialNumber=@SerialNumber and IsCancel=0  )
				 begin
				      EXEC [dbo].[SysGetObjectPKId] @ObjectName = 'CommodityInspectionWIP', @PKID=@CommodityInspectionWIPId OUTPUT
					 insert into CommodityInspectionWIP(CommodityInspectionWIPId,Process,CommodityInspectionName,Models,SerialNumber,ResourceId,UserId)
					 values(@CommodityInspectionWIPId,'维修',@CommodityInspectionName,@Models,@SerialNumber,@I_ResourceId,@I_OrBitUserId)
				 end

				select @CommodityInspectionName as CommodityInspectionName,@Models as Models,@SerialNumber as SerialNumber,@ReturnedMaterialBadnessReason as ReturnedMaterialBadnessReason,@RealBadnessReason as RealBadnessReason
				set @I_ReturnMessage='ServerMessage:整机条码：'+@SerialNumber +' 信息录入增加成功！'
				return 0
	end

END
























