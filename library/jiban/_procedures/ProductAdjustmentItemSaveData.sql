
CREATE PROCEDURE [dbo].[ProductAdjustmentItemSaveData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_IsNewRow bit = 0 output,				--向客户端报告是否是新行
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
@ProductAdjustmentItemId char(12)='',
@ProductAdjustmentId  char(12)='',
@LineSequence nvarchar(50)='',
@BeUOMName  nvarchar(50)='',
@AFUOMName  nvarchar(50)='',
@TransferQty  decimal(18,6)=0,	 
@IssueTransferQty decimal(18,6)=0,	 
@IssuePutWayQty decimal(18,6)=0,
@CreateUserName  nvarchar(50)='',
@BeProductName nvarchar(50)='',
@AFProductName nvarchar(50)='',
@BeProductDescription nvarchar(50)='',
@AFProductDescription nvarchar(50)='',
@BeWareHouseName nvarchar(50)='',
@AFWareHouseName nvarchar(50)='',
@CreateDate datetime=null,
@IsIQCOK bit=0
--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	/* ------------------------------------------------------------------
	   0. 基础参数校验（与原逻辑一致）
	   ------------------------------------------------------------------ */
	DECLARE @PK char(12) = @I_PKId
	IF ISNULL(@PK,'') = ''
		SET @PK = @ProductAdjustmentItemId

	IF ISNULL(@PK,'')=''
	BEGIN
		SET @I_ReturnMessage='ServerMessage: 未选中行，请检查'
		RETURN -1
	END

	IF  ISNULL(@BeWareHouseName,'')='' OR ISNULL(@AFWareHouseName,'')=''
	BEGIN
		SET @I_ReturnMessage='ServerMessage: 仓位不能为空，请检查'
		RETURN -1
	END

	/* ------------------------------------------------------------------
	   1. 「转换数量」修改授权白名单
	      匹配登录名(UserName) 或 内部 UserId，二者命中其一即授权
	   ------------------------------------------------------------------ */
	DECLARE @AllowModifyQtyUser TABLE (UserName nvarchar(50) NOT NULL, UserId char(12) NOT NULL)
	INSERT INTO @AllowModifyQtyUser (UserName, UserId) VALUES
		(N'CK1072', 'SUR1000004LY')		-- 陈海生

	DECLARE @CanModifyQty bit = 0
	IF EXISTS (
		SELECT 1 FROM @AllowModifyQtyUser
		WHERE  UPPER(LTRIM(RTRIM(UserName))) = UPPER(LTRIM(RTRIM(ISNULL(@I_OrBitUserName, N''))))
		    OR (RTRIM(UserId) <> '' AND RTRIM(UserId) = RTRIM(ISNULL(@I_OrBitUserId, '')))
	)
		SET @CanModifyQty = 1

	/* ------------------------------------------------------------------
	   2. 读取原值 + 判定数量是否被改动
	   ------------------------------------------------------------------ */
	DECLARE @NewTransferQty      decimal(18,4) = CONVERT(decimal(18,4), ROUND(ISNULL(@TransferQty, 0), 4))
	DECLARE @OldTransferQty      decimal(18,4) = 0
	DECLARE @OldIssueTransferQty decimal(18,4) = 0
	DECLARE @OldIssuePutWayQty   decimal(18,4) = 0
	DECLARE @UpLoadDate          datetime
	DECLARE @BillStatus          nvarchar(50)
	DECLARE @BillNo              nvarchar(50)
	DECLARE @QtyChanged          bit = 0
	DECLARE @ErrMsg              nvarchar(500) = NULL

	DECLARE @bewarehouseid CHAR(12)=''
	DECLARE @AFwarehouseid CHAR(12)=''

	SELECT @bewarehouseid=WorkcenterId FROM dbo.Workcenter WITH (NOLOCK) WHERE WorkcenterName = @BeWareHouseName
	SELECT @AFwarehouseid=WorkcenterId FROM dbo.Workcenter WITH (NOLOCK) WHERE WorkcenterName = @AFWareHouseName

	BEGIN TRY
		BEGIN TRANSACTION

		SELECT @OldTransferQty      = ISNULL(i.TransferQty, 0),
		       @OldIssueTransferQty = ISNULL(i.IssueTransferQty, 0),
		       @OldIssuePutWayQty   = ISNULL(i.IssuePutWayQty, 0),
		       @UpLoadDate          = i.UpLoadDate,
		       @BillStatus          = a.ProductAjustBillStatus,
		       @BillNo              = a.ProductAjustBillNO
		FROM dbo.ProductAdjustmentItem i WITH (UPDLOCK, ROWLOCK)
		LEFT JOIN dbo.ProductAdjustment a WITH (NOLOCK)
		       ON a.ProductAdjustmentId = i.ProductAdjustmentId
		WHERE i.ProductAdjustmentItemId = @PK

		IF @@ROWCOUNT = 0
			SET @ErrMsg = N'明细行不存在或已被删除，请刷新后重试'
		ELSE
		BEGIN
			IF ABS(@NewTransferQty - @OldTransferQty) >= 0.0001
				SET @QtyChanged = 1

			IF @QtyChanged = 1
			BEGIN
				IF @CanModifyQty = 0
					SET @ErrMsg = N'「转换数量」仅授权账号可修改（当前账号：'
					            + ISNULL(NULLIF(RTRIM(@I_OrBitUserName), ''), N'未知')
					            + N'）。如需调整，请联系 IT。'

				ELSE IF ISNULL(@BillStatus, N'') NOT IN (N'20', N'30', N'3C')
					SET @ErrMsg = N'单据[' + ISNULL(@BillNo, N'') + N']当前状态为[' + ISNULL(@BillStatus, N'') + N']，'
					            + N'仅 20 / 30 / 3C 状态的单据允许修改转换数量。'

				ELSE IF @UpLoadDate IS NOT NULL
					SET @ErrMsg = N'单据[' + ISNULL(@BillNo, N'') + N']该明细已于 '
					            + CONVERT(nvarchar(19), @UpLoadDate, 120)
					            + N' 上传 SAP，不允许再修改转换数量。'

				ELSE IF @OldIssuePutWayQty > 0
					SET @ErrMsg = N'该明细已上架数量为 ' + CONVERT(nvarchar(50), @OldIssuePutWayQty)
					            + N'，不允许修改转换数量。'

				ELSE IF @NewTransferQty <= 0
					SET @ErrMsg = N'转换数量必须大于 0。'

				ELSE IF @NewTransferQty < @OldIssueTransferQty
					SET @ErrMsg = N'转换数量(' + CONVERT(nvarchar(50), @NewTransferQty)
					            + N')不能小于已转换数量(' + CONVERT(nvarchar(50), @OldIssueTransferQty)
					            + N')，否则该行将无法继续扫码。'
			END
		END

		/* --------------------------------------------------------------
		   3. 校验失败：整笔回滚（仓位也不保存），返回明确原因
		   -------------------------------------------------------------- */
		IF @ErrMsg IS NOT NULL
		BEGIN
			ROLLBACK TRANSACTION
			SET @I_ExceptionFieldName = CASE WHEN @QtyChanged = 1 THEN 'TransferQty' ELSE '' END
			SET @I_ReturnMessage = 'ServerMessage: ' + @ErrMsg
			RETURN -1
		END

		/* --------------------------------------------------------------
		   4. 落库：仓位 + 转换数量（一次更新，保持原仓库逻辑）
		   -------------------------------------------------------------- */
		UPDATE dbo.ProductAdjustmentItem
		SET    BEWareHouseId = @bewarehouseid,
		       AFWareHouseId = @AFwarehouseid,
		       TransferQty   = @NewTransferQty
		WHERE  ProductAdjustmentItemId = @PK

		COMMIT TRANSACTION
	END TRY
	BEGIN CATCH
		IF @@TRANCOUNT > 0
			ROLLBACK TRANSACTION
		SET @I_ReturnMessage = 'ServerMessage: 保存失败：' + ERROR_MESSAGE()
		RETURN -1
	END CATCH

	/* ------------------------------------------------------------------
	   5. 返回消息（改数量时带新旧值，便于现场核对）
	   ------------------------------------------------------------------ */
	IF @QtyChanged = 1
		SET @I_ReturnMessage = 'ServerMessage: 修改成功（转换数量 '
		                     + CONVERT(nvarchar(50), @OldTransferQty) + ' → '
		                     + CONVERT(nvarchar(50), @NewTransferQty) + '）'
	ELSE
		SET @I_ReturnMessage='ServerMessage: 修改成功'

	RETURN 0
END
