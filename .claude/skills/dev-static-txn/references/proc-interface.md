# 静态事务配套过程：接口约定

> 技能入口：[`../SKILL.md`](../SKILL.md)
> 通用红线（禁显式事务、TRY/CATCH、`SqlProcedureIssueLog`、返回值规范）见 `.claude/skills/stored-procedure-rules/SKILL.md`。
> 本文件只补**静态事务场景特有**的接口约定。**签名一律照抄同对象既有过程**，不要自己发明。

## 1. 标准接口参数块

静态事务的 `SQLDoTxn` 过程，参数顺序固定为 **`@I_Sender` 在最前**，其后是 12 个标准接口参数，业务参数放最后：

```sql
ALTER PROCEDURE [dbo].[Txn_{功能}]
    -- ========== 标准接口参数（固定，不可改顺序/名字） ==========
    @I_Sender             NVARCHAR(200) = '',
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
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

    -- ========== 业务参数（顺序与 MESTxnObjectMethod.TxnParameter 一致） ==========
    @MOName               NVARCHAR(50) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        ...
```

`MESTxnObjectMethod.TxnParameter` 里写的 `MOName,MachineModel,OnlyA,OnlyB` 就是业务参数的**传参顺序**，必须与过程签名一一对应、同序。

## 2. `@I_Sender` 传的是「被调方法名」，不是按钮名

平台调用 `SQLDoTxn` 时把**被调方法名**放进 `@I_Sender`。所以：

- 方法 `GridSubstitute` → `@I_Sender = 'GridSubstitute'`
- 方法 `GridSubstituteClear` → `@I_Sender = 'GridSubstituteClear'`

清空按钮常用同一支过程，**靠方法名区分**，命名带 `Clear` 后缀，过程里按名字判断：

```sql
IF UPPER(ISNULL(@I_Sender, N'')) LIKE N'%CLEAR%'
BEGIN
    -- 清网格：回一行空值
    RETURN 0;
END;
```

⚠️ 别按按钮的中文名/图标名判断。

## 3. 清空分支要回一行空值，而且要给类型

清网格时**要 SELECT 一行空值**（否则旧行留在界面上），而且**数值列要 CAST 成具体类型**，不能给 `NULL`：

```sql
SELECT CAST(N'' AS NVARCHAR(10))  AS POSNR,
       CAST(N'' AS NVARCHAR(100)) AS MaterialCode,
       CAST(0 AS DECIMAL(18,4))   AS SubNeedQty,
       CAST(0 AS DECIMAL(18,4))   AS SubBomQty,
       CAST(0 AS DECIMAL(18,4))   AS SubIssuedQty;
```

- 字符列给 `N''`，数值列给 `CAST(0 AS DECIMAL(18,4))`。
- **结果集列名与网格列名一一对应、顺序一致**，列名**全英文**（表头由客户端 `SysText` 翻译）。

## 4. 结果集与网格的对应

| 客户端配置 | 过程侧 |
|---|---|
| `MESTxnObjectMethod.RefreshGridParameter = 'XxxList'` | 结果集刷到 `XxxList` 这个网格参数 |
| 网格参数 `IsGrid = 1` | 网格的列 = 结果集的列，**一一对应** |
| 网格隐藏但要显示 | `IsHidden = 0`（`IsHidden` 是控件隐藏，不是"数据不显示"） |

一个方法只刷一个网格。**多个网格要多个方法**，客户端脚本里连着 `Scripter.RunMethod("方法A")` / `Scripter.RunMethod("方法B")` 串起来（一个过程只能有一个 `RefreshGridParameter`）。

## 5. 过程与方法的先后顺序

1. 先建过程（`{过程名}.sql`）。
2. 再建方法（`SQLDoTxn` 指向它）。
3. 最后建网格参数（方法要刷的网格得先存在）。

`MESTxnObjectMethodSaveData` 会调 `MetadataSaveRuleCheckDataSource` 校验 `SQLDoTxn` 的接口参数齐不齐，**过程还没建好就先建方法会返回 `SQLDoTxn Parameter incorrect`**。

## 6. 只读过程也要守的线

- **不写显式事务**（`BEGIN TRAN` / `COMMIT`），只读过程不需要。
- `TRY/CATCH` 包住，`CATCH` 里写 `SqlProcedureIssueLog`（字段按 `stored-procedure-rules`），并 `RETURN -1`。
- 成功 `RETURN 0`；失败 `RETURN -1` 且 `@I_ReturnMessage` 带 `ServerMessage:` 前缀。
- 业务参数为空（如工单没输）**不要抛错**，回一行空值把网格清掉即可（见 §3）。
- SQL 里的口径过滤写进 `WHERE`，别在客户端或结果集上二次过滤。
- 取数先看表规模：命中 `sql-query-safety` 的 P0/P1 表时，先向用户要主键条件，别裸查。
