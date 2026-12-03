
CREATE PROCEDURE [dbo].[PDA_PCNFirstArticleLockManageDoMethod]
    @I_Sender NVARCHAR(200) = '' ,              --客户端执行按钮（Unlock / SetLock）
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT , --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,               --客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,          --插件命令
    @I_OrBitUserId CHAR(12) = '' ,              --用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,       --用户名
    @I_ResourceId CHAR(12) = '' ,               --资源ID
    @I_ResourceName NVARCHAR(100) = '' ,        --资源名
    @I_PKid CHAR(12) = '' ,                     --主键
    @I_ParentPKId CHAR(12) = '' ,               --父级主键
    @I_Parameter NVARCHAR(100) = '' ,           --插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @InputNumber NVARCHAR(50) = '' ,            --批号（页面字段，扫描）
    @SOName NVARCHAR(50) = '' ,                 --订单号（只读回显）
    @MOName NVARCHAR(50) = ''                   --工单号（只读回显）
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @PCNFirstArticleId CHAR(12)   = '';
    DECLARE @IsLocked          BIT        = 0;
    DECLARE @Msg               NVARCHAR(500) = '';
    DECLARE @ExistLotSN        NVARCHAR(80)  = '';
    DECLARE @LotId             CHAR(12)   = '';
    DECLARE @MOId              CHAR(12)   = '';
    DECLARE @IsNewRecord       BIT        = 0;

    ------------------------------------------------------------------
    -- 非按钮调用（进入界面 / 刷新）⇒ 只出网格，不做任何校验与写入
    ------------------------------------------------------------------
    IF ISNULL(@I_Sender, '') NOT IN ( N'PCNUnlock', N'PCNSetLock' )
        GOTO OutputGrid;

    ------------------------------------------------------------------
    -- 校验 1：批号必填
    ------------------------------------------------------------------
    IF ISNULL(@InputNumber, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请扫描批号!';
        SET @I_ExceptionFieldName = 'InputNumber';
        SELECT '' AS InputNumber;
        RETURN -1;
    END;

    ------------------------------------------------------------------
    -- 定位：按批号找锁定行（Iscancel=0；一个订单+工单一行）
    --   加 ORDER BY 取确定性（同一批号理论上只有一行，防御性写法）
    ------------------------------------------------------------------
    SELECT TOP 1
           @PCNFirstArticleId = PCNFirstArticleId ,
           @SOName            = SOName ,
           @MOName            = MOName ,
           @IsLocked          = IsLocked ,
           @LotId             = LotId
    FROM   dbo.PCNFirstArticle WITH ( NOLOCK )
    WHERE  LotSN = @InputNumber
           AND Iscancel = 0
    ORDER  BY CreateDate DESC;

    ------------------------------------------------------------------
    ------------------------------------------------------------------
    -- 校验 2：**解锁**必须有锁定记录（没有记录 = 无锁可解）
    --   ⚠️ 设置锁定不适用：无记录时改从 Lot → MO 反查，见 SetLock 分支
    ------------------------------------------------------------------
    IF @I_Sender = N'PCNUnlock' AND ISNULL(@PCNFirstArticleId, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:批号【' + @InputNumber
                               + '】无 PCN 首件锁定记录，不能解锁!';
        SET @I_ExceptionFieldName = 'InputNumber';
        SELECT '' AS InputNumber;
        RETURN -1;
    END;

    ------------------------------------------------------------------
    -- 按钮 1：解锁 PCNUnlock
    ------------------------------------------------------------------
    IF @I_Sender = N'PCNUnlock'
    BEGIN
        IF @IsLocked = 0
        BEGIN
            -- 幂等：未锁定 ⇒ 不写库，只提示
            SET @Msg = N'批号【' + @InputNumber + N'】当前未锁定，无需解锁。订单号：'
                       + ISNULL(@SOName, '') + N' 工单号：' + ISNULL(@MOName, '');
        END;
        ELSE
        BEGIN
            ----------------------------------------------------------
            -- §U 需求 4：同步解锁**通信正式镜像表**
            --   顺序：先远端、后本地（远端失败 ⇒ 本地不动 ⇒ 两侧仍都锁着，可重试）
            ----------------------------------------------------------
            BEGIN TRY
                UPDATE [192.168.0.246].[OrBitXICH].[dbo].[PCNFirstArticle_Lock]
                SET    IsLocked = 0
                WHERE  LotSN    = @InputNumber
                  AND  IsLocked = 1;
            END TRY
            BEGIN CATCH
                SET @I_ReturnMessage = 'ServerMessage:通信侧同步失败（错误号 '
                                       + CONVERT(NVARCHAR(20), ERROR_NUMBER())
                                       + '），解锁未生效，请重试!';
                SET @I_ExceptionFieldName = 'InputNumber';
                SELECT '' AS InputNumber;
                RETURN -1;
            END CATCH;
            ----------------------------------------------------------

            UPDATE dbo.PCNFirstArticle
            SET    IsLocked = 0
            WHERE  PCNFirstArticleId = @PCNFirstArticleId;

            SET @Msg = N'解锁成功! 订单号：' + ISNULL(@SOName, '')
                       + N' 工单号：' + ISNULL(@MOName, '');
        END;
    END;

    ------------------------------------------------------------------
    -- 按钮 2：设置锁定 PCNSetLock
    ------------------------------------------------------------------
    ELSE
    BEGIN
        ------------------------------------------------------------------
        -- 无记录 ⇒ 从 Lot → MO 反查订单/工单（支持锁**新**批号）
        --   ⚠️ 只走基板本地表，不跨库
        ------------------------------------------------------------------
        IF ISNULL(@PCNFirstArticleId, '') = ''
        BEGIN
            SELECT @LotId = LotId, @MOId = MOId
            FROM   dbo.Lot WITH ( NOLOCK )
            WHERE  LotSN = @InputNumber;

            IF ISNULL(@MOId, '') <> ''
                SELECT @SOName = SOName, @MOName = MOName
                FROM   dbo.MO WITH ( NOLOCK )
                WHERE  MOId = @MOId;

            IF ISNULL(@MOName, '') = '' OR ISNULL(@SOName, '') = ''
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:批号【' + @InputNumber
                                       + '】查不到工单/订单，不能设置锁定!';
                SET @I_ExceptionFieldName = 'InputNumber';
                SELECT '' AS InputNumber;
                RETURN -1;
            END;

            EXEC [dbo].[SysGetObjectPKId] @ObjectName = N'PCNFirstArticle', @PKID = @PCNFirstArticleId OUTPUT;
            SET @IsNewRecord = 1;
        END;


        IF @IsLocked = 1
        BEGIN
            -- 幂等：已锁定 ⇒ 不写库，只提示
            SET @Msg = N'批号【' + @InputNumber + N'】已处于锁定状态，无需重复设置。订单号：'
                       + ISNULL(@SOName, '') + N' 工单号：' + ISNULL(@MOName, '');
        END;
        ELSE
        BEGIN
            ----------------------------------------------------------
            -- 校验 3：相同订单+工单下已存在**任一**批号（不分是否锁定）⇒ 不能锁
            ----------------------------------------------------------
            SELECT TOP 1
                   @ExistLotSN = ISNULL(LotSN, '')
            FROM   dbo.PCNFirstArticle WITH ( NOLOCK )
            WHERE  SOName = @SOName
                   AND MOName = @MOName
                   AND Iscancel = 0
                   AND LotSN <> @InputNumber;

            IF ISNULL(@ExistLotSN, '') <> ''
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:订单【' + ISNULL(@SOName, '')
                                       + N'】工单【' + ISNULL(@MOName, '')
                                       + N'】已有批号【' + @ExistLotSN
                                       + N'】，不能重复设置锁定!';
                SET @I_ExceptionFieldName = 'InputNumber';
                SELECT '' AS InputNumber;
                RETURN -1;
            END;

            ----------------------------------------------------------
            -- §S 需求 4：同步锁定**通信正式镜像表**（upsert：先 UPDATE，0 行再 INSERT）
            --   顺序：先远端、后本地
            ----------------------------------------------------------
            BEGIN TRY
                UPDATE [192.168.0.246].[OrBitXICH].[dbo].[PCNFirstArticle_Lock]
                SET    IsLocked = 1
                WHERE  LotSN = @InputNumber;

                IF @@ROWCOUNT = 0
                    INSERT INTO [192.168.0.246].[OrBitXICH].[dbo].[PCNFirstArticle_Lock]
                           ( PCNFirstArticleLockId, LotId, LotSN, SOName, MOName, IsLocked, CreateDate )
                    VALUES ( @PCNFirstArticleId, @LotId, @InputNumber, @SOName, @MOName, 1, GETDATE() );
            END TRY
            BEGIN CATCH
                SET @I_ReturnMessage = 'ServerMessage:通信侧同步失败（错误号 '
                                       + CONVERT(NVARCHAR(20), ERROR_NUMBER())
                                       + '），设置锁定未生效，请重试!';
                SET @I_ExceptionFieldName = 'InputNumber';
                SELECT '' AS InputNumber;
                RETURN -1;
            END CATCH;
            ----------------------------------------------------------

            IF @IsNewRecord = 1
                INSERT INTO dbo.PCNFirstArticle
                    ( PCNFirstArticleId, SOName, MOName, LotId, LotSN,
                      IsPCNChange, IsAssembly, IsSendFirst, IsReturnFirst, IsLocked,
                      LockUserId, LockPersonNumber, LockDate, CreateDate )
                VALUES
                    ( @PCNFirstArticleId, @SOName, @MOName, @LotId, @InputNumber,
                      0, 0, 0, 0, 1,
                      @I_OrBitUserId, @I_OrBitUserName, GETDATE(), GETDATE() );
            ELSE
                UPDATE dbo.PCNFirstArticle
                SET    IsLocked = 1
                WHERE  PCNFirstArticleId = @PCNFirstArticleId;

            SET @Msg = N'设置锁定成功! 订单号：' + ISNULL(@SOName, '')
                       + N' 工单号：' + ISNULL(@MOName, '');
        END;
    END;

    ------------------------------------------------------------------
    -- 输出
    --   结果集 1（IsGrid 网格）：当前仍锁定的批号清单
    --   结果集 2（页面回显）：清批号 + 订单/工单
    ------------------------------------------------------------------
OutputGrid:

    SELECT ISNULL(LotSN, '')                                        AS PCNLockLotSN ,
           ISNULL(SOName, '')                                       AS LockSOName ,
           ISNULL(MOName, '')                                       AS LockMOName ,
           ISNULL(CONVERT(NVARCHAR(19), LockDate, 120), N'')        AS LockDateText ,
           CASE WHEN IsSendFirst   = 1 THEN N'✔' ELSE N'/' END      AS SendFirstText ,
           CASE WHEN IsReturnFirst = 1 THEN N'✔' ELSE N'/' END      AS ReturnFirstText
    FROM   dbo.PCNFirstArticle WITH ( NOLOCK )
    WHERE  Iscancel = 0
           AND IsLocked = 1
    ORDER  BY LockDate DESC;

    IF ISNULL(@Msg, '') <> ''
        SET @I_ReturnMessage = 'ServerMessage:' + @Msg;

    SET @I_ExceptionFieldName = 'InputNumber';
    SELECT '' AS InputNumber ,
           @SOName AS SOName ,
           @MOName AS MOName;

    RETURN 0;
END;
