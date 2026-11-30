---
name: stored-procedure-rules
description: >-
  存储过程强制规则。所有存储过程必须遵守：禁止显式事务、必须TRY/CATCH、统一返回值规范。
  创建或修改存储过程前先读。
---

# 存储过程强制规则

> **适用范围**：创建或修改存储过程时必须遵守本规则。

---

## 1. 事务控制（禁止）

❌ **禁止使用**：`BEGIN TRANSACTION`、`COMMIT`、`ROLLBACK`、`SAVE TRANSACTION`

**原因**：由外层调用方控制事务一致性，存储过程内部不应管理事务。

---

## 2. 错误处理（必须）

**所有存储过程必须使用 TRY/CATCH 结构**：

```sql
BEGIN TRY
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    
    -- 主体逻辑
    
    RETURN 0;
END TRY
BEGIN CATCH
    -- 记录异常信息
    DECLARE @ErrNum INT = ERROR_NUMBER();
    DECLARE @ErrLine INT = ERROR_LINE();
    DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
    
    INSERT INTO dbo.SqlProcedureIssueLog (
        ProcName, 
        IssueType, 
        StepCode, 
        Message, 
        ErrNumber, 
        ErrLine, 
        ErrMessage, 
        OrBitUserId
    )
    VALUES (
        '{存储过程名}', 
        N'SQL_EXCEPTION', 
        N'CATCH', 
        N'{业务描述}异常', 
        @ErrNum, 
        @ErrLine, 
        @ErrMsg, 
        @I_OrBitUserId
    );
    
    SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
    RETURN -1;
END CATCH
```

---

## 3. 返回值规范（强制）

| 结果 | 返回值 | 消息格式 |
|-----|--------|---------|
| 成功 | `RETURN 0` | `SET @I_ReturnMessage = N'ServerMessage:操作成功'` |
| 失败 | `RETURN -1` | `SET @I_ReturnMessage = N'ServerMessage:具体错误信息'` |

**注意**：
- 返回消息必须带 `ServerMessage:` 前缀
- 错误消息应具体描述问题，便于定位

---

## 4. 临时表规范

### 4.1 创建临时表
```sql
IF OBJECT_ID(N'tempdb..#TempTable') IS NOT NULL DROP TABLE #TempTable;

CREATE TABLE #TempTable (
    Col1 INT,
    Col2 NVARCHAR(50)
);
```

### 4.2 清理临时表
```sql
-- 使用完毕后清理
DROP TABLE #TempTable;
```

---

## 5. 性能优化要点 

### 5.1 查询优化

1. **使用WITH(NOLOCK)提示**
   ```sql
   FROM dbo.TableName a WITH(NOLOCK)
   ```

2. **避免SELECT ***
   ```sql
   -- 不推荐
   SELECT * FROM TableName;
   
   -- 推荐
   SELECT Column1, Column2, Column3 FROM TableName;
   ```

3. **使用EXISTS代替COUNT**
   ```sql
   -- 不推荐
   IF (SELECT COUNT(*) FROM TableName WHERE Condition) > 0
   
   -- 推荐
   IF EXISTS(SELECT 1 FROM TableName WHERE Condition)
   ```

4. **避免在WHERE中使用函数**
   ```sql
   -- 不推荐
   WHERE YEAR(CreateDate) = 2026
   
   -- 推荐
   WHERE CreateDate >= '2026-01-01' AND CreateDate < '2027-01-01'
   ```


### 5.2 索引使用
- 大表关联时使用索引列
- WHERE 条件优先使用索引列
- 避免在索引列上使用函数或计算

### 5.3 批量处理优先

**优先使用批量操作，避免循环遍历**

❌ **避免循环更新**（性能差）：
```sql
-- 不推荐：逐行更新
DECLARE @Id CHAR(12);
DECLARE cur CURSOR FOR SELECT ProductId FROM #TempData;
OPEN cur;
FETCH NEXT FROM cur INTO @Id;
WHILE @@FETCH_STATUS = 0
BEGIN
    UPDATE Product SET Status = 'Active' WHERE ProductId = @Id;
    FETCH NEXT FROM cur INTO @Id;
END;
CLOSE cur;
DEALLOCATE cur;
```

✅ **推荐批量处理**（性能好）：
```sql
-- 推荐：批量更新
UPDATE p SET p.Status = 'Active'
FROM Product p WITH(NOLOCK)
INNER JOIN #TempData t ON p.ProductId = t.ProductId;
```

