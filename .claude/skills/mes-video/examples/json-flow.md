# 标准元对象执行器 V1.1

## 结果判定

用例日志中的 `[OK]` 表示对应步骤完成。最终通过条件在运行前确定，并按下表取证。

| 操作 | 用例通过需要的证据 |
|---|---|
| 查询命中 | 目标库已知样本及预期值，客户端本次结果中的业务键和关键列相符。 |
| 查询未命中 | 本次条件已回读，结果表实际刷新为零行。错误提示或表格定位失败按原样记录。 |
| 保存或业务状态变更 | 确认本次提交已结束，再按唯一测试键重新定位记录，核对关键字段或状态。 |
| 取消草稿 | 退出编辑，回查确认唯一草稿值没有落库。若仅比较可见列表，记录可见列表前后一致。 |
| 预期拒绝 | 观察到与本次输入对应的实际拒绝提示。若需断言未写入，回查目标记录。 |

`visibleRowCount` 是界面可见行数，`rowKeys` 来自客户端数据项名称，可能重复或对应非主键列。遇到日期筛选时，核对目标过程采用的时间字段及结束边界。引用历史用例时附上环境和对应记录，当前运行缺少证据的部分标为待核验。

## 查询元对象 PCNQR

PCNQR 支持只传 `startDate` 和 `endDate`（格式 `YYYY-MM-DD`），或只传 `workOrderNumber`。也可传 `orderNumber`、`lotNumber` 组合查询。省略的文本条件自动清空。从日期查询切换到工单查询时，如界面仍有日期，执行器会重开查询页。执行器填写条件、点击查询并输出界面可见结果的 `visibleRowCount` 和 `rowKeys`。

```powershell
$examples = '.claude/skills/mes-video/examples'
.venv/Scripts/python.exe "$examples/pcnqr_runner.py" --params-file "$examples/pcnqr-params.json"
.venv/Scripts/python.exe "$examples/pcnqr_runner.py" --params-file "$examples/pcnqr-date-params.json"
```

基板测试中，订单号加工单号命中 1 行，随后使用无匹配的合成批号返回 0 行。

## ACLWB 和 AGVS 训练

- ACLWB 按资产 `9999999`、负载 `9999999-001` 和 `2026-10-29` 至 `2026-10-30` 汇总。结束日期是排除边界。先用测试库的维保记录确定期望，再回读界面。实测命中 1 行，维修 2 次、报废 1 次，异常日志计数保持 0。
- AGVS 先读取路线列表，再新增草稿，从值列表选择场地 `1000` 后取消编辑。取消前后可见的 30 条路线键一致。该用例无保存或删除步骤。

```powershell
$examples = '.claude/skills/mes-video/examples'
.venv/Scripts/python.exe "$examples/aclwb_runner.py" --params-file "$examples/aclwb-params.json"
.venv/Scripts/python.exe "$examples/agvs_runner.py" --params-file "$examples/agvs-params.json"
```

## CERR 单日查询与 CHEQ 环境限制

CERR 的结束日期包含当天。基板测试以 `2026-10-26` 为开始和结束日期，两端均核对为 12 条记录。

```powershell
$examples = '.claude/skills/mes-video/examples'
.venv/Scripts/python.exe "$examples/cerr_runner.py" --params-file "$examples/cerr-params.json"
```

CHEQ 在测试库有 `2022-03-08` 的登记样本。当前测试服务器与报表服务器配置不匹配，客户端实测返回转报表服务器提示，未进入结果查询。

首次接入时，在测试客户端采集插件页面的可见 UIA 控件。

```powershell
.venv/Scripts/python.exe .claude/skills/mes-video/scripts/orbit_smoke.py ENTE --inspect-controls
```

每行输出一个控件。把确认过的控件定位信息保存成映射 JSON。按步骤中的类型和名称组织映射。定位使用 `id` 或 `name`，也可加上 `type` 进一步限定。以下为格式示意，定位值以实际采集为准。

