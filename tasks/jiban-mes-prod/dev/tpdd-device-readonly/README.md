# 基板 TPDD 温湿度设备台账：只允许改「设备名称 / 设备简称」，不允许新增和删除

目标库：基板 MES 正式 `jiban-mes-prod`（OrBitXIZC @ 172.16.9.111）
对象：插件 TPDD → 元对象 `MTD1000002D5`（`TemperatureDeviceData` 台账页），字段组 `MFG1000002UF`
状态：**已上线**（2026-12-10 14:52，发布编号 `0987ea0388ea4d898caf9e66c6960fe6`，released），发布后只读核对通过

## 口径（用户确认）

- 基板台账 16 台**全部在 2 楼**（`SaveData` 原本就限制楼层只能填 2）。
- 本页**只允许修改「设备名称」「设备简称」**；`SN`、`楼层`、`仓库位置`、`仓库名称`、`供应商设备类型` 只读。
- **不允许新增**（过程层原本已实现，保留）、**不允许删除**（本次新增）。

## 改了什么

| 文件 | 类别 | 内容 |
|---|---|---|
| `sql/01-TemperatureDeviceTreeView.sql` | 存储过程-修改 | 列表由 2 列（SN、DeviceName）改为 **3 列**（SN、DeviceName、Location AS WarehouseLocationName），**第一列仍是 SN**（客户端树主键列不变）；排序由 `ORDER BY SN DESC` 改为 `ORDER BY ISNULL(LocationNo,9999), SN`（按房间顺序） |
| `sql/02-TemperatureDeviceMainView.sql` | 存储过程-修改 | 结果列保持 7 列、顺序不变（列名必须与 `SysMetadataField.FieldName` 对得上，不能增删） |
| `sql/03-TemperatureDeviceSaveData.sql` | 存储过程-修改 | `UPDATE` 只写 `DeviceName` / `DeviceShortName` / `ModifyDate`；`Floor` / `LocationNo` / `Location` / `SupplierDeviceType` **保持库内原值**（并去掉这三段校验）；保留「台账无此 SN 即拒绝（不允许新增）」「SN 不允许修改」；新增「设备名称、设备简称不能为空」 |
| `sql/04-TemperatureDeviceDeleteData.sql` | 存储过程-修改 | **一律 `RETURN -1`**（`ServerMessage:温湿度设备台账不允许删除，如需停用设备请联系管理员`），不改任何数据 |
| `sql/05-metadata-readonly.sql` | 表-修改 | `SysMetadata.MainDelete` 置空（客户端不再出删除按钮）；5 个字段设 `IsReadOnly=1`、`IsMustInput=0` |

字段改动明细（`MFG1000002UF`）：

| 字段 | MetadataFieldId | IsReadOnly | IsMustInput |
|---|---|---|---|
| SN | MDF100000ES3 | **1** | 0 |
| DeviceName | MDF100000ES4 | 0 | 1 |
| Floor | MDF100000F7K | **1** | 0 |
| WarehouseLocationName | MDF100000F7L | **1** | 0 |
| DeviceShortName | MDF100000F9G | 0 | 1 |
| LocationNo | MDF100000F9H | **1** | 0 |
| SupplierDeviceType | MDF100000F9I | **1** | 0 |

只读字段的 `IsMustInput` 一并置 0：只读字段不该再被客户端做必填校验，避免 `LocationNo` 为空的行存不了。

## 发布记录

| 时间 | 编号 | 状态 | 备注 |
|---|---|---|---|
| 2026-12-10 14:4x | `e7870e43f58c42d5b378a1d6bafa7db8` | **unconfirmed（失败）** | 引用了基板 `TemperatureDevice` **不存在的 `SysPKId` 列**（那是总装版才有的列），整批失败，**库内未落地**（已核对：4 个过程 `modify_date` 与元数据全部未变） |
| 2026-12-10 14:52 | `0987ea0388ea4d898caf9e66c6960fe6` | **released** | 去掉 `SysPKId` 引用后重发 |

⚠️ 教训：总装版 `TemperatureDevice` 有 `SysPKId` 列，**基板版没有**（列：SN / DeviceName / Floor / Location /
IsActivity / CreateDate / ModifyDate / IsCancel / DeviceShortName / LocationNo / SupplierDeviceType）。
两库同名表结构不同，过程不能直接照抄。

## 发布后核对（只读）

- 4 个过程 `modify_date` = 2026-12-10 14:52:23~24
- `TemperatureDeviceTreeView` 含 `ISNULL(t.LocationNo, 9999)`（新排序）✓
- `TemperatureDeviceDeleteData` 含「不允许删除」并 `RETURN -1` ✓
- `TemperatureDeviceSaveData` 含「设备名称不能为空」，且**不再写 `Floor`** ✓
- `SysMetadata.MainDelete` = `''` ✓
- 5 个字段 `IsReadOnly=1`、2 个字段 `IsReadOnly=0` ✓

## 回滚

`rollback/` 下 5 个文件：4 个过程回滚（= 2026-12-10 `procedure_pull` 拉到的现网原文，只把 `CREATE` 改成 `ALTER`）
+ `05-metadata-readonly-rollback.sql`（恢复 `MainDelete` 与 7 个字段的 `IsReadOnly=0` / `IsMustInput=1`）。

## 待确认

1. **客户端要关掉这个功能再打开**才会重新加载字段只读配置与删除按钮（已开着的窗口不会变）。
2. TreeView 新增的第三列「仓库名称」在客户端的表头文字取自 `SysText`，未新增翻译行；若表头显示成列名，
   需补 `SysText`（`TextOwner='[Public Text]'`、`TextModule='WarehouseLocationName'`）。
3. 总装 TPDD 是另一套元对象与过程（`MTD1000002GW`，表有 `Platform` / `SysPKId` 列），本次**未改**；
   若总装也要同样口径，需另做一单。