**例外情况**：
- 只有在复杂业务逻辑必须逐行判断时才使用循环
- 如需循环，优先使用 `WHILE` 循环而不是游标

### 5.4 避免游标
```sql
-- ❌ 避免使用游标（性能差）
DECLARE cursor1 CURSOR FOR SELECT ...
OPEN cursor1;
FETCH NEXT FROM cursor1 INTO ...
WHILE @@FETCH_STATUS = 0
BEGIN
    -- 逐行处理
    FETCH NEXT FROM cursor1 INTO ...
END;
CLOSE cursor1;
DEALLOCATE cursor1;

-- ✅ 优先使用集合操作（性能好）
INSERT INTO TargetTable (...)
SELECT ... FROM SourceTable WHERE ...;
```

---

## 6. 存储过程创建模式

### 6.1 禁止使用的模式

❌ **禁止使用 DROP + CREATE 模式**：
```sql
-- 禁止！会丢失权限和依赖关系
IF EXISTS (SELECT * FROM sys.objects WHERE ...)
DROP PROCEDURE [dbo].[ProcName]
GO

CREATE PROCEDURE [dbo].[ProcName] ...
```

❌ **禁止使用 IF NOT EXISTS + CREATE 模式**：
```sql
-- 禁止！可能覆盖正在使用的存储过程
IF NOT EXISTS (SELECT * FROM sys.objects WHERE ...)
BEGIN
    CREATE PROCEDURE [dbo].[ProcName] ...
END
```

### 6.2 推荐使用的模式

✅ **直接使用 create  PROCEDURE**：
```sql
-- 推荐！保留权限，安全修改
create PROCEDURE [dbo].[ProcName]
    @Param1 INT,
    @Param2 NVARCHAR(50)
AS
BEGIN
    -- 逻辑
END
GO
```

**说明**：
- 如果存储过程不存在，手动创建一次后再使用 create  
- 避免自动创建，防止覆盖正在使用的存储过程

### 6.3 允许：空壳 + ALTER（交付件要可重跑时）

`6.1` 禁的是**覆盖式**创建。下面这种只补空壳、再 `ALTER` 的写法不覆盖任何已有定义，**允许**，看板 `WebAPI_*` 和对外 API 过程都这么交付：

```sql
IF OBJECT_ID(N'dbo.ProcName', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.ProcName AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO
ALTER PROCEDURE [dbo].[ProcName]
    @Param1 INT
AS
BEGIN
    ...
END
GO
```

判据：`CREATE` 只在 `OBJECT_ID ... IS NULL` 时执行，且创建出来的是空壳，真正的定义永远走 `ALTER`。⛔ 不能用 `DROP + CREATE`，也不能先 `DROP` 再建。

---

## 7. 标准存储过程模板

### 7.1 SaveData 存储过程
```sql
ALTER PROCEDURE [dbo].[{表名}SaveData]
    -- 系统固定接口参数
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
    @I_IsNewRow           BIT = 0 OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId         CHAR(1) = '1',
    @I_PlugInCommand      VARCHAR(5) = '',
    @I_OrBitUserId        CHAR(12) = '',
    @I_OrBitUserName      NVARCHAR(100) = '',
    @I_ResourceId         CHAR(12) = '',
    @I_ResourceName       NVARCHAR(100) = '',
    @I_PKId               CHAR(12) = '',
    @I_SourcePKId         CHAR(12) = '',
    @I_ParentPKId         CHAR(12) = '',
    @I_Parameter          NVARCHAR(100) = '',
    
    -- 业务字段参数
    @Field1 NVARCHAR(50) = '',
    @Field2 NVARCHAR(100) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        
        -- 初始化
        SET @I_ReturnMessage = '';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = '';
        
        -- 检查主键
        IF LTRIM(@I_PKId) = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:No PKId applied';
            RETURN -1;
        END;
        
        -- 判断新增还是更新
        IF NOT EXISTS (SELECT 1 FROM {表名} WHERE {表名}Id = @I_PKId)
        BEGIN
            -- 新增
            INSERT INTO {表名} ({表名}Id, Field1, Field2, CreateDate, ModifyDate)
            VALUES (@I_PKId, @Field1, @Field2, GETDATE(), GETDATE());
            
            SET @I_IsNewRow = 1;
        END
        ELSE
        BEGIN
            -- 更新
            UPDATE {表名} SET
                Field1 = @Field1,
                Field2 = @Field2,
                ModifyDate = GETDATE()
            WHERE {表名}Id = @I_PKId;
        END;
        
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        
        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, 
            ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            '{表名}SaveData', N'SQL_EXCEPTION', N'CATCH', 
            N'{表名}保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );
        
        SET @I_ReturnMessage = 'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
GO
```

