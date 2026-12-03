
-- =============================================
-- Author:		<andraw>
-- Create date: <09 23 2016 10:37AM>
-- Description:	为CommodityInspectionItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CommodityInspectionItemMainView]
@I_PKId char(12) =''		,		--主键
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)=''
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	DECLARE @PersonNumber NVARCHAR(20)=''
	SELECT @PersonNumber = CommodityInspectionPerson FROM CommodityInspectionItem WHERE UserId = @I_OrBitUserId

			SELECT  
			    CommodityInspectionItemId,   
                SerialNumber,
				--CommodityInspectionDate,
                 Models,               
				 IsOriginal,
				 BatchNumber,
				 IdentifyTheSingle,
				 SwingingBase,
				 RemoteControl,
				 devision,DepartName,
				 scraptype,
				 Scrapzoone,attechment,pol,backshellng,backboardng,preboxng,servicesweb,

				 CommodityInspectionId,AppearanceProblem,@PersonNumber AS PersonNumber,
				   
				 remarks
   
			FROM  CommodityInspectionItem    
			where CommodityInspectionItemId=@I_PKId
			return 0

END