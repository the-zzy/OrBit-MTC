

-- =============================================
-- Author:		<OrBit Andraw>
-- Create Date: <2016.09.23>
-- Description:	商检报告补印
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_CommodityInspectionItemEditDoMethod]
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
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现
@CommodityInspectionAId char(12)='',
@SerialNumber varchar(50)='',
@BadnessReason nvarchar(50)='',
@RealBadnessReason nvarchar(50)='',
@scraptype  nvarchar(20) ='',
@scrapzone   NVARCHAR(20)=''


AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
    
		
		declare @CommodityInspectionName nvarchar(100)=''
		declare @Process nvarchar(50)=''
		DECLARE @CommodityReasonid VARCHAR(12)=''

		if ISNULL(@I_PKid,'')=''
		begin
			set @I_ReturnMessage='请选择一行数据,请检查!'
			return -1
		end 
           IF @I_Sender = 'CommodityInspectionItemEdit'
             BEGIN 


              IF EXISTS ( SELECT 1
                          FROM   CommodityInspectionItem
                          WHERE  CommodityInspectionItemId = @I_PKid )
              BEGIN
                    SELECT @SerialNumber = SerialNumber
                    FROM   CommodityInspectionItem
                    WHERE  CommodityInspectionItemId = @I_PKid
              END 

              IF ISNULL(@SerialNumber, '') = ''
              BEGIN
                    SET @I_ReturnMessage = '你所选择行没有整机条码,请检查!'
                    RETURN -1
              END

              IF ISNULL(@CommodityInspectionAId, '') = ''
              BEGIN
                    SET @I_ReturnMessage = '请选择整机条码[' + @SerialNumber + ']对应要修改的客户!'
                    RETURN -1
              END
       
              IF NOT EXISTS ( SELECT   1
                              FROM     CommodityInspection
                              WHERE    CommodityInspectionId = @CommodityInspectionAId )
              BEGIN
                    SET @I_ReturnMessage = '你所选的客户不存在，请检查!'
                    RETURN -1
              END
	
              SELECT @Process
              FROM   CommodityInspectionWIP
              WHERE  SerialNumber = @SerialNumber AND IsCancel = 0
              IF ISNULL(@Process, '') = '包装'
              BEGIN
                    SET @I_ReturnMessage = '你所选机器[ ' + @SerialNumber + ' ]已经包装，不允许修改客户!'
                    RETURN -1
              END
              IF ISNULL(@Process, '') = '完成'
              BEGIN
                    SET @I_ReturnMessage = '你所选机器[ ' + @SerialNumber + ' ]已经商检完成，不允许修改客户!'
                    RETURN -1
              END
         
              SELECT @CommodityInspectionName = CommodityInspectionName
              FROM   CommodityInspection
              WHERE  CommodityInspectionId = @CommodityInspectionAId

		--更新商检明细表
              UPDATE CommodityInspectionItem
              SET    CommodityInspectionId = @CommodityInspectionAId
              WHERE  CommodityInspectionItemId = @I_PKid
		
		--更新工序表
              IF EXISTS ( SELECT 1
                          FROM   CommodityInspectionWIP
                          WHERE  SerialNumber = @SerialNumber )
              BEGIN
                    UPDATE CommodityInspectionWIP
                    SET    CommodityInspectionName = @CommodityInspectionName
                    WHERE  SerialNumber = @SerialNumber
              END
		--更新维修表
              IF EXISTS ( SELECT 1
                          FROM   CommodityInspectionRepair
                          WHERE  SerialNumber = @SerialNumber )
              BEGIN
                    UPDATE CommodityInspectionRepair
                    SET    CommodityInspectionName = @CommodityInspectionName
                    WHERE  SerialNumber = @SerialNumber
              END
		--更新测试表
              IF EXISTS ( SELECT 1
                          FROM   CommodityInspectionTest
                          WHERE  SerialNumber = @SerialNumber )
              BEGIN
                    UPDATE CommodityInspectionTest
                    SET    CommodityInspectionName = @CommodityInspectionName
                    WHERE  SerialNumber = @SerialNumber
              END

        END
        IF @I_Sender = 'CommodityInspectionadd'
		BEGIN
		    --@BadnessReason nvarchar(50)='',
            ---@RealBadnessReason nvarchar(50)=''
	       IF EXISTS(SELECT TOP 1 1 FROM dbo.CommodityReason WHERE CommodityInspectionItemId = @i_pkid AND CustomerReturnTxt = @BadnessReason)
		   BEGIN
               SET @I_ReturnMessage = 'Messageserver:条码：'+ RTRIM(@SerialNumber)+'中，客退原因：'  + RTRIM(RTRIM(@BadnessReason)) +'已存在不能增加' 
               RETURN -1
		   end
		   IF EXISTS(SELECT TOP 1 1 FROM dbo.CommodityReason WHERE CommodityInspectionItemId = @i_pkid AND CustomerReturnTxt = @RealBadnessReason)
		   BEGIN
               SET @I_ReturnMessage = 'Messageserver:条码：'+ RTRIM(@SerialNumber)+'中，实际原因：'  + RTRIM(RTRIM(@realBadnessReason)) +'已存在不能增加' 
               RETURN -1
		   end
		    IF ISNULL(@BadnessReason,'') =''
			BEGIN
               SET @I_ReturnMessage = '请输入客退原因!'
               RETURN -1
			END
            IF ISNULL(@RealBadnessReason,'') =''
			BEGIN
               SET @I_ReturnMessage = '请输入真实原因!'
               RETURN -1
			end
			EXEC SysGetObjectPKId '' ,'CommodityReason' ,@CommodityReasonId OUTPUT;
			INSERT INTO CommodityReason(CommodityReasonid,CommodityInspectionItemId,CustomerReturnTxt,RelalNgReasonTxt,ScrapType,ScrapZone)
			VALUES(@CommodityReasonid,@I_PKid,@BadnessReason,@RealBadnessReason,@scraptype,@scrapzone)
			UPDATE CommodityInspectionItem 
			    SET ReturnedMaterialBadnessReason = CASE WHEN ISNULL(ReturnedMaterialBadnessReason,'') = '' THEN RTRIM(@BadnessReason) ELSE 
				                          RTRIM(ReturnedMaterialBadnessReason) + '/'+ RTRIM(@BadnessReason) end,
				    RealBadnessReason =  CASE WHEN ISNULL(RealBadnessReason,'') ='' THEN  RTRIM(@RealBadnessReason) ELSE
					                      RTRIM(RealBadnessReason)+ '/' + RTRIM(@RealBadnessReason) end,
					ScrapType = CASE WHEN ISNULL(ScrapType,'') ='' THEN RTRIM(@scraptype) ELSE RTRIM( ScrapType) + '/' + RTRIM(@scraptype)  END,
					Scrapzoone = CASE WHEN ISNULL(Scrapzoone,'') ='' THEN RTRIM(@scrapzone) ELSE RTRIM(Scrapzoone) +'/'+  RTRIM(@scrapzone) END

					WHERE CommodityInspectionItemId = @I_PKid
			   

			set @I_ReturnMessage='ServerMessage:整机条码[ '+@SerialNumber +'],修改成功！'
		    RETURN 0
          --- SELECT * FROM dbo.CommodityReason
		end

		set @I_ReturnMessage='ServerMessage:整机条码[ '+@SerialNumber +' ]对应客户修改为[ '+@CommodityInspectionName+' ],修改成功！'
		return 0


END
 









