
CREATE PROCEDURE dbo.Query_AssetKupQueryDoMethod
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
--YYMM,Operator,ObjectType,AssetTypeName,Assetheadid,typecode
@yymm     VARCHAR(10),
@Operator char(20)='',
@ObjectType nvarchar(20)='',          --场地
@AssetTypeName nVARCHAR(30)='',
@Assetheadid  VARCHAR(12)='',
@typecode  VARCHAR(1)='',
@workcenterid VARCHAR(12)='',
@Workcentername VARCHAR(20) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--写入查看日志
	IF CAST(SERVERPROPERTY('MachineName') AS VARCHAR) <> (
                                                           SELECT TOP 1
                                                                    ParameterValue
                                                           FROM     SysParameter
                                                           WHERE    ParameterName = '[Report Server]'
                                                         ) AND @I_OrBitUserName NOT IN ('1001942', '1002873','2061399','1003076','1003153')  --raoym 20240327
	BEGIN
			SET @I_ReturnMessage = 'ServerMessage:当前为生产服务器，查询报表请转到报表服务器.当前 ' + CAST(SERVERPROPERTY('MachineName') AS VARCHAR);
			RETURN -1;
	END;
	declare @SDate int
	declare @EDate INT
    DECLARE @divisionid VARCHAR(12)=''
	DECLARE @yymm2 VARCHAR(10) = ''
	set @SDate=''
	set @EDate=''
	SELECT @divisionid = b.ServiceDivisionid FROM dbo.SysUser a
	INNER JOIN dbo.Division b ON b.DivisionId = a.DivisionId WHERE UserId = @I_OrBitUserId
	DECLARE @divison TABLE (divisionid VARCHAR(12))
	IF @I_OrBitUserName IN('YF1002')
	BEGIN
	    INSERT INTO @divison
	            ( divisionid )
	    SELECT DISTINCT Divisionid   FROM  AssetDetail
	END
	ELSE
	BEGIN
	  INSERT INTO  @divison
	   SELECT DivisionId  FROM dbo.Division WHERE ServiceDivisionid = @divisionid
	   INSERT INTO  @divison
	   VALUES(@divisionid)
	END
	PRINT '222'
	IF ISNULL(@yymm,'')<>''
	BEGIN
		IF LEN(@yymm) <> 6
		BEGIN
			SET @I_ReturnMessage = 'ServerMessage: 点检年月只能是6位数';
			RETURN -1;
		END
	END
	--if ISNULL(@yymm,'')=''
	--begin
		--set @I_ReturnMessage='ServerMessage:请输入点检的年月!'+@Assetheadid
		--return -1
	--end
	--if ISNULL(@EndDate,'')=''
	--begin
	--	set @I_ReturnMessage='ServerMessage:请输入截止日期!'
	--	return -1
	--end
	IF ISNULL(@yymm,'') ='' AND ISNULL(@Assetheadid,'') ='' AND ISNULL(@Operator,'') ='' AND ISNULL(@typecode,'') =''
	BEGIN
       set @I_ReturnMessage='ServerMessage:必须输入一项查询!'
	   RETURN -1
	end
		PRINT '222'
	   --==================--begin
	   -- 1003153 2026.11.23 [老化柜点检柜与负载分笔] ASTQY SubCode；2026.11.25 查询性能优化（见 #UpkeepDay 段）
        SELECT  a.AssetNum, ISNULL(a.SubCode, N'') AS SubCode, b.Descriptionx, f.WorkcenterName, a.CheckYYMM, c.objectType, c.ObjectTypeName, D01, D02, D03,
                D04, D05, D06, D07, D08, D09, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19, D20, D21, D22, D23, D24,
                D25, D26, D27, D28, D29, D30, D31, a.Operator, e.PersonName, CASE D01
                                                                               WHEN '/' THEN '[PReStates:XAY0Z]'
                                                                               ELSE '[PReStates:X4Y0Z]'
                                                                             END AS ColorControlId
		INTO #Temp1
        FROM    dbo.AssetCheck a
        INNER JOIN dbo.AssetDetail b ON ( b.AssetDetailid = a.AssetDetailid )
        INNER JOIN dbo.AssetHead q ON ( q.AssetHeadid = a.Assetheadid )
        INNER JOIN dbo.AssetTypeObject c ON (
             c.AssetTypeObjectid = a.AssetTypeObjectId AND c.AssetHeadid = a.Assetheadid
                                            )
        LEFT JOIN dbo.PersonInfo e ON ( e.PersonNumber = a.Operator )
        LEFT JOIN dbo.Workcenter f ON ( f.WorkcenterId = a.WorkCenterId )
        LEFT JOIN @divison k ON k.divisionid = b.Divisionid
        WHERE ISNULL(a.AssetTypeObjectId, '') <> ''
              AND (ISNULL(@yymm, '') = '' OR a.CheckYYMM = @yymm)
              AND (ISNULL(@Operator, '') = '' OR a.Operator = @Operator)
              AND (ISNULL(@Assetheadid, '') = '' OR b.AssetHeadid = @Assetheadid)
              AND (ISNULL(@typecode, '') = '' OR LEFT(c.Value, 1) = @typecode)
              AND (ISNULL(@workcenterid, '') = '' OR f.WorkcenterId = @workcenterid)
              AND (ISNULL(@AssetTypeName, '') = '' OR RTRIM(q.AssetTypeName) = RTRIM(@AssetTypeName))
              AND (@I_OrBitUserName = 'YF1002' OR k.divisionid IS NOT NULL);
        CREATE CLUSTERED INDEX IX_Temp1_Asset ON #Temp1 (AssetNum, SubCode);
        IF ISNULL(@yymm, '') <> ''
            SET @yymm2 = LEFT(@yymm, 4) + '-' + RIGHT(@yymm, 2) + '-01';
        ELSE
            SET @yymm2 = NULL;
		IF @I_Sender = 'AssetKeepDayQuery'
		BEGIN
			SELECT a.EquipmentNum, b.Descriptionx, a.WorkcenterName, a.CheckDate, a.DealType, a.CheckItem, a.CheckItemResult, a.Operator, d.PersonName, c.PersonName AS AuditUser, a.CreateDate
			FROM EquipmentUpkeep a
        	INNER JOIN dbo.AssetDetail b ON a.EquipmentNum = b.AssetNum
			LEFT JOIN personinfo e ON b.Operator = e.PersonNumber
			LEFT JOIN PersonInfo d ON a.Operator = d.PersonNumber
			LEFT JOIN PersonInfo c ON a.AuditUser = c.PersonNumber
			WHERE a.CreateDate >= @yymm2 AND a.CreateDate < DATEADD(MONTH, 1, @yymm2)
			AND (ISNULL(@Operator, '') = '' OR b.Operator = @Operator)
			AND (ISNULL(@Assetheadid, '') = '' OR b.AssetHeadid = @Assetheadid)
			AND (ISNULL(@Workcentername, '') = '' OR a.WorkcenterName = @Workcentername)
			GROUP BY a.EquipmentNum, b.Descriptionx, a.WorkcenterName, a.CheckDate, a.DealType, a.CheckItem, a.CheckItemResult, a.Operator, d.PersonName, c.PersonName, a.CreateDate
			ORDER BY a.DealType asc ,a.CheckDate DESC, a.EquipmentNum asc
			DROP TABLE #Temp1;
			RETURN 0;
		END
        -- 1003153 2026.11.25 [ASTQY 性能] 月内 Upkeep 先按设备+日聚合，避免与 EquipmentUpkeep 大表笛卡尔膨胀；走现有 IX_EquipmentUpkeep_CreateDate
        CREATE TABLE #UpkeepDay
        (
            EquipmentNum VARCHAR(30) NOT NULL,
            SubCode NVARCHAR(50) NOT NULL,
            Dd INT NOT NULL,
            Ts VARCHAR(20) NULL
        );
        IF ISNULL(@yymm, '') <> ''
        BEGIN
            INSERT INTO #UpkeepDay
            (
                EquipmentNum,
                SubCode,
                Dd,
                Ts
            )
            SELECT b.EquipmentNum,
                   ISNULL(b.SubCode, N'') AS SubCode,
                   DATEPART(DAY, b.CreateDate) AS Dd,
                   CONVERT(VARCHAR(20), MAX(b.CreateDate), 120) AS Ts
            FROM dbo.EquipmentUpkeep b WITH (NOLOCK)
            WHERE b.CreateDate >= @yymm2
                  AND b.CreateDate < DATEADD(MONTH, 1, @yymm2)
                  AND EXISTS (
                      SELECT 1
                      FROM #Temp1 t
                      WHERE t.AssetNum = b.EquipmentNum
                            AND t.SubCode = ISNULL(b.SubCode, N'')
                  )
            GROUP BY b.EquipmentNum, ISNULL(b.SubCode, N''), DATEPART(DAY, b.CreateDate);
            CREATE CLUSTERED INDEX IX_UpkeepDay ON #UpkeepDay (EquipmentNum, SubCode, Dd);
        END;
        SELECT a.AssetNum,
               a.SubCode,
               a.Descriptionx,
               a.WorkcenterName,
               a.CheckYYMM,
               a.objectType,
               a.ObjectTypeName,
               a.D01,
               MAX(CASE WHEN u.Dd = 1 THEN u.Ts ELSE '' END) AS T01,
               a.D02,
               MAX(CASE WHEN u.Dd = 2 THEN u.Ts ELSE '' END) AS T02,
               a.D03,
               MAX(CASE WHEN u.Dd = 3 THEN u.Ts ELSE '' END) AS T03,
               a.D04,
               MAX(CASE WHEN u.Dd = 4 THEN u.Ts ELSE '' END) AS T04,
               a.D05,
               MAX(CASE WHEN u.Dd = 5 THEN u.Ts ELSE '' END) AS T05,
               a.D06,
               MAX(CASE WHEN u.Dd = 6 THEN u.Ts ELSE '' END) AS T06,
               a.D07,
               MAX(CASE WHEN u.Dd = 7 THEN u.Ts ELSE '' END) AS T07,
               a.D08,
               MAX(CASE WHEN u.Dd = 8 THEN u.Ts ELSE '' END) AS T08,
               a.D09,
               MAX(CASE WHEN u.Dd = 9 THEN u.Ts ELSE '' END) AS T09,
               a.D10,
               MAX(CASE WHEN u.Dd = 10 THEN u.Ts ELSE '' END) AS T10,
               a.D11,
               MAX(CASE WHEN u.Dd = 11 THEN u.Ts ELSE '' END) AS T11,
               a.D12,
               MAX(CASE WHEN u.Dd = 12 THEN u.Ts ELSE '' END) AS T12,
               a.D13,
               MAX(CASE WHEN u.Dd = 13 THEN u.Ts ELSE '' END) AS T13,
               a.D14,
               MAX(CASE WHEN u.Dd = 14 THEN u.Ts ELSE '' END) AS T14,
               a.D15,
               MAX(CASE WHEN u.Dd = 15 THEN u.Ts ELSE '' END) AS T15,
               a.D16,
               MAX(CASE WHEN u.Dd = 16 THEN u.Ts ELSE '' END) AS T16,
               a.D17,
               MAX(CASE WHEN u.Dd = 17 THEN u.Ts ELSE '' END) AS T17,
               a.D18,
               MAX(CASE WHEN u.Dd = 18 THEN u.Ts ELSE '' END) AS T18,
               a.D19,
               MAX(CASE WHEN u.Dd = 19 THEN u.Ts ELSE '' END) AS T19,
               a.D20,
               MAX(CASE WHEN u.Dd = 20 THEN u.Ts ELSE '' END) AS T20,
               a.D21,
               MAX(CASE WHEN u.Dd = 21 THEN u.Ts ELSE '' END) AS T21,
               a.D22,
               MAX(CASE WHEN u.Dd = 22 THEN u.Ts ELSE '' END) AS T22,
               a.D23,
               MAX(CASE WHEN u.Dd = 23 THEN u.Ts ELSE '' END) AS T23,
               a.D24,
               MAX(CASE WHEN u.Dd = 24 THEN u.Ts ELSE '' END) AS T24,
               a.D25,
               MAX(CASE WHEN u.Dd = 25 THEN u.Ts ELSE '' END) AS T25,
               a.D26,
               MAX(CASE WHEN u.Dd = 26 THEN u.Ts ELSE '' END) AS T26,
               a.D27,
               MAX(CASE WHEN u.Dd = 27 THEN u.Ts ELSE '' END) AS T27,
               a.D28,
               MAX(CASE WHEN u.Dd = 28 THEN u.Ts ELSE '' END) AS T28,
               a.D29,
               MAX(CASE WHEN u.Dd = 29 THEN u.Ts ELSE '' END) AS T29,
               a.D30,
               MAX(CASE WHEN u.Dd = 30 THEN u.Ts ELSE '' END) AS T30,
               a.D31,
               MAX(CASE WHEN u.Dd = 31 THEN u.Ts ELSE '' END) AS T31,
               a.Operator,
               a.PersonName
        FROM #Temp1 a
        LEFT JOIN #UpkeepDay u ON u.EquipmentNum = a.AssetNum AND u.SubCode = a.SubCode
        GROUP BY a.AssetNum,
                 a.SubCode,
                 a.Descriptionx,
                 a.WorkcenterName,
                 a.CheckYYMM,
                 a.objectType,
                 a.ObjectTypeName,
                 a.D01,
                 a.D02,
                 a.D03,
                 a.D04,
                 a.D05,
                 a.D06,
                 a.D07,
                 a.D08,
                 a.D09,
                 a.D10,
                 a.D11,
                 a.D12,
                 a.D13,
                 a.D14,
                 a.D15,
                 a.D16,
                 a.D17,
                 a.D18,
                 a.D19,
                 a.D20,
                 a.D21,
                 a.D22,
                 a.D23,
                 a.D24,
                 a.D25,
                 a.D26,
                 a.D27,
                 a.D28,
                 a.D29,
                 a.D30,
                 a.D31,
                 a.Operator,
                 a.PersonName;
        DROP TABLE #UpkeepDay;
        DROP TABLE #Temp1;
	   --==================--end
	return 0
END
