
-- =============================================
-- Author:		<yf1002>
-- Create date: <06 26 2018  8:54AM>
-- Description:	为IQCObject创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCObjectTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	DECLARE @sql VARCHAR(MAX)=''
	DECLARE @obj VARCHAR(400)=''
	DECLARE @prdhead VARCHAR(3)=''
	DECLARE @productid VARCHAR(12) =''
	DECLARE @iqcreportid VARCHAR(12)=''
	DECLARE @value1      NVARCHAR(30)=''
	DECLARE @value2      NVARCHAR(30)=''
	DECLARE @value3      NVARCHAR(30)=''
	DECLARE @value4      NVARCHAR(30)=''
	DECLARE @value5      NVARCHAR(30)=''
	DECLARE @value6      NVARCHAR(30)=''
	DECLARE @value7      NVARCHAR(30)=''
	DECLARE @value8      NVARCHAR(30)=''
	DECLARE @value9      NVARCHAR(30)=''
	DECLARE @fieldname   NVARCHAR(30)=''
	DECLARE @value       NVARCHAR(20)=''
	DECLARE @productname VARCHAR(50)=''
	DECLARE @testflag    BIT = 0
	DECLARE @valutxt     NVARCHAR(150)=''
	DECLARE @iqcreportsetupid VARCHAR(12)=''
	DECLARE @stdvalue   DECIMAL(18,4)=0
	DECLARE @checkqty  INT = 0
	--DECLARE @I_ParentPKId      VARCHAR(12)='IQCO00000B37' 

	
	--SET @I_ReturnMessage = 'ServerMessage:'+ 'aaaa'
	--RETURN 0



	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
         -- select * from iqcreportsetup,iqcorder
		   SELECT @productid = a.productid,@prdhead = LEFT(b.prdname,3),@productname = b.prdname,@checkqty = a.Checkqty FROM dbo.IQCOrder a
		       LEFT JOIN product b ON(b.productid = a.productid)
		     WHERE IQCOrderid = @I_ParentPKId 
		SET @SQL = 'SELECT IQCObjectid,   Defect_C_1 AS AQL_C,Defect_C_2 AS 点检C,
			          Defect_Maj_1 AS AQL_MAJ,Defect_Maj_2 AS 点检MAJ,
					  Defect_Min_1 AS AQL_MIN,Defect_Min_2 AS 点检Min'--,
					  ---Size_L AS 长,Size_W AS 宽,Size_H AS 高 '

	        SET @sql = @sql + ',''' +RTRIM(CONVERT(CHAR,ISNULL(@checkqty,0))) +  ''' as 抽检数量' 

		  SELECT @iqcreportid = IQCReportid FROM dbo.IQCReportSetup WHERE  TYPE1 = 'Z01' AND value = @prdhead
		  SELECT @iqcreportid = IQCReportid FROM dbo.IQCReportSetup WHERE  TYPE1 = 'Z01' AND value = @productname

		--select filedname,Value,TestFlag,IQCReportSetupid FROM IQCReportSetup 
	 --  WHERE  TYPE1 = 'Z02' AND iqcreportid = @iqcreportid AND ISNULL(@iqcreportid,'') <>'' ORDER BY TestFlag,FiledName


       declare user_cur cursor for select filedname,Value,TestFlag,IQCReportSetupid FROM IQCReportSetup 
	   WHERE  TYPE1 = 'Z02' AND iqcreportid = @iqcreportid AND ISNULL(@iqcreportid,'') <>'' ORDER BY TestFlag,FiledName
		  open user_cur
		fetch next from user_cur INTO @fieldname,@value,@testflag,@iqcreportsetupid
		 while @@fetch_status=0 
         BEGIN
		    IF ISNULL(@sql,'') <> ''  AND ISNULL(@fieldname,'') <>'' AND RIGHT(RTRIM(@sql),1) <> ','
			   SET @sql = @sql + ' , '
			   
            IF @testflag = 1
			begin
            IF @fieldname = 'Value1'
			  SET @sql = @sql + ' Value1 as ' + @value
            IF @fieldname = 'Value2'
			  SET @sql = @sql +' Value2 as ' + @value
            IF @fieldname = 'Value3'
			  SET @sql = @sql + ' Value3 as ' + @value
			IF @fieldname = 'Value4'
			  SET @sql = @sql + ' Value4 as ' + @value
            IF @fieldname = 'Value5'
			  SET @sql = @sql +' Value5 as ' + @value
            IF @fieldname = 'Value6'
			  SET @sql = @sql + ' Value6 as ' + @value
			IF @fieldname = 'Value7'
			  SET @sql = @sql + ' Value7 as ' + @value
            IF @fieldname = 'Value8'
			  SET @sql = @sql +' Value8 as ' + @value
            IF @fieldname = 'Value9'
			  SET @sql = @sql + ' Value9 as ' + @value

			 IF @fieldname = 'Value10'
			  SET @sql = @sql + ' Value10 as ' + @value
			 IF @fieldname = 'Value11'
			  SET @sql = @sql + ' Value11 as ' + @value
            IF @fieldname = 'Value12'
			  SET @sql = @sql +' Value12 as ' + @value
            IF @fieldname = 'Value13'
			  SET @sql = @sql + ' Value13 as ' + @value
			IF @fieldname = 'Value14'
			  SET @sql = @sql + ' Value14 as ' + @value
            IF @fieldname = 'Value15'
			  SET @sql = @sql +' Value15 as ' + @value
            IF @fieldname = 'Value16'
			  SET @sql = @sql + ' Value16 as ' + @value
			IF @fieldname = 'Value17'
			  SET @sql = @sql + ' Value17 as ' + @value
            IF @fieldname = 'Value18'
			  SET @sql = @sql +' Value18 as ' + @value
            IF @fieldname = 'Value19'
			  SET @sql = @sql + ' Value19 as ' + @value

			IF @fieldname = 'Value20'
			  SET @sql = @sql +' Value20 as ' + @value
            IF @fieldname = 'Value21'
			  SET @sql = @sql + ' Value21 as ' + @value
            IF @fieldname = 'Value22'
			  SET @sql = @sql +' Value22 as ' + @value
            IF @fieldname = 'Value23'
			  SET @sql = @sql + ' Value23 as ' + @value
		  END
          ELSE
          BEGIN
		     SELECT @valutxt = ISNULL(value,'') FROM  IqcobjectItemLot WHERE IqcReportId = @iqcreportid 
			      AND IqcReportSetupid = @iqcreportsetupid AND iqcorderid = @I_ParentPKId
			 SELECT @stdvalue = StdValue FROM IQCReportProduct WHERE IqcReportSetupid = @iqcreportsetupid AND Productid = @productid 
			  IF ISNULL(@valutxt,'') <> '' AND ISNULL(@stdvalue,0) <> 0
			  begin
                SET @sql = @sql + '''' +@valutxt + '/(' +RTRIM(CONVERT(CHAR,@stdvalue)) +  ')'' as ''' + RTRIM(@value) + '/(标准值)''' 
			  end
			-- PRINT  @iqcreportid + '/'+@I_ParentPKId+'/'+ @sql
		  end
		 fetch next from user_cur into @fieldname,@value,@testflag,@iqcreportsetupid
	    end   
	--	PRINT @sql
	   close user_cur 
       deallocate user_cur
	     
		
	--	PRINT @sql
		 SET @SQL = @SQL + ' FROM   IQCObject 
			where IqcOrderid=''' + @I_ParentPKId +'''' 

	 

     --SELECT * FROM dbo.IqcobjectItemLot
	
     -- PRINT @sql
	  EXEC (@sql)
			return 0
	end
			
			--向前台返回所有的数据时执行
			--SELECT   *
			--FROM        IQCObject
			--return 0
END

SELECT * FROM  dbo.IQCReportProduct   
