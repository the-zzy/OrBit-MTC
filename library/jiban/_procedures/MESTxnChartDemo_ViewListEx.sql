
-- =============================================
-- Author:		<OBit Team  H.R.>
-- Create date: <2014.2.15>
-- Description:	<获取Chart-Demo>
-- Rev:1.00
-- =============================================
Create PROCEDURE [dbo].[MESTxnChartDemo_ViewListEx] 
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@QueryParameter nvarchar(100)=''	--值列表级联时使用
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	if @QueryParameter='P0501'
	begin
		select 1 as GanttSeries, 'Order 1' as GanttTask ,CAST('2014-1-1 8:00' as datetime) as StartTime,CAST('2014-1-1 9:15' as datetime) as EndTime, '11' as GanttID , '22' as GanttLinkTo, 0.8 as GanttPercentComplete, 'Henry' as GanttOwner
            UNION
            select 2 as GanttSeries, 'Order 2' as GanttTask ,CAST('2014-1-1 9:00' as datetime) as StartTime,CAST('2014-1-1 10:30' as datetime) as EndTime, '22' as GanttID, '33' as GanttLinkTo, 0.8 as GanttPercentComplete, 'Tom' as GanttOwner
            UNION
            select 3 as GanttSeries,  'Order 3' as GanttTask ,CAST('2014-1-1 11:00' as datetime) as StartTime,CAST('2014-1-1 12:15' as datetime) as EndTime, '33' as GanttID, '' as GanttLinkTo, 0.8 as GanttPercentComplete, 'Ada' as GanttOwner
            UNION
            select 4 as GanttSeries, 'Order 4' as GanttTask ,CAST('2014-1-1 14:35' as datetime) as StartTime,CAST('2014-1-1 16:45' as datetime) as EndTime, '44' as GanttID, '' as GanttLinkTo, 0.8 as GanttPercentComplete, 'Jim' as GanttOwner 
		return;
	end
	
	SELECT getdate() as DateA, 10 as FieldA, 20 as FieldB, 30 as FieldC, 40 as FieldE, 23 as FieldF
                UNION
           SELECT getdate()-1 as DateA, 40 as FieldA, 34 as FieldB, 27 as FieldC, 45 as FieldE, 13 as FieldF
                UNION
           SELECT getdate()-2 as DateA, 18 as FieldA, 23 as FieldB, 10 as FieldC, 38 as FieldE, 52 as FieldF
                UNION
           SELECT getdate()-3 as DateA, 55 as FieldA, 22 as FieldB, 37 as FieldC, 19 as FieldE, 41 as FieldF

END

