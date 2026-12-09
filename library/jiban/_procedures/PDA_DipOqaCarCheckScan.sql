

--exec PDA_KDPalletScan02
--@I_Sender = 'PalletQtyShow',
--@PalletSN='PZZ213000063200002'
-- =============================================
-- Author:		<OrBit benson>
-- Create date: <2019.12.10>
-- Description:	散件装栈扫描
-- =============================================
CREATE PROCEDURE  [dbo].[PDA_DipOqaCarCheckScan]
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
--Operator,CarNumber,PersonName
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@CarNumber nvarchar(50)='',
@PersonName VARCHAR(40)='',
@Result NVARCHAR(50)=''


AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	declare @Enter nvarchar(50)=''
	DECLARE @LoadOperator VARCHAR(20)=''
	declare @MOId nchar(12)=''
	declare @MOName nvarchar(50)=''
	DECLARE @WorkCenterid VARCHAR(12)=''
	DECLARE @Workcentername VARCHAR(30)=''
	DECLARE @ProductName VARCHAR(40)=''
	DECLARE @Qty INT =0

	 

	IF @I_Sender = 'CheckCarScanShow'
	BEGIN
	    IF NOT EXISTS(SELECT TOP 1 1 FROM dbo.Burnlot WHERE burnNO = @CarNumber)
		BEGIN
           SET @I_ReturnMessage='ServerMessage:车号 ['+@CarNumber+'] 无装车记录'+@Enter
    	   SELECT '' as CarNumber,'0' as Qty  
		   SET @I_ExceptionFieldName ='CarNumber'
		   RETURN -1
		END
		SET @Qty = 0
        SELECT @CarNumber =burnNO,@moid = MAX(moid), @Qty = COUNT(1),@WorkCenterid = MAX(Workcenterid),
		@LoadOperator = MAX(CreateOperator) 
		 FROM 
		dbo.Burnlot WHERE burnNO = @CarNumber  GROUP BY burnNO
		SELECT @Workcentername = WorkcenterName FROM dbo.Workcenter WHERE WorkcenterId = @WorkCenterid
		SELECT @MOName = RIGHT(moname,10),@ProductName = b.ProductName FROM mo a
		  INNER JOIN productroot b ON b.DefaultProductId = a.ProductId
		 WHERE moid  = @moid 
		 SELECT @PersonName = PersonName FROM dbo.PersonInfo WHERE PersonNumber = @LoadOperator
        SELECT @PersonName AS PersonName,@CarNumber AS CarNumber,@Qty AS QtyOnCar,@LoadOperator AS LoadOperator,
		@Workcentername AS WorkCenter,@MOName AS Moname,@ProductName AS Productname,@MOName AS Moname,'' AS RESULT
	    SET @I_ReturnMessage='ServerMessage:扫描检查 ['+@CarNumber+'] 成功!'+@Enter
		SET @I_ExceptionFieldName ='CarNumber'
		RETURN 0
	END
	IF @I_Sender ='CheckCarConfirm'
	BEGIN
      IF  ISNULL(@Result,'')=''
	  BEGIN
        SET @I_ReturnMessage='ServerMessage:请输入判定结果'+@Enter
		SET @I_ExceptionFieldName ='Result'
		RETURN -1
	  END
      
	    UPDATE  dbo.Burnlot SET QcResult = @Result WHERE burnNO = @CarNumber
		SELECT '' AS CarNumber,'' AS Result
	    SET @I_ReturnMessage='ServerMessage:车号 ['+@CarNumber+'] 检查确定完成'+@Enter
		SET @I_ExceptionFieldName ='CarNumber'
		RETURN 0
	end

  
	--select '' as palletSN,'' as Qty
	return 0
end
