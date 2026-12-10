-- =====================================================================
-- 需求10 · 07：1号楼温湿度看板（KBN1000000Y3）加用户 2000014
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 用户：工号 2000014 = 邹伟文，SysUser.UserId = SUR1000005GT，IsActivity = 1
--       （发布前核对：该用户在 Kanban_User 里没有任何行）
-- 看板：KBN1000000Y3「1号楼温湿度看板」，图位 KBI10000010I（OECHARTS）
--       现有 2 个用户：SUR1000005P5 / SUR1000005OW
--
-- 取号：Kanban_UserId 走 dbo.SysGetObjectPKId（与库内既有 KBU… 号同一规则），
--       取号失败或号段不是 KBU 开头即中止，不写脏键。
-- 幂等：按（KanbanId + UserId）NOT EXISTS，重复执行不新增。
-- 其余列取默认值：KanbanGroupTypeId=''、shiftid=''、Seq=0、CreateDate=GETDATE()
--   （与 Kanban_UserSaveData 的写法一致）。
--
-- 回滚：rollback/07-kanban-add-user-2000014-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @KanbanId    CHAR(12) = 'KBN1000000Y3';
DECLARE @UserId      CHAR(12) = 'SUR1000005GT';
DECLARE @KanbanUserId CHAR(12) = '';
DECLARE @Rc          INT      = 0;

IF NOT EXISTS (SELECT 1 FROM dbo.Kanban_User
               WHERE RTRIM(KanbanId) = RTRIM(@KanbanId) AND RTRIM(UserId) = RTRIM(@UserId))
BEGIN
    SET @Rc = 0;
    SET @KanbanUserId = '';

    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'Kanban_User',
                                @PKID = @KanbanUserId OUTPUT;

    IF @Rc <> 0 OR LTRIM(RTRIM(ISNULL(@KanbanUserId, ''))) = ''
    BEGIN
        RAISERROR(N'取号失败：SysGetObjectPKId 返回 %d，Kanban_UserId=%s，脚本中止（不写入空键）', 16, 1, @Rc, @KanbanUserId);
        RETURN;
    END;

    IF LEFT(LTRIM(RTRIM(@KanbanUserId)), 3) <> 'KBU'
    BEGIN
        RAISERROR(N'取号结果异常：Kanban_UserId=%s 不是 KBU 开头，脚本中止（不写入脏键）', 16, 1, @KanbanUserId);
        RETURN;
    END;

    INSERT INTO dbo.Kanban_User (Kanban_UserId, KanbanId, KanbanGroupTypeId, UserId, shiftid, Seq, CreateDate)
    VALUES (@KanbanUserId, @KanbanId, '', @UserId, '', 0, GETDATE());

    PRINT N'已添加：Kanban_UserId=' + @KanbanUserId;
END
ELSE
    PRINT N'该用户已在看板里，未重复添加';

-- 核对：该看板现有用户
SELECT RTRIM(ku.Kanban_UserId) AS Kanban_UserId, RTRIM(ku.KanbanId) AS KanbanId,
       RTRIM(ku.UserId) AS UserId, RTRIM(s.UserName) AS UserName, s.UserDescription, ku.CreateDate
FROM   dbo.Kanban_User ku
LEFT JOIN dbo.SysUser s ON s.UserId = ku.UserId
WHERE  RTRIM(ku.KanbanId) = 'KBN1000000Y3'
ORDER  BY ku.CreateDate;