```json
{
  "元对象按钮": {
    "新增": {"name": "新增", "type": "ControlType.Button"}
  },
  "输入框": {
    "企业名称": {"id": "从采集结果填写", "type": "ControlType.Edit"}
  }
}
```

补齐用例中所有控件后，复用同一份映射执行不同的步骤 JSON。数组位置决定执行顺序。已映射的控件可以通过调整数组位置改变操作顺序，通过修改参数值更换测试数据。

```powershell
$runner = '.claude/skills/mes-video/scripts/orbit_smoke.py'
$steps = '.claude/skills/mes-video/examples/enterprise-steps.json'
.venv/Scripts/python.exe $runner ENTE --controls ente-controls.json --steps-file $steps
```

也可通过 `--steps` 传 JSON 字符串。仅执行状态栏能确认是测试环境的唯一客户端窗口。按钮步骤验证控件可调用，输入框步骤写入后立即回读。保存步骤当前验证点击执行，业务保存结果校验需要另行接入。重复执行新增用例时请调整测试记录名称。

同一份步骤 JSON 复用一个 PowerShell UIA 进程。用例开始和结束核对测试环境，每步检查已绑定的插件页面并重新定位控件。

表单输入使用 UIA 设值或原生控件消息。值列表优先直接选择已加载的精确选项，选项未加载时才通过 UIA 展开和收起，无需使用实体鼠标点击。

### V1.1 产品族新增示例

PROF 新增执行器内置字段映射、填写顺序、保存操作和保存后表单回读。一次调用只传英文业务参数 JSON。

```powershell
$examples = '.claude/skills/mes-video/examples'
.venv/Scripts/python.exe "$examples/prof_create_runner.py" --params-file "$examples/prof-create-params.json"
```

同一条测试数据再次运行前应修改产品组名称。基板测试中六个字段填写与校验通过，客户端在保存时返回「不允许新建！」，本次未创建记录。用例需要核验保存后的业务结果时，按唯一测试键回查列表或记录。

新增类型时，在 `flow_handlers` 注册类型、值字段、值校验和执行函数。能复用现有 UIA 操作的类型直接调用，其他类型可增加对应的客户端操作。执行器按 JSON 顺序调度。

## 生成元对象专用执行器

```powershell
$base = '.claude/skills/mes-video'
.venv/Scripts/python.exe "$base/scripts/generate_object_runner.py" library/zongzhuang/ENTE/object.json --env zongzhuang-mes-test --output "$base/examples/ente_runner.py"
```

生成器固定插件命令，复用同一套步骤处理器。输出文件已存在时会报错，保留原文件。仓库已有生成好的 `ente_runner.py`，可直接用于采集。把确认后的映射保存为同目录的 `ente_runner.controls.json`，也可以使用 `--controls` 指定其他路径。

```powershell
$base = '.claude/skills/mes-video'
.venv/Scripts/python.exe "$base/examples/ente_runner.py" --inspect-controls
.venv/Scripts/python.exe "$base/examples/ente_runner.py" --steps-file "$base/examples/enterprise-steps.json"
```

对象定义提供插件命令和功能名称。控件定位来自测试客户端采集，尤其要确认只在编辑状态出现或启用的输入框和保存按钮。

### 生成带控件和内置用例的 PDRD 执行器

使用 `--controls` 将已采集的字段和按钮映射嵌入生成程序。使用 `--smoke-steps` 将本功能的冒烟用例一并嵌入。

```powershell
$base = '.claude/skills/mes-video'
$examples = "$base/examples"
.venv/Scripts/python.exe "$base/scripts/generate_object_runner.py" library/jiban/PDRD/object.json --env jiban-mes-test --controls "$examples/pdrd_runner.controls.json" --smoke-steps "$examples/pdrd-steps.json" --param-key 'itemName=采集项名称' --param-key 'remarks=备注' --output "$examples/pdrd_runner.new.py"
.venv/Scripts/python.exe "$examples/pdrd_runner.py" --smoke
```

