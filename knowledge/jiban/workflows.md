# 基板工作流

## 正式库复核

2026-12-11 正式快照复核了五个工作台入口与同一个元对象 `MTD10000009P` 的关联。五条发布记录的 `PluginParameter` 均为空，命令级筛选由共享树过程按 `@I_PlugInCommand` 分支处理。四个过程均有可读正式定义。配置快照包含 213 个流程根、214 个版本、2,929 个步骤和 3,872 条路径。此处记录配置与代码，未执行过程。 [插件记录](snapshot/tables/SysPlugIn.jsonl) · [元对象记录第 60 行](snapshot/tables/SysMetadata.jsonl#L60)

| 命令 | 正式库树过程分支 |
| --- | --- |
| WKF | 启用的非元对象流程。 [源文件第 63 行](snapshot/sql/dbo/WorkflowRootTreeView.sql#L63) |
| MWKF | 启用的元对象流程。 [源文件第 52 行](snapshot/sql/dbo/WorkflowRootTreeView.sql#L52) |
| WKFA | 名称以 AV 开头的非元对象流程。启用筛选在此分支被注释。 [源文件第 86 行](snapshot/sql/dbo/WorkflowRootTreeView.sql#L86) |
| WKFDI | 启用的非元对象流程，按名称排除 AV 和 TV 前缀。 [源文件第 74 行](snapshot/sql/dbo/WorkflowRootTreeView.sql#L74) |
| WKFT | 启用的 TV 流程。一个按用户 ID 判断的分支另纳入两个指定的停用流程根。 [源文件第 99 行](snapshot/sql/dbo/WorkflowRootTreeView.sql#L99) |

- 树过程在命令分支前含孤立工作流记录清理。查看当前配置时可直接读快照表。 [树过程第 43 行](snapshot/sql/dbo/WorkflowRootTreeView.sql#L43)
- 主视图连接版本、流程根和创建用户，按根 ID 列出版本。 [主视图过程](snapshot/sql/dbo/WorkflowMainView.sql)
- 保存过程检查名称和版本条件，并更新版本的默认标记以及根记录的默认版本 ID。 [保存过程第 86 行](snapshot/sql/dbo/WorkflowSaveData.sql#L86)
- 删除过程区分单版本、非默认版本及默认版本。删除默认版本时会尝试将同根的另一版本设为默认。 [删除过程第 48 行](snapshot/sql/dbo/WorkflowDeleteData.sql#L48)

## 本地历史核对

基板库 `jiban` 的功能定义按命令保存在 `library/jiban/<命令>/object.json`。该目录下没有统一的根级 `object.json`。按 `kind = 工作流对象` 枚举得到 5 个命令，均属 MES，且均记录元对象 ID `MTD10000009P`、内部对象名 `Workflow`。本文依据仓库静态资料。源标签是 `jiban-mes-prod`，`WKF` 的结构、主视图、样式和值列表记录于 2026-11-12 拉取。编写时未取得可用的 `knowledge/jiban/snapshot`，线上部署版本、功能权限和实际路线均待核验。

## 五个工作流入口

| 命令 | 界面名 / metadata | 验证深度 | 待核验内容 |
| --- | --- | --- | --- |
| [WKF](../../library/jiban/WKF/object.json#L4) | 工作流 / `Workflow` | 核对表结构、树和主界面样式、过程绑定及共享主视图 SQL | 实际工作流版本与节点、树的过滤条件、保存删除逻辑、激活与默认值切换规则、插件内部行为 |
| [MWKF](../../library/jiban/MWKF/object.json#L4) | 协同工作流 / `Cooperate Workflow` | 核对入口、元对象 ID 及四个过程绑定。共享主视图源码可查。此对象标记 `missing: true` | 协同插件配置、跨对象关联、协同步骤及状态、命令级筛选和脚本 |
| [WKFA](../../library/jiban/WKFA/object.json#L4) | 工作流(AV) / `Workflow(AV)` | 核对入口、元对象 ID 及四个过程绑定。共享主视图源码可查。此对象标记 `missing: true` | AV 的有效路线、版本、节点和命令级筛选、写入规则及脚本。维修事务源码可佐证部分路径机制，绑定到 WKFA 的证据缺失 |
| [WKFDI](../../library/jiban/WKFDI/object.json#L4) | 工作流(DIP) / `Workflow` | 核对入口、元对象 ID 及四个过程绑定。共享主视图源码可查。此对象标记 `missing: true` | DIP 路线、版本、节点和专用逻辑。表字段说明虽列出 DIP 示例，仍需确认入口是否按 `WorkflowType` 过滤 |
| [WKFT](../../library/jiban/WKFT/object.json#L4) | 工作流(TV) / `Workflow(TV)` | 核对入口、元对象 ID 及四个过程绑定。共享主视图源码可查。此对象标记 `missing: true` | TV 的有效路线、版本、节点和命令级筛选、写入规则及脚本 |

四条带 `missing: true` 的记录同时具有空表名、空列清单和空 `pulled`。共享 ID 和过程名只能确认这些记录中的绑定，具体插件参数和配置需要逐命令核验。

## WKF 界面与过程

- `Workflow.WorkflowId` 是版本记录的主键。主视图以 `WorkflowRootId` 内联 `WorkflowRoot` 取得名称，再左联 `SysUser` 取创建人。版本、类型、描述、激活、默认和元对象工作流标记存于 `Workflow`。类型说明列出 SMT、DIP、ASS、PACK 示例。 [表结构](../../library/jiban/WKF/object.json#L18) · [主视图 SQL](../../library/jiban/_procedures/WorkflowMainView.sql#L10)
- 树配置绑定 `WorkflowRootTreeView`，声明了版本 ID、根 ID、工作流名称和激活状态四列。主界面设置工作流名称必填，版本、修改时间、创建时间、创建人只读，根 ID、创建人 ID、元对象工作流标记隐藏。主界面组的 `methods`、对象 `valueLists` 为空，五份 JSON 未提供对应的内嵌工作流脚本。 [界面配置](../../library/jiban/WKF/object.json#L135)
- 五个入口的四个过程角色相同。 `MainView → WorkflowMainView` 有 SQL 正文，只按 `@I_PKId` 查询指定版本，查询本身没有激活、默认或类型过滤。 `TreeView → WorkflowRootTreeView`、`SaveData → WorkflowSaveData`、`DeleteView → WorkflowDeleteData` 在基板过程目录及其索引中未找到对应定义，尚无法验证树节点的组织、版本生成、激活互斥或删除依赖。 [过程绑定](../../library/jiban/WKF/object.json#L111) · [主视图查询](../../library/jiban/_procedures/WorkflowMainView.sql#L21) · [过程索引](../../library/jiban/_procedures/index.json#L10464)

## 配置状态与批次流转

**工作流版本的可选状态。** `IsActivity`、`IsDefaultWorkflow`、`IsMetadataflow` 是三个可空的位字段。关联过程 `Workflow_ViewList` 返回一条空选项和符合条件的工作流版本。入选要求 `IsActivity = 1` 且 `IsMetadataFlow` 为 NULL 或 0，显示名由根名称和版本号拼接。它没有按默认标记或类型过滤，也未出现在五个对象的四个绑定中。已核对的是列表可见条件，激活、停用、切换默认及版本更新的写入时机仍缺证据。 [状态字段](../../library/jiban/WKF/object.json#L54) · [工作流选择 SQL](../../library/jiban/_procedures/Workflow_ViewList.sql#L16)

**路线和当前节点。** 下游代码用 `WorkflowStep.WorkflowId` 定位版本中的节点，用 `SpecificationId` 取得节点规程。 `WorkflowPath` 以同版本下的 `WorkflowStepId → ToWorkflowStepId` 表达有向路径。整机不良扫描的回退分支会读取 `IsStartWorkflowStep` 和 `IsDefaultWorkflowPath`。不良节点选择过程以工作流 ID 为参数，并筛选规程的 `IsDefectStep = 1`。这些代码能证明起点、默认路径和不良节点在相关事务中被读取。各入口对应的正式图、节点名称、实际路由条件和终止节点仍待查。 [不良节点列表](../../library/jiban/_procedures/DefectWorkflowStep_ViewList.sql#L32) · [起点及默认路径读取](../../library/jiban/_procedures/Txn_DCDefectScanShowAVNew.sql#L445)

**可追到调用点的过站案例。** `DCCJA` 绑定 `Txn_DCDefectScanSubmitAVNew`。过程在批次当前节点与所选不良节点不一致时返回错误。传送优先使用批次的 `NextWorkflowStepId`，为空时按同版本、当前节点及目标规程 `SPE100000191` 查路径，再以 `Repaire` 及目标节点调用 `TxnBase_LotNonStdMove`。同一事务对象的 `Txn_RepairUnbindDoMethod` 先从当前节点查找通向默认规程的路径，找不到时扩大到同版本，再把解析出的目标交给过站过程。验证到调用点及错误分支，过站引擎内部的提交、回滚和后续状态未做运行验证。 [DCCJA 提交绑定](../../library/jiban/DCCJA/object.json#L4375) · [节点一致性校验](../../library/jiban/_procedures/Txn_DCDefectScanSubmitAVNew.sql#L229) · [维修目标和过站调用](../../library/jiban/_procedures/Txn_DCDefectScanSubmitAVNew.sql#L430) · [解绑路线选择](../../library/jiban/_procedures/Txn_RepairUnbindDoMethod.sql#L234)

正式快照核对所需证据包括按命令导出的插件参数和脚本、三个缺失的配置过程定义，以及工作流根、版本、节点、路径和规程之间的映射。取得映射后，才能把实际起止节点和分支条件归入五个入口中的具体命令。
