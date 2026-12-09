
-- =============================================
-- Author:		<OrBit Team Andraw>
-- Create date: <2016.11.22>
-- Description:	EMR 数据链概要查询
-- =============================================
CREATE PROCEDURE  [dbo].[CommodityInspectionWIPQueryDoMethod]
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
@DataChainListId nvarchar(50)='',
@StartDate datetime =null,
@EndDate datetime =null,
@SerialNumber nvarchar(50)='',
@PCBBarCodeSN nvarchar(50)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED


	        -- 读写数据库分开提示
	if CAST(SERVERPROPERTY('MachineName') as varchar)<>(select top 1 ParameterValue from SysParameter where ParameterName='[Report Server]')
	begin
		set @I_ReturnMessage='ServerMessage:当前为生产服务器，查询报表请转到报表服务器.'
		return -1
	end

	--单个整机条码状态
	declare @Tb1 table( 
	                  Id int identity(1,1),
					  Process  nvarchar(50) null,                --工序
					  CommodityInspectionName nvarchar(50) null ,--客户
					  Models nvarchar(50) null,                  --机型
					  SerialNumber nvarchar(50) null             --整机条码
					  )
     --批量整机条码状态（开始日期、结束日期）
	 	declare @Tb2 table( 
	                  Id int identity(1,1),
					  Process  nvarchar(50) null,                --工序
                      Qty  int null			  
					  )
      declare @Qty int=0

	  --节点顺序
	  create table #tb3 (id  int identity(1,1),Process nvarchar(50) null) 
	  insert into #tb3(Process)
	  select '商检报告' as  Process
	  union  all
	  select '维修' as Process
	  union  all
	  select '测试' as Process
	  union  all
	  select '包装' as Process
	  union  all
	  select '完成' as Process


	if ISNULL (@DataChainListId,'') not in('01-批号历史(All History)','02-批号明细(WIPCurrentDate)','03-批号差异明细(WIPCurrentDifferentiation)','03-工序明细(WIPCurrentDate)')
	begin
	     set @I_ReturnMessage='ServerMessage:数据链列表：'+@DataChainListId+'非法'
	     return -1 
	end


	--整机单个查询
	if ISNULL (@DataChainListId,'') ='01-批号历史(All History)' and ISNULL (@SerialNumber,'')<>''  and  exists(select 1 from CommodityInspectionItem where SerialNumber=@SerialNumber and IsCancel=0 )
	begin
	     if  ISNULL (@PCBBarCodeSN,'')<>''
		 begin
		 	   set @I_ReturnMessage='ServerMessage:PCB条码不能有数值。'
	          return -1 
		 end

		  --商检报告工位
		  if exists(select 1 from CommodityInspectionItem where SerialNumber=@SerialNumber and IsCancel=0)
		  begin
		     insert into @Tb1(Process,CommodityInspectionName,Models,SerialNumber)
			 select '商检报告' as Process ,CommodityInspection.CommodityInspectionName,CommodityInspectionItem.Models,CommodityInspectionItem.SerialNumber   from CommodityInspectionItem 
			                    inner join CommodityInspection on CommodityInspection.CommodityInspectionId=CommodityInspectionItem.CommodityInspectionId
			                             where CommodityInspectionItem.SerialNumber=@SerialNumber and CommodityInspectionItem.IsCancel=0                
		  end
		  --维修工位
		  if exists(select 1 from CommodityInspectionRepair where SerialNumber=@SerialNumber and IsCancel=0)
		  begin
		     insert into @Tb1(Process,CommodityInspectionName,Models,SerialNumber)
			 select '维修' as Process ,CommodityInspectionRepair.CommodityInspectionName,CommodityInspectionRepair.Models,CommodityInspectionRepair.SerialNumber   from CommodityInspectionRepair 
			                             where CommodityInspectionRepair.SerialNumber=@SerialNumber and CommodityInspectionRepair.IsCancel=0                
		  end
	  	  --测试工位
		  if exists(select 1 from CommodityInspectionTest where SerialNumber=@SerialNumber and IsCancel=0)
		  begin
		     insert into @Tb1(Process,CommodityInspectionName,Models,SerialNumber)
			 select '测试' as Process ,CommodityInspectionTest.CommodityInspectionName,CommodityInspectionTest.Models,CommodityInspectionTest.SerialNumber   from CommodityInspectionTest 
			                             where CommodityInspectionTest.SerialNumber=@SerialNumber and CommodityInspectionTest.IsCancel=0                
		  end
	  	  --包装工位
		  if exists(select 1 from CommodityInspectionPack where SerialNumber=@SerialNumber and IsCancel=0)
		  begin
		     insert into @Tb1(Process,CommodityInspectionName,Models,SerialNumber)
			 select '包装' as Process ,CommodityInspectionPack.CommodityInspectionName,CommodityInspectionPack.Models,CommodityInspectionPack.SerialNumber   from CommodityInspectionPack 
			                             where CommodityInspectionPack.SerialNumber=@SerialNumber and CommodityInspectionPack.IsCancel=0                
		  end
	      --返回数据集
	      select @DataChainListId as DataChainListId,Id,Process,CommodityInspectionName,Models, SerialNumber as SSerialNumber from @Tb1  order by Id
	      return 0
	end

	--PCB 单个查询
	if ISNULL (@DataChainListId,'') ='01-批号历史(All History)' and  ISNULL (@PCBBarCodeSN,'')<>''  and exists(select 1 from CommodityInspectionPCBRepair where BarCodeSN=@PCBBarCodeSN and IsCancel=0 )
	begin
			if  ISNULL (@SerialNumber,'')<>''
			begin
		 		set @I_ReturnMessage='ServerMessage:整机条码不能有数值。'
				return -1 
			end



			 insert into @Tb1(Process,CommodityInspectionName,Models,SerialNumber)
			 select 'PCB 维修' as Process ,CommodityInspectionPCBRepair.CommodityInspectionName,CommodityInspectionPCBRepair.Models,CommodityInspectionPCBRepair.BarCodeSN SerialNumber   from CommodityInspectionPCBRepair 
			                             where CommodityInspectionPCBRepair.BarCodeSN=@PCBBarCodeSN and CommodityInspectionPCBRepair.IsCancel=0  
		     
			 --返回数据集
	        select @DataChainListId as DataChainListId,Id,Process,CommodityInspectionName,Models, SerialNumber as SSerialNumber from @Tb1  order by Id
	        return 0

	end

	----

    if ISNULL (@DataChainListId,'') ='02-批号明细(WIPCurrentDate)'
	begin

	      if ISNULL (@StartDate,'')='' 
		  begin
		       set @I_ReturnMessage='ServerMessage:请选择开始日期'
	           return -1
		  end
	  	  if ISNULL (@EndDate,'')='' 
		  begin
		       set @I_ReturnMessage='ServerMessage:请选择结束日期'
			   return -1
		  end
	
		   --商检报告工位
		  if exists(select 1 from CommodityInspectionItem where CommodityInspectionItem.CommodityInspectionDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0)
		  begin
		     select @Qty= COUNT(CommodityInspectionItemId) from CommodityInspectionItem where CommodityInspectionItem.CommodityInspectionDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0 
		     insert into @Tb2(Process,Qty)
			 select '商检报告' as Process ,cast (@Qty as nvarchar) as Qty
			                 
		  end
		  --维修工位
		  if exists(select 1 from CommodityInspectionRepair where CommodityInspectionRepair.RepairDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0)
		  begin
		     select @Qty= COUNT(CommodityInspectionRepairId) from CommodityInspectionRepair where CommodityInspectionRepair.RepairDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0 
		     insert into @Tb2(Process,Qty)
			 select '维修' as Process ,cast (@Qty as nvarchar) as Qty             
		  end
	  	  --测试工位
		  if exists(select 1 from CommodityInspectionTest where CommodityInspectionTest.TestDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0)
		  begin
			 select @Qty= COUNT(CommodityInspectionTestId) from CommodityInspectionTest where CommodityInspectionTest.TestDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0 
		     insert into @Tb2(Process,Qty)
			 select '测试' as Process ,cast (@Qty as nvarchar) as Qty               
		  end
	  	  --包装工位
		  if exists(select 1 from CommodityInspectionPack where CommodityInspectionPack.PackDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0)
		  begin
		     select @Qty= COUNT(CommodityInspectionPackId) from CommodityInspectionPack where CommodityInspectionPack.PackDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0 
		     insert into @Tb2(Process,Qty)
			 select '包装' as Process , cast (@Qty as nvarchar) as Qty                 
		  end
		  --PCB 维修工位
		  if exists(select 1 from CommodityInspectionPCBRepair where CommodityInspectionPCBRepair.RepairDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0)
		  begin
		     select @Qty= COUNT(CommodityInspectionPCBRepairId) from CommodityInspectionPCBRepair where CommodityInspectionPCBRepair.RepairDate between  CONVERT(varchar(100), @StartDate, 111)  and  CONVERT(varchar(100), @EndDate, 111) and IsCancel=0 
		     insert into @Tb2(Process,Qty)
			 select 'PCB 维修' as Process , cast (@Qty as nvarchar) as Qty                 
		  end




		  select Process, CONVERT(varchar(100), @StartDate, 111) as StartDate, CONVERT(varchar(100), @EndDate, 111) as EndDate,Qty 总数 from @tb2 order by Id

	     return 0

	end
	if ISNULL (@DataChainListId,'') ='03-工序明细(WIPCurrentDate)'
	begin
            select  CommodityInspectionWIP.Process,count(SerialNumber) LotWIPQty   from CommodityInspectionWIP 
		                inner  join #tb3 on #tb3.Process=CommodityInspectionWIP.Process
		                               group by CommodityInspectionWIP.Process,#tb3.id    order by #tb3.id

	       return 0



	end

	drop table #tb3


END