---

---

## 8. 本库 T-SQL 陷阱（写完必查）

下面每一条都在 jiban / guangyuan 等 MES 库上**实际踩过**，不是理论推演。写完过程逐条对照。

### 8.1 `SELECT TOP 1 @var = ...` 查不到行时，变量**不会**被置空

```sql
-- ❌ 查不到时 @Id 还留着上一轮的值
SELECT TOP 1 @Id = Id FROM T WHERE Key = @Key;
IF ISNULL(@Id,'') = '' BEGIN INSERT ... END ELSE BEGIN UPDATE ... WHERE Id = @Id; END

-- ✅ 先清空再查
SET @Id = '';
SELECT TOP 1 @Id = Id FROM T WHERE Key = @Key;
```

**后果**：循环里最常见 —— 上一轮查到 `SKRE0000000G`，这一轮查不到却仍拿它去 `UPDATE`，**改到了别的记录上**，而且不报错。

自检口诀：**"查一次再决定插还是改"的写法，前面必须 `SET @var = ''`。**

### 8.2 `SUM()` 聚合空集返回 `NULL`，`COUNT()` 返回 `0`

```sql
-- ❌ 空集时 @Total 是 NULL
SELECT @Total = SUM(CASE WHEN Flag = 1 THEN 1 ELSE 0 END) FROM T WHERE ...;

-- ✅
SELECT @Total = ISNULL(SUM(CASE WHEN Flag = 1 THEN 1 ELSE 0 END), 0) FROM T WHERE ...;
```

**连锁后果**：拼字符串时**任何一段为 NULL，整个结果就是 NULL**（`NULL + 'x'` = NULL）。表现为"查出来有行，但内容列全空"。

```sql
SET @Msg = N'【标题】' + @Name + N' 共 ' + CAST(@Total AS NVARCHAR(10)) + N' 条';
-- @Total 为 NULL 时 @Msg 整条为 NULL，不是"少了数字"
```

自检：**所有参与 `+` 拼接的变量，要么 `ISNULL` 保护，要么 `COALESCE`。**

### 8.3 游标声明：变量名**不能带 `@`**

```sql
-- ❌ 本库报 Incorrect syntax near the keyword 'FOR'
DECLARE @Cur CURSOR LOCAL FAST_FORWARD FOR SELECT ...;

-- ✅
DECLARE Cur CURSOR LOCAL FAST_FORWARD FOR SELECT ...;
```

（`DECLARE c CURSOR ...` 是可以的；报错只发生在带 `@` 时。别为了"规范"给游标加 @。）

**能用集合操作就别用游标**；真要遍历，用临时表 + `WHILE` 循环（本库更稳，且不受变量名限制）。

### 8.4 别拿保留字当别名

`AS Proc` 直接报 `Incorrect syntax near the keyword 'Proc'`。常见保留字：`Proc`、`Procedure`、`Transaction`、`Parameter`、`Value`、`Key`、`Order`、`Group`、`Table`、`Column`、`Row`、`Text`、`Date`、`Time`、`User`、`Session`、`Level`、`Check`、`Identity`、`Rule`。

自检：**别名用 `XxxName` / `XxxDesc` / `ProcName` 这种带后缀的写法**，别用裸词。

### 8.5 变量声明位置

- 变量是**批级作用域**：`BEGIN ... END` 块里 `DECLARE` 的变量，块外照样能用（不会自动释放，也不会报错）。
- `WHILE` 循环体里的 `DECLARE` **只执行一次**，变量值跨轮保留 —— 正好是 8.1 出事的原因。
- `DECLARE @x INT = 0` 的**初始化只在第一次流经时执行**，不会每轮重置。想每轮重置就在循环体里显式 `SET`。

### 8.6 自检清单（交付前对照）

```text
□ 变量"查一次再决定插还是改"的地方，前面都 SET @var = ''
□ 所有 SUM() 都套了 ISNULL(..., 0)
□ 拼字符串前，每个变量都不会是 NULL
□ 没有 DECLARE @xxx CURSOR
□ 别名没有裸保留字（Proc / Value / Key / Order ...）
□ 没有显式事务，TRY/CATCH 齐全，返回值 0 / -1 规范
```

---

> **重要提示**：违反本规则可能导致存储过程运行失败、性能低下或覆盖正在使用的代码。