PDRD 的内置用例进入新增状态，填写并回读采集项名称与备注，最后取消。运行时还可以用 `--steps` 或 `--steps-file` 提供自定义步骤。嵌入的映射随生成程序发布，源映射和用例文件用于重新生成。

固定流程只需传业务参数。执行器校验字段完整性，再按内置顺序执行。

```powershell
'{"itemName":"Packaging check","remarks":"Test run"}' | Set-Content pdrd-params.json -Encoding ascii
.venv/Scripts/python.exe "$examples/pdrd_runner.py" --params-file pdrd-params.json
```

### 基板测试环境的企业映射

已提供 `ente_runner.controls.json`。输入框通过字段标签及相邻位置定位。旧版竖向工具栏通过 MSAA 获取可操作项，并核对项目总数后按位置点击。该映射在基板测试企业页面验证过。换客户端版本或布局后，须重新核对工具栏顺序。

重开企业功能后，已使用同一执行器和映射完成新增。把描述步骤移到名称步骤之前后，再次保存并回读了完整的名称和描述。选行、删除确认以及保存后的业务回读目前需要单独验证。

```powershell
$examples = '.claude/skills/mes-video/examples'
.venv/Scripts/python.exe "$examples/ente_runner.py" --env jiban-mes-test --steps-file "$examples/enterprise-steps.json"
```

### 基板测试环境的场地映射

SITE 场地执行器使用同一套步骤处理器。控件映射按标签定位「工厂」「是否激活」和「是否移动料车」。

```json
[
  {"参数类型": "值列表", "参数名称": "工厂", "参数值": "5050"},
  {"参数类型": "布尔", "参数名称": "是否激活", "参数值": true}
]
```

值列表按选项显示文本精确匹配并校验选中结果。布尔只接受 JSON 的 `true` 和 `false`，控件已经处于目标状态时保持原样。示例在新增表单中切换选项和复选框，最后取消。

```powershell
$examples = '.claude/skills/mes-video/examples'
.venv/Scripts/python.exe "$examples/site_runner.py" --steps-file "$examples/site-steps.json"
```
# 移动事务执行器

从仓库根目录使用已经拉取的 PC 通道对象定义生成入口。以下示例绑定 CKDYN 的「CKD 装箱（越南）」页签。

```powershell
python .claude/skills/mes-video/scripts/generate_object_runner.py library/jiban/CKDYN/object.json --output ckd_runner.py --env jiban-mes-test --mobile-object MBO10000017T
python ckd_runner.py --inspect-controls
python ckd_runner.py --controls ckd_runner.controls.json --steps-file ckd-steps.json
```

单对象插件可省略 `--mobile-object`。界面标题与定义中的显示名不一致，或单对象插件也需要选页时，使用 `--tab "实际页签标题"`。控件采集会先打开指定页签。控件定位按采集结果填写 `name`、`id`、`type` 或 `below`，执行时要求唯一可见。需要固定用例时，生成阶段可传 `--controls` 和 `--smoke-steps`，再用生成入口的 `--smoke` 或 `--params` 执行。

移动事务支持 `输入框`、`值列表`、`布尔`、`事务按钮` 和 `回读`。以下是步骤格式示例，控件名称应对应目标页签的映射。

```json
[
  {"参数类型": "输入框", "参数名称": "工单号", "参数值": ""},
  {"按钮类型": "事务按钮", "按钮名称": "异常清单", "操作": "点击"},
  {"参数类型": "回读", "参数名称": "结果", "参数值": "工单 [] 无效，请检查!"}
]
```

`回读` 精确比较控件当前的 UIA 值或名称。它适用于可定位的回填字段及文本控件。扫描回车联动和需要比较提交前后新增消息的用例仍需单独核验。
