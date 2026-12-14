

-- =============================================
-- Author:		<benson>
-- Create date: <11 19 2015  2:40PM>
-- Description:	为DefectCode创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DefectCodeMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT     
        DefectCodeName,
		DefectCode.IsActivity,
		DefectCodeAlias,
        DefectCodeDescription,
        DefectTypeId,
		DefectType.UserCodeName as DefectTypeName,
		Defectlevel.UserCodeName as DefectLevelName,
        DefectLevelId,
        SysUser.UserName as ModifyUserName,
        ModifyDate
	FROM        DefectCode
	left join UserCode DefectType on DefectType.UserCodeId=DefectCode.DefectTypeId
	left join UserCode Defectlevel on DefectLevel.UserCodeId=DefectCode.DefectLevelId
	left join SysUser on SysUser.UserId=DefectCode.ModifyUserId
	where DefectCodeId=@I_PKId
	return 0

END
