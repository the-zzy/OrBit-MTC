-- =============================================
-- Author:		<Billy>
-- Create date: <2020-07-06>
-- Description:	创建库位范围
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Cell_CreateCell_DoMethod]
    @I_Sender NVARCHAR(200) = '' ,                    --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,      --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,                     --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,                --插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,             --过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,                    --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,             --用户名
    @I_ResourceId CHAR(12) = '' ,                     --资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,              --资源名
    @I_PKId CHAR(12) = '' ,                           --主键
    @I_ParentPKId CHAR(12) = '' ,                     --父级主键
    @I_Parameter NVARCHAR(4000) = '',                   --插件参数
--以上变量为服务固定接口参数，必须在每一个过程中实现。

@CellNameLft nvarchar(50)='',
@IsMobileCell  Bit=0,
@IsSingleProduct bit=0,
@MainBeginNO int=0,
@MainEndNO int=0,
@MinBeginNO int=0,
@MinEndNO int=0

--用户变量结束
AS
BEGIN
    -- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    --执行SaveData,注意：以下过程必须根据业务的需求进行调整
    --如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

Begin try
	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	declare @CellId char(12)
	declare @CellName nvarchar(50)
	declare @CellDescription nvarchar(200)
	declare @CellNumber char(3)

	declare @LightControlId char(12)
	declare @LightControlBarCode nvarchar(50)
	DECLARE @list TABLE(pkid VARCHAR(12))

	declare @LightControlItemId char(12)
	declare @ItemNumber char(3)
	declare @LCSint INT
    
	DECLARE @TCellNameLft NVARCHAR(50) = ''

	IF @I_Sender = 'FreeLock'
	BEGIN

      IF ISNULL(@I_Parameter,'') =''
	    SET @I_Parameter = @I_PKId
      IF ISNULL(@I_Parameter,'') =''
	  BEGIN
         Set @I_ReturnMessage='ServerMessage：请选择要解锁的行，可多选'
	     RETURN -1
	  END
      INSERT INTO @list
              ( pkid )
        SELECT RTRIM(parameter_Value) FROM dbo.ConvertParameterToTable(@I_Parameter,';')

	  IF NOT EXISTS(SELECT TOP 1 1 FROM @list a
	     INNER JOIN cell b ON b.CellId = a.pkid WHERE lock = 1 AND ISNULL(b.Locktime,'') <= DATEADD(MINUTE,-20, GETDATE()))
	   BEGIN
	     Set @I_ReturnMessage='ServerMessage:没有锁定的记录'
         RETURN -1
	   END

	  -- SELECT DATEDIFF(MINUTE,-20, GETDATE())
	
       UPDATE b SET b.lock = 0,b.Locktime = null  FROM @list a
	     INNER JOIN cell b ON b.CellId = a.pkid
		WHERE b.Locktime <= DATEADD(MINUTE,-20, GETDATE()) 
	   Set @I_ReturnMessage='ServerMessage:解锁成功！'
	  RETURN 0
	end

	   
	declare  @LightControlItem Table
	(
		LightControlItemId char(12) ,
		LightControlId char(12),
		ItemNumber char(3),
		CreateUser nvarchar(50),
		CreateDate Datetime default getdate(),
		ModifyUser nvarchar(50),
		ModifyDate Datetime default getdate()
	)

	declare @CellTempTable table
	(
		 CellId  char(12),
		 CellName  nvarchar(30),
		 CellDescription  nvarchar(50),
		 FactoryId  char(12),
		 DivisionId  char(12),
		 WorkcenterId  char(12),
		 IsAllProduct  bit,
		 IsSingleProduct bit,
		 IPAddress  nvarchar(50),
		 LightControlItemId  char(12),
		 IsActivity  bit,
		 IsDefault  bit,
		 IsMobileCell bit,
		 CreateDate  datetime default getdate()
	)

	declare @Cell_Item table
	(
		CellNumber nvarchar(50),
		ItemNumber nvarchar(50)
	)

	Insert into @Cell_Item (CellNumber,ItemNumber)
	VALUES 
	('001','079'),
	('002','080'),
	('003','081'),
	('004','082'),
	('005','083'),
	('006','084'),
	('007','085'),
	('008','086'),
	('009','087'),
	('010','088'),
	('011','089'),
	('012','090'),
	('013','091'),
	('014','092'),
	('015','093'),
	('016','094'),
	('017','095'),
	('018','096'),
	('019','097'),
	('020','098'),
	('021','078'),
	('022','077'),
	('023','076'),
	('024','075'),
	('025','074'),
	('026','073'),
	('027','072'),
	('028','071'),
	('029','070'),
	('030','069'),
	('031','068'),
	('032','067'),
	('033','066'),
	('034','065'),
	('035','064'),
	('036','063'),
	('037','062'),
	('038','061'),
	('039','060'),
	('040','059'),
	('041','058'),
	('042','057'),
	('043','056'),
	('044','055'),
	('045','054'),
	('046','053'),
	('047','027'),
	('048','028'),
	('049','029'),
	('050','030'),
	('051','031'),
	('052','032'),
	('053','033'),
	('054','034'),
	('055','035'),
	('056','036'),
	('057','037'),
	('058','038'),
	('059','039'),
	('060','040'),
	('061','041'),
	('062','042'),
	('063','043'),
	('064','044'),
	('065','045'),
	('066','046'),
	('067','047'),
	('068','048'),
	('069','049'),
	('070','050'),
	('071','051'),
	('072','052'),
	('073','026'),
	('074','025'),
	('075','024'),
	('076','023'),
	('077','022'),
	('078','021'),
	('079','020'),
	('080','019'),
	('081','018'),
	('082','017'),
	('083','016'),
	('084','015'),
	('085','014'),
	('086','013'),
	('087','012'),
	('088','011'),
	('089','010'),
	('090','009'),
	('091','008'),
	('092','007'),
	('093','006'),
	('094','005'),
	('095','004'),
	('096','003'),
	('097','002'),
	('098','001'),
	('099','118'),
	('100','117'),
	('101','116'),
	('102','115'),
	('103','114'),
	('104','113'),
	('105','112'),
	('106','111'),
	('107','110'),
	('108','109'),
	('109','108'),
	('110','107'),
	('111','106'),
	('112','105'),
	('113','104'),
	('114','103'),
	('115','102'),
	('116','101'),
	('117','100'),
	('118','099'),
	('119','119'),
	('120','120'),
	('121','121'),
	('122','122'),
	('123','123'),
	('124','124'),
	('125','125'),
	('126','126'),
	('127','127'),
	('128','128'),
	('129','129'),
	('130','130'),
	('131','131'),
	('132','132'),
	('133','133'),
	('134','134'),
	('135','135'),
	('136','136'),
	('137','137'),
	('138','138'),
	('139','139'),
	('140','140'),
	('141','141'),
	('142','142'),
	('143','143'),
	('144','144'),
	('145','170'),
	('146','169'),
	('147','168'),
	('148','167'),
	('149','166'),
	('150','165'),
	('151','164'),
	('152','163'),
	('153','162'),
	('154','161'),
	('155','160'),
	('156','159'),
	('157','158'),
	('158','157'),
	('159','156'),
	('160','155'),
	('161','154'),
	('162','153'),
	('163','152'),
	('164','151'),
	('165','150'),
	('166','149'),
	('167','148'),
	('168','147'),
	('169','146'),
	('170','145'),
	('171','171'),
	('172','172'),
	('173','173'),
	('174','174'),
	('175','175'),
	('176','176'),
	('177','177'),
	('178','178'),
	('179','179'),
	('180','180'),
	('181','181'),
	('182','182'),
	('183','183'),
	('184','184'),
	('185','185'),
	('186','186'),
	('187','187'),
	('188','188'),
	('189','189'),
	('190','190'),
	('191','191'),
	('192','192'),
	('193','193'),
	('194','194'),
	('195','195'),
	('196','196'),
    ('197','197'),
    ('198','198'),
    ('199','199'),
    ('200','200'),
    ('201','201'),
    ('202','202'),
    ('203','203'),
    ('204','204'),
    ('205','205'),
    ('206','206'),
    ('207','207'),
    ('208','208'),
    ('209','209'),
    ('210','210'),
    ('211','211'),
    ('212','212'),
    ('213','213'),
    ('214','214'),
    ('215','215'),
    ('216','216'),
    ('217','217'),
    ('218','218'),
    ('219','219'),
    ('220','220'),
    ('221','221'),
    ('222','222'),
    ('223','223'),
    ('224','224'),
    ('225','225'),
    ('226','226'),
    ('227','227'),
    ('228','228'),
    ('229','229'),
    ('230','230'),
    ('231','231'),
    ('232','232'),
    ('233','233'),
    ('234','234'),
    ('235','235'),
    ('236','236'),
    ('237','237'),
    ('238','238'),
    ('239','239'),
    ('240','240'),
    ('241','241'),
    ('242','242'),
    ('243','243'),
    ('244','244'),
    ('245','245'),
    ('246','246'),
    ('247','247'),
    ('248','248'),
    ('249','249'),
    ('250','250'),
    ('251','251'),
    ('252','252'),
    ('253','253'),
    ('254','254'),
    ('255','255'),
    ('256','256'),
    ('257','257'),
    ('258','258'),
    ('259','259'),
    ('260','260'),
    ('261','261'),
    ('262','262'),
    ('263','263'),
    ('264','264'),
    ('265','265'),
    ('266','266'),
    ('267','267'),
    ('268','268'),
    ('269','269'),
    ('270','270'),
    ('271','271'),
    ('272','272'),
    ('273','273'),
    ('274','274'),
    ('275','275'),
    ('276','276'),
    ('277','277'),
    ('278','278'),
    ('279','279'),
    ('280','280'),
    ('281','281'),
    ('282','282'),
    ('283','283'),
    ('284','284'),
    ('285','285'),
    ('286','286'),
    ('287','287'),
    ('288','288'),
    ('289','289'),
    ('290','290'),
    ('291','291'),
    ('292','292'),
    ('293','293'),
    ('294','294'),
    ('295','295'),
    ('296','296'),
    ('297','297'),
    ('298','298'),
    ('299','299'),
    ('300','300'),
    ('301','301'),
    ('302','302'),
    ('303','303'),
    ('304','304'),
    ('305','305'),
    ('306','306'),
    ('307','307'),
    ('308','308'),
    ('309','309'),
    ('310','310'),
    ('311','311'),
    ('312','312'),
    ('313','313'),
    ('314','314'),
    ('315','315'),
    ('316','316'),
    ('317','317'),
    ('318','318'),
    ('319','319'),
    ('320','320'),
    ('321','321'),
    ('322','322'),
    ('323','323'),
    ('324','324'),
    ('325','325'),
    ('326','326'),
    ('327','327'),
    ('328','328'),
    ('329','329'),
    ('330','330'),
    ('331','331'),
    ('332','332'),
    ('333','333'),
    ('334','334'),
    ('335','335'),
    ('336','336'),
    ('337','337'),
    ('338','338'),
    ('339','339'),
    ('340','340'),
    ('341','341'),
    ('342','342'),
    ('343','343'),
    ('344','344'),
    ('345','345'),
    ('346','346'),
    ('347','347'),
    ('348','348'),
    ('349','349'),
    ('350','350'),
    ('351','351'),
    ('352','352'),
    ('353','353'),
    ('354','354'),
    ('355','355'),
    ('356','356'),
    ('357','357'),
    ('358','358'),
    ('359','359'),
    ('360','360'),
    ('361','361'),
    ('362','362'),
    ('363','363'),
    ('364','364'),
    ('365','365'),
    ('366','366'),
    ('367','367'),
    ('368','368'),
    ('369','369'),
    ('370','370'),
    ('371','371'),
    ('372','372'),
    ('373','373'),
    ('374','374'),
    ('375','375'),
    ('376','376'),
    ('377','377'),
    ('378','378'),
    ('379','379'),
    ('380','380'),
    ('381','381'),
    ('382','382'),
    ('383','383'),
    ('384','384'),
    ('385','385'),
    ('386','386'),
    ('387','387'),
    ('388','388'),
    ('389','389'),
    ('390','390'),
    ('391','391'),
    ('392','392'),
    ('393','393'),
    ('394','394'),
    ('395','395'),
    ('396','396'),
    ('397','397'),
    ('398','398'),
    ('399','399'),
    ('400','400'),
    ('401','401'),
    ('402','402'),
    ('403','403'),
    ('404','404'),
    ('405','405'),
    ('406','406'),
    ('407','407'),
    ('408','408'),
    ('409','409'),
    ('410','410'),
    ('411','411'),
    ('412','412'),
    ('413','413'),
    ('414','414'),
    ('415','415'),
    ('416','416'),
    ('417','417'),
    ('418','418'),
    ('419','419'),
    ('420','420'),
    ('421','421'),
    ('422','422'),
    ('423','423'),
    ('424','424'),
    ('425','425'),
    ('426','426'),
    ('427','427'),
    ('428','428'),
    ('429','429'),
    ('430','430'),
    ('431','431'),
    ('432','432'),
    ('433','433'),
    ('434','434'),
    ('435','435'),
    ('436','436'),
    ('437','437'),
    ('438','438'),
    ('439','439'),
    ('440','440'),
    ('441','441'),
    ('442','442'),
    ('443','443'),
    ('444','444'),
    ('445','445'),
    ('446','446'),
    ('447','447'),
    ('448','448'),
    ('449','449'),
    ('450','450'),
    ('451','451'),
    ('452','452'),
    ('453','453'),
    ('454','454'),
    ('455','455'),
    ('456','456'),
    ('457','457'),
    ('458','458'),
    ('459','459'),
    ('460','460'),
    ('461','461'),
    ('462','462'),
    ('463','463'),
    ('464','464'),
    ('465','465'),
    ('466','466'),
    ('467','467'),
    ('468','468'),
    ('469','469'),
    ('470','470'),
    ('471','471'),
    ('472','472'),
    ('473','473'),
    ('474','474'),
    ('475','475'),
    ('476','476'),
    ('477','477'),
    ('478','478'),
    ('479','479'),
    ('480','480');

	



	while(@MainBeginNO<=@MainEndNO)
	Begin
		
		Set @MinBeginNO=1
		While (@MinBeginNO<=@MinEndNO)
		Begin

			Set @CellId=''
			Set @CellName=''
			Set @CellDescription=''
			Set @CellNumber=''

			Set @LightControlId=''
			Set @LightControlBarCode=''

			Set @LightControlItemId=''
			Set @ItemNumber=''
			Set @LCSint=0
			

			--生成库位编码
			Set  @CellName= rtrim( ltrim(@CellNameLft))+   right( '000'+cast(@MainBeginNO as nvarchar(3))  ,3) +'_'+  right( '000'+cast(@MinBeginNO as nvarchar(3))  ,3)

			If ( right(@CellNameLft,3) = 'DZ/')
				Set @CellDescription='1栋2楼 电子仓 ' +  right( '000'+cast(@MainBeginNO as nvarchar(3))  ,3) +'_'+  right( '000'+cast(@MinBeginNO as nvarchar(3))  ,3)  +'货架号'
			else If ( right(@CellNameLft,3) = 'IC/')
				Set @CellDescription='1栋2楼 IC仓 ' +  right( '000'+cast(@MainBeginNO as nvarchar(3))  ,3) +'_'+  right( '000'+cast(@MinBeginNO as nvarchar(3))  ,3)  +'货架号'
			else If ( right(@CellNameLft,3) = 'WJ/')
				Set @CellDescription='1栋2楼 五金仓 ' +  right( '000'+cast(@MainBeginNO as nvarchar(3))  ,3) +'_'+  right( '000'+cast(@MinBeginNO as nvarchar(3))  ,3)  +'货架号'
			else If ( right(@CellNameLft,3) = 'ZH/')
				Set @CellDescription='1栋2楼 综合仓 ' +  right( '000'+cast(@MainBeginNO as nvarchar(3))  ,3) +'_'+  right( '000'+cast(@MinBeginNO as nvarchar(3))  ,3)  +'货架号'
			else If ( right(@CellNameLft,6) = 'SMTYD/')
				Set @CellDescription='1栋2楼 SMT车间移动料车 ' +  right( '000'+cast(@MainBeginNO as nvarchar(3))  ,3) +'_'+  right( '000'+cast(@MinBeginNO as nvarchar(3))  ,3)  +'货架号'
			
			--生成货架号
			Set @CellNumber= right( '000'+cast(@MinBeginNO as nvarchar(3))  ,3)

			--写入灯控板
			if @IsMobileCell=0
			Begin
				Set @LCSint= CEILING(cast(@MinBeginNO as decimal(18,2))/54)
				Set @LightControlBarCode= rtrim( ltrim(@CellNameLft))+   right( '000'+cast(@MainBeginNO as nvarchar(3))  ,3)  +'DK' + right( '00'+cast(@LCSint as nvarchar(2))  ,2)
				Select @ItemNumber= @CellNumber
			end
			else
			BEGIN
				IF CHARINDEX('/',@CellNameLft) > 0
				BEGIN
					SET @TCellNameLft = REPLACE(@CellNameLft,'/','')
				END

				SET @LightControlBarCode= rtrim( ltrim(@TCellNameLft))+   right( '000'+cast(@MainBeginNO as nvarchar(3))  ,3)  
				--生成灯控编号
				Select @ItemNumber= ItemNumber from @Cell_Item where CellNumber=@CellNumber
			End

			--写入灯控主表
			select @LightControlId=LightControlId from LightControl where LightControlBarCode=@LightControlBarCode
			If IsNull(@LightControlId,'')=''
			Begin
				Exec SysGetObjectPKId  @ObjectId = '' ,   @ObjectName = N'LightControl' , 	  @PKID = @LightControlId OUTPUT 

				insert into LightControl
				(
				    LightControlId ,
				    FactoryId ,
				    DivisionId ,
				    LightControlBarCode ,
				    IPAddress ,
				    Port ,
				    IsActivate ,
					IsMobile,
				    CreateUser ,
				    Createdate
				)
				VALUES
				(
				    @LightControlId ,       -- LightControlID - char(12)
				    @FactoryId ,      -- FactoryId - char(12)
				    @DivisionId,       -- DivisionId - char(12)
				    @LightControlBarCode ,      -- LightControlBarCode - nvarchar(50)
				    N'' ,      -- IPAddress - nvarchar(50)
				    N'' ,      -- Port - nvarchar(50)
				    1 ,     -- IsActivate - bit
					@IsMobileCell,
				    @I_OrBitUserName,      -- CreateUser - nvarchar(50)
				    GETDATE () -- Createdate - datetime
				)
			End			

			--写入灯控明细表，灯控编号
			Select @LightControlItemId=LightControlItemId from LightControlItem where LightControlId=@LightControlId and ItemNumber=@ItemNumber
			If IsNull(@LightControlItemId,'')=''
			Begin
				Exec SysGetObjectPKId  @ObjectId = '' ,   @ObjectName = N'LightControlItem' , 	  @PKID = @LightControlItemId OUTPUT 
			End
			insert into @LightControlItem
			(
			    LightControlItemId ,
			    LightControlId ,
			    ItemNumber ,
			    CreateUser ,
			    CreateDate ,
			    ModifyUser ,
			    ModifyDate
			)
			VALUES
			(
			    @LightControlItemId ,         -- LightControlItemId - char(12)
			    @LightControlId ,         -- LightControlId - char(12)
			    @ItemNumber ,         -- ItemNumber - char(3)
			    @I_OrBitUserName ,        -- CreateUser - nvarchar(50)
			    GETDATE () , -- CreateDate - datetime
			    @I_OrBitUserName ,        -- ModifyUser - nvarchar(50)
			    GETDATE ()   -- ModifyDate - datetime
			)
			
			--判断写入库位
			Select @CellId=CellId from Cell where CellName=@CellName
			If IsNull(@CellId,'')=''
			Begin
				Exec SysGetObjectPKId  @ObjectId = '' ,   @ObjectName = N'Cell' , 	  @PKID = @CellId OUTPUT 
			End
			insert into @CellTempTable
			(
				CellId ,
				CellName ,
				CellDescription ,
				FactoryId ,
				DivisionId ,
				WorkcenterId ,
				IsAllProduct ,
				IsSingleProduct,
				IPAddress ,
				LightControlItemId ,
				IsActivity ,
				IsDefault ,
				IsMobileCell ,
				CreateDate
			)
			VALUES
			(
				@CellId ,                   -- CellId - char(12)
				@CellName ,                 -- CellName - nvarchar(30)
				@CellDescription ,          -- CellDescription - nvarchar(50)
				@FactoryId ,                -- FactoryId - char(12)
				@DivisionId ,               -- DivisionId - char(12)
				'' ,                        -- WorkcenterId - char(12)
				1 ,                         -- IsAllProduct - bit
				@IsSingleProduct,
				N'' ,                       -- IPAddress - nvarchar(50)
				@LightControlItemId , -- LightControlId - char(12)
				1 ,                         -- IsActivity - bit
				0 ,                         -- IsDefault - bit
				@IsMobileCell, GETDATE ()   -- CreateDate - datetime
			)

			Set @MinBeginNO+=1

		End
		
		Set @MainBeginNO+=1
	End


	Update LightControlItem
	Set
		ModifyUser=@I_OrBitUserName,
		ModifyDate=getdate()
	from
		LightControlItem
	inner join @LightControlItem LCI on LCI.LightControlItemId = LightControlItem.LightControlItemId

	Insert into LightControlItem
	(
	    LightControlItemId ,
	    LightControlId ,
	    ItemNumber ,
	    CreateUser ,
	    CreateDate ,
	    ModifyUser ,
	    ModifyDate
	)
	Select * from @LightControlItem 
	WHERE LightControlItemId not in(Select LightControlItemId from LightControlItem)
	and ISNULL(ItemNumber,'') <>''

	--更新库位信息
	--if @IsMobileCell=1
		Update Cell
		Set
			Cell.CellDescription=CTT.CellDescription,
			IsMobileCell=@IsMobileCell,
			IsSingleProduct=@IsSingleProduct,
			LightControlItemId=CTT.LightControlItemId
		from
			Cell
		Inner join @CellTempTable CTT on CTT.CellId = Cell.CellId

	insert into Cell
	(
	    CellId ,
	    CellName ,
	    CellDescription ,
	    FactoryId ,
	    DivisionId ,
	    WorkcenterId ,
	    IsAllProduct ,
		IsSingleProduct,
	    IPAddress ,
	    LightControlItemId ,
	    IsActivity ,
	    IsDefault ,
		IsMobileCell,
	    CreateDate
	)
	Select * from @CellTempTable where CellId not in(Select CellId from Cell)

	UPDATE dbo.Cell SET
		dbo.Cell.CellHeader = CASE 
			WHEN ISNULL(@IsMobileCell,0) = 0 THEN REPLACE(LEFT(Cell.CellName,CHARINDEX('_',dbo.Cell.CellName)-1 ),'/','') 
			WHEN ISNULL(@IsMobileCell,0) = 1 THEN REPLACE(LEFT(Cell.CellName,CHARINDEX('_',dbo.Cell.CellName)-1 ),'/','')
			ELSE dbo.Cell.CellHeader end
	WHERE EXISTS(
		SELECT 1
		FROM @CellTempTable AS TA
		WHERE TA.CellId = dbo.Cell.CellId
	)

	 Set @I_ReturnMessage='ServerMessage:库位生成完成!'
    RETURN 0

end TRY
begin catch

	Set @I_ReturnMessage='ServerMessage:'+ cast(ERROR_LINE() as nvarchar(10)) +','+ ERROR_MESSAGE()
	Return -1


End CATCH
END


