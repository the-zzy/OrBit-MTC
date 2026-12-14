-- =============================================
-- Author:		<Zheng WB>
-- Create date: <2023.05.03>
-- Description:	<获取WorkCenterHoursFile导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[WorkCenterHoursFileTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED



	if @I_PKId<>''
	begin
		SELECT  ROW_NUMBER()OVER(PARTITION BY a.WorkCenterHoursFileId,a.ProductName ORDER BY a.CreateDate desc)AS time, 
			a.WorkCenterHoursFileId,a.Factory,a.DFactory, a.ProductName, a.WorkCenter AS WorkingCenter, a.WorkingHours, a.StandardProduction,
		    a.WorkingSectionNum, a.ControlKey, a.CommUsedTo, a.CommStatus, a.CKSELKZ, State
		      -- ,CASE WHEN a.IsUploadSAP = 0 THEN '否'ELSE '是' END AS IsUploadSAP
			, IsUploadSAP
			--CASE IsUpload
			--	WHEN 0 THEN '0.待上传'
			--	WHEN 1 THEN '1.上传成功'
			--	WHEN 2 THEN '2.上传失败'
			--END AS 上传状态,
			,UploadDesc AS SAP返回信息
			, Operator, a.CreateDate,
			CASE WHEN State = '启用' THEN 1 
			   WHEN State = '待启用' THEN 2
			   ELSE 3 END AS OrderNum 
		INTO #Temp1
		FROM WorkCenterHoursFile a
		LEFT JOIN dbo.ProcessRouteItem b ON b.MATNR=a.ProductName AND b.WERKS = a.Factory
		WHERE a.WorkCenterHoursFileId=@I_PKId
		ORDER BY OrderNum

		SELECT WorkCenterHoursFileId,Factory,DFactory, ProductName, WorkingCenter, WorkingHours, StandardProduction,
		    WorkingSectionNum, ControlKey, CommUsedTo, CommStatus, CKSELKZ, State,IsUploadSAP,
			CASE WHEN SAP返回信息 IN ('修改成功','创建成功') THEN ''ELSE SAP返回信息 END SAP返回信息
			,Operator,CreateDate AS 创建时间
			,CASE WHEN State='启用' THEN '[VBELN:XFZ][State:XFZ]'
							WHEN State='待启用' THEN '[VBELN:X7Z][State:X7Z]'
							WHEN State='停用' THEN '[VBELN:X2Z][State:X2Z]' END AS ColorControlId
							--WHEN StuasCode='40' THEN '[VBELN:XFZ][StuasCode:XFZ]' END AS ColorControlId
		FROM #Temp1	WHERE time = '1'
		--ORDER BY OrderNum

		RETURN 0
	END
		SELECT ROW_NUMBER()OVER(PARTITION BY a.WorkCenterHoursFileId,a.ProductName ORDER BY a.CreateDate DESC)AS time
			,a.WorkCenterHoursFileId,a.Factory,a.DFactory, a.ProductName
			,a.WorkCenter AS WorkingCenter
			,a.WorkingHours,a.StandardProduction
		    ,WorkingSectionNum, ControlKey
			,CommUsedTo
			,CommStatus
			,a.CKSELKZ, State
		   -- ,CASE WHEN a.IsUploadSAP = 0 THEN '否'ELSE '是' END AS IsUploadSAP
			, IsUploadSAP
			--CASE IsUpload
			--	WHEN 0 THEN '0.待上传'
			--	WHEN 1 THEN '1.上传成功'
			--	WHEN 2 THEN '2.上传失败'
			--END AS 上传状态,
			,b.UploadDesc AS SAP返回信息,  
			a.Operator, a.CreateDate,
			CASE WHEN State = '启用' THEN 1 
			   WHEN State = '待启用' THEN 2
			   ELSE 3 END AS OrderNum

		INTO #Temp
		FROM WorkCenterHoursFile a 
		LEFT JOIN dbo.ProcessRouteItem b ON b.MATNR=a.ProductName AND b.WERKS = a.Factory 
		ORDER BY OrderNum

		SELECT WorkCenterHoursFileId,Factory,DFactory, ProductName, WorkingCenter, WorkingHours, StandardProduction,
		    WorkingSectionNum, ControlKey, CommUsedTo, CommStatus, CKSELKZ
			, State
			 ,CASE WHEN State='启用' THEN '[VBELN:XFZ][State:XFZ]'
							WHEN State='待启用' THEN '[VBELN:X7Z][State:X7Z]'
							WHEN State='停用' THEN '[VBELN:X2Z][State:X2Z]' END AS ColorControlId
							--WHEN StuasCode='40' THEN '[VBELN:XFZ][StuasCode:XFZ]' END AS ColorControlId
			,IsUploadSAP,
		 	CASE WHEN SAP返回信息 IN ('修改成功','创建成功') THEN ''ELSE SAP返回信息 END SAP返回信息
			,Operator,CreateDate AS 创建时间
		FROM #Temp	WHERE time = '1'
		--ORDER BY OrderNum
  
					  

	RETURN 0
END






