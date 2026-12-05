"""部署后自检：核对功能是否真的装上了。

用法：
    .venv/Scripts/python.exe config/verify.py <env> [功能,功能...]

只读，不改任何数据。输出每个检查项的 PASS / FAIL。
"""
import io
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(Path(__file__).resolve().parent))

OUT = ROOT / "var" / f"verify-{sys.argv[1] if len(sys.argv) > 1 else 'x'}.txt"
sys.stdout = io.TextIOWrapper(open(OUT, "wb"), encoding="utf-8", write_through=True)

from gen_config import connect  # noqa: E402

FEATURES = {
    "Table": [
        ("表 SMTKittingRelease", "SELECT COUNT(*) AS C FROM sys.tables WHERE name='SMTKittingRelease'", 1),
        ("表 SMTKittingReleaseItem", "SELECT COUNT(*) AS C FROM sys.tables WHERE name='SMTKittingReleaseItem'", 1),
        ("表 SMTKittingReleaseLog", "SELECT COUNT(*) AS C FROM sys.tables WHERE name='SMTKittingReleaseLog'", 1),
    ],
    "Core": [
        ("过程 PDA_SMTKittingAudit", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingAudit'", 1),
        ("过程 PDA_SMTKittingAbnormalListDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingAbnormalListDoMethod'", 1),
        ("过程 PDA_SMTKittingGateCheck", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingGateCheck'", 1),
        ("过程 PDA_SMTKittingShiftPushDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingShiftPushDoMethod'", 1),
        ("配置 SMTKittingGateEnabled", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingGateEnabled'", 1),
        ("配置 SMTKittingGateResetTimes", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingGateResetTimes'", 1),
        ("配置 SMTKittingGateAccessCode", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingGateAccessCode'", 1),
    ],
    # 2026-11-27 决策（口径澄清）：
    #   上料 —— **不插门禁**。上料那一刻还没有核对状态 → 走"未纳管"必然放行；
    #          真触发时反而是"放行还没上料的站位、拦住已上好料的正常站位"，方向反了。
    #   换料 —— **保留门禁**。核对有异常时，正常站位不许再"正常换正常"，
    #          必须先处理异常站位；异常站位本身放行（修复通道）。
    "Gate": [
        ("上料过程未插门禁（已撤销）",
         "SELECT CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTCheckMLotInput') AND definition LIKE '%PDA_SMTKittingGateCheck%'", 1),
        ("换料过程已插门禁 PDA_SMTCheckMLotInput2",
         "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTCheckMLotInput2') AND definition LIKE '%PDA_SMTKittingGateCheck%'", 1),
        ("门禁判定过程仍在",
         "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingGateCheck'", 1),
        # 2026-12-03 客户口径：去掉影子模式、真拦截、不做定时撤销管控
        ("门禁真拦（影子模式关）",
         "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingGateShadowMode' AND ParameterValue='0'", 1),
        ("门禁总开关开",
         "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingGateEnabled' AND ParameterValue='1'", 1),
        ("门禁不再按班次自动放行",
         "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTKittingGateCheck') AND definition LIKE '%不做定时撤销管控%'", 1),
        ("核对过程不再补班次重置流水",
         "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTKittingAudit') AND definition LIKE '%不做定时撤销管控%'", 1),
        ("撤销不限班次",
         "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTKittingCancel') AND definition LIKE '%不做定时撤销管控%'", 1),
    ],
    "UI": [
        ("移动事务 SMTKittingAudit", "SELECT COUNT(*) AS C FROM dbo.MobileObject WHERE MobileObjectName='SMTKittingAudit'", 1),
        # 版面照旧「SMT 套料检查」：三列、字段宽 76
        ("版面 三列", "SELECT COUNT(*) AS C FROM dbo.MobileObject WHERE MobileObjectName='SMTKittingAudit' AND ColumnCount=3 AND FieldWidth=76", 1),
        # 核对方法隐藏：机台号输入框挂联动 '[KittingScan]'，扫完机台号自动核对，不用点按钮
        ("方法 KittingScan 隐藏（机台号联动触发）", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='KittingScan' AND IsHidden=1", 1),
        ("机台号挂联动方法", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter WHERE MobileObjectParameterName='MachineNumber' AND LinkToValueListParameter='[KittingScan]'", 1),
        # 机器编号独占一行（ControlLine=1，跟站位表名称一样宽），紧贴在差异明细网格上一行
        ("机器编号整行且紧贴网格", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter p JOIN dbo.MobileObject m ON m.MobileObjectId=p.MobileObjectId WHERE m.MobileObjectName='SMTKittingAudit' AND p.MobileObjectParameterName='MachineNumber' AND p.ControlLine=1 AND p.ParameterSequence='12'", 1),
        ("方法 KittingOK 可见", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='KittingOK' AND IsHidden=0", 1),
        ("方法 AbnormalList 可见", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='AbnormalList' AND IsHidden=0", 1),
        ("网格参数 KittingList", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter WHERE MobileObjectParameterName='KittingList' AND IsGrid=1 AND IsHidden=0 AND ControlLine=10", 1),
        # 2026-11-27：差异明细网格设为只读
        ("网格只读", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter WHERE MobileObjectParameterName='KittingList' AND IsReadOnly=1", 1),
        # 新增三个字段：产能/小时、站位表名称（机器编号本来就有）
        ("字段 产能/小时", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter p JOIN dbo.MobileObject m ON m.MobileObjectId=p.MobileObjectId WHERE m.MobileObjectName='SMTKittingAudit' AND p.MobileObjectParameterName='Capacity' AND p.IsReadOnly=1 AND p.IsHidden=0", 1),
        ("字段 站位表名称", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter p JOIN dbo.MobileObject m ON m.MobileObjectId=p.MobileObjectId WHERE m.MobileObjectName='SMTKittingAudit' AND p.MobileObjectParameterName='SMTMountName' AND p.IsReadOnly=1 AND p.IsHidden=0", 1),
        # 隐藏参数：机台号输入框清空后靠它
        ("隐藏字段 KittingMachineNumber", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter p JOIN dbo.MobileObject m ON m.MobileObjectId=p.MobileObjectId WHERE m.MobileObjectName='SMTKittingAudit' AND p.MobileObjectParameterName='KittingMachineNumber' AND p.IsHidden=1", 1),
        ("核对方法传 KittingMachineNumber", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='KittingScan' AND TxnParameter LIKE '%KittingMachineNumber%'", 1),
        ("点OK方法传 KittingMachineNumber", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='KittingOK' AND TxnParameter LIKE '%KittingMachineNumber%'", 1),
        ("异常清单传 KittingMachineNumber", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='AbnormalList' AND TxnParameter LIKE '%KittingMachineNumber%'", 1),
        # 核对过程：回填机台号清空 + 隐藏字段 + 产能/小时 + 新消息
        ("核对过程清空机台号", "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTKittingAudit') AND definition LIKE '%KittingMachineNumber%' AND definition LIKE '%Capacity%'", 1),
        ("只读统计参数 6 个", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter WHERE MobileObjectParameterName IN ('SlotTotal','SlotOK','AbnormalCount','SlotDataIssue','ReplaceCount','KittingResult') AND IsReadOnly=1", 6),
        # PDA 组 OD0100000005 上限 24 项，正式库已挂满 → 本功能不挂 PDA，只走 PC 端。
        # 组已满时"没挂载"算通过；没挂满却也没挂上，才算 FAIL。
        ("PDA 挂载（组满 24 项则允许不挂）",
         "SELECT CASE WHEN (SELECT COUNT(*) FROM dbo.OrDroid_MobileObject WHERE OrDroidPluginId='OD0100000005') >= 24 "
         "THEN 1 WHEN EXISTS (SELECT 1 FROM dbo.OrDroid_MobileObject O WHERE O.MobileObjectId="
         "(SELECT TOP 1 MobileObjectId FROM dbo.MobileObject WHERE MobileObjectName='SMTKittingAudit')) THEN 1 ELSE 0 END AS C", 1),
        # 2026-12-04：核对页签已并入 ABNOR 组（原独立插件页签组作废）
        ("PC 挂载 SysParameter（ABNOR 组）", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='[MOBILETXN:上料缺漏查询PDA]' AND ParameterValue='SMTKittingAudit'", 1),
        ("按钮文案 核对", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='KittingScan' AND Text2=N'核对'", 1),
        ("按钮文案 OK放行", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='KittingOK' AND Text2=N'OK放行'", 1),
        ("按钮文案 异常清单", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='AbnormalList' AND Text2=N'异常清单'", 1),
        # 文案（SysText.Text2）：页面字段标题、按钮文字、网格列头全靠它，缺一条就显示英文。
        # 2026-11-27 踩过：正式库这批行被重建过，Text2 全空，自检却没查 → 补齐 12 条。
        ("文案 站位总数", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='SlotTotal' AND Text2=N'站位总数'", 1),
        ("文案 正常数", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='SlotOK' AND Text2=N'正常数'", 1),
        ("文案 异常数", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='AbnormalCount' AND Text2=N'异常数'", 1),
        ("文案 数据问题", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='SlotDataIssue' AND Text2=N'数据问题'", 1),
        ("文案 替代料", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='ReplaceCount' AND Text2=N'替代料'", 1),
        ("文案 结论", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='KittingResult' AND Text2=N'结论'", 1),
        ("文案 差异明细", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='KittingList' AND Text2=N'差异明细'", 1),
        ("文案 标题 SMT套料检查", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='SMTKittingAudit' AND Text2=N'（新）SMT套料检查'", 1),
        ("文案 正确料号(精确大小写)", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='BOMProductName' COLLATE Latin1_General_BIN2 AND Text2=N'正确料号'", 1),
        ("文案 当前料号", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='LotProductName' AND Text2=N'当前料号'", 1),
        ("文案 产能/小时", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='Capacity' AND Text2=N'产能/小时'", 1),
        ("文案 站位表名称", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='SMTMountName' AND Text2=N'站位表名称'", 1),
    ],
    "Plugin": [
        ("过程 PDA_SMTKittingCancel", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingCancel'", 1),
        # 2026-12-04：PC 端独立插件 SMTK 已撤，功能并入 ABNOR 的页签组
        ("PC 插件 SMTK 已撤",
         "SELECT CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END AS C FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand)='SMTK'", 1),
        ("独立页签组已清空",
         "SELECT CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END AS C FROM dbo.SysParameter WHERE ParameterName='[MOBILETXN:SMT套料核对]'", 1),
        # ABNOR 组里现在挂着核对 + 撤销两个页签
        ("ABNOR 组 挂核对页签", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='[MOBILETXN:上料缺漏查询PDA]' AND ParameterValue='SMTKittingAudit'", 1),
        ("ABNOR 组 挂撤销页签", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='[MOBILETXN:上料缺漏查询PDA]' AND ParameterValue='SMTKittingCancel'", 1),
        # ABNOR 里移走了 SMT制程查询 / 基板装车检查（两者在别处都有入口）
        ("ABNOR 已无 SMT制程查询",
         "SELECT CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END AS C FROM dbo.SysParameter WHERE ParameterName='[MOBILETXN:上料缺漏查询PDA]' AND ParameterValue='InspectionSMTRecordQuery'", 1),
        ("ABNOR 已无 基板装车检查",
         "SELECT CASE WHEN COUNT(*)=0 THEN 1 ELSE 0 END AS C FROM dbo.SysParameter WHERE ParameterName='[MOBILETXN:上料缺漏查询PDA]' AND ParameterValue='DipOQACheckQty'", 1),
        # 撤销核对移动事务
        ("移动事务 SMTKittingCancel", "SELECT COUNT(*) AS C FROM dbo.MobileObject WHERE MobileObjectName='SMTKittingCancel'", 1),
        ("方法 KittingCancel 可见", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='KittingCancel' AND IsHidden=0 AND SQLDoTxn='PDA_SMTKittingCancel'", 1),
        ("撤销方法传参", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='KittingCancel' AND TxnParameter LIKE '%CancelReason%' AND TxnParameter LIKE '%MachineNumber%'", 1),
        ("撤销页面参数 6 个", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter p JOIN dbo.MobileObject m ON m.MobileObjectId=p.MobileObjectId WHERE m.MobileObjectName='SMTKittingCancel'", 6),
        ("撤销结果字段只读", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter p JOIN dbo.MobileObject m ON m.MobileObjectId=p.MobileObjectId WHERE m.MobileObjectName='SMTKittingCancel' AND p.MobileObjectParameterName='CancelResult' AND p.IsReadOnly=1", 1),
        # 文案
        ("文案 标题 套料核对撤销", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='SMTKittingCancel' AND Text2=N'（新）SMT套料核对撤销'", 1),
        ("文案 按钮 撤销核对", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='KittingCancel' AND Text2=N'撤销核对'", 1),
        ("文案 撤销原因", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='CancelReason' AND Text2=N'撤销原因'", 1),
        ("文案 撤销结果", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='CancelResult' AND Text2=N'撤销结果'", 1),
        # OrDroid 插件：由脚本调 CreateOrDriodPluginDoMethod 生成，命令与 PC 插件一致
        ("OrDroid 插件 SMTK", "SELECT COUNT(*) AS C FROM dbo.OrDroidPlugin WHERE RTRIM(OrDroidPluginCommand)='SMTK'", 1),
        ("OrDroid 插件挂 2 个页面", "SELECT COUNT(*) AS C FROM dbo.OrDroid_MobileObject O JOIN dbo.OrDroidPlugin P ON P.OrDroidPluginId=O.OrDroidPluginId WHERE RTRIM(P.OrDroidPluginCommand)='SMTK'", 2),
        ("OrDroid 挂核对页", "SELECT COUNT(*) AS C FROM dbo.OrDroid_MobileObject O JOIN dbo.OrDroidPlugin P ON P.OrDroidPluginId=O.OrDroidPluginId WHERE RTRIM(P.OrDroidPluginCommand)='SMTK' AND O.MobileObjectId=(SELECT TOP 1 MobileObjectId FROM dbo.MobileObject WHERE MobileObjectName='SMTKittingAudit')", 1),
        ("OrDroid 挂撤销页", "SELECT COUNT(*) AS C FROM dbo.OrDroid_MobileObject O JOIN dbo.OrDroidPlugin P ON P.OrDroidPluginId=O.OrDroidPluginId WHERE RTRIM(P.OrDroidPluginCommand)='SMTK' AND O.MobileObjectId=(SELECT TOP 1 MobileObjectId FROM dbo.MobileObject WHERE MobileObjectName='SMTKittingCancel')", 1),
    ],
    "Report": [
        ("过程 PDA_SMTKittingLogQueryDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingLogQueryDoMethod'", 1),
        ("过程 PDA_SMTKittingOpenNGQueryDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingOpenNGQueryDoMethod'", 1),
        ("过程 PDA_SMTKittingShiftSummaryQueryDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingShiftSummaryQueryDoMethod'", 1),
        # 独立插件 + 查询元对象（全新功能，2026-12-03 定案）
        ("插件 SKRP 存在", "SELECT COUNT(*) AS C FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand)='SKRP'", 1),
        ("插件 SKRP 类型 1 / Plugin Query.dll", "SELECT COUNT(*) AS C FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand)='SKRP' AND PluginType='1' AND PluginFileName='Plugin Query.dll'", 1),
        ("插件 SKRP 绑定元对象", "SELECT COUNT(*) AS C FROM dbo.SysPlugIn p JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(p.MetadataId) WHERE RTRIM(p.PluginCommand)='SKRP' AND m.MetadataName='SMTKittingAuditReport'", 1),
        ("报表元对象 SMTKittingAuditReport", "SELECT COUNT(*) AS C FROM dbo.SysMetadata WHERE MetadataName='SMTKittingAuditReport'", 1),
        ("元字段组 1 个（三个查询合并成一组）", "SELECT COUNT(*) AS C FROM dbo.SysMetadataFieldGroup g JOIN dbo.SysMetadata m ON RTRIM(g.MetadataId)=RTRIM(m.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport'", 1),
        ("组名 套料核对记录", "SELECT COUNT(*) AS C FROM dbo.SysMetadataFieldGroup g JOIN dbo.SysMetadata m ON RTRIM(g.MetadataId)=RTRIM(m.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport' AND g.FieldGroupName=N'套料核对记录'", 1),
        # 按钮 3 个：核对流水 / 未闭环NG / 按班汇总（2026-12-03 客户决定不做推送，按班推送按钮已删）
        ("按钮 3 个", "SELECT COUNT(*) AS C FROM dbo.SysMetadataMethod mm JOIN dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId)=RTRIM(mm.MetadataFieldGroupId) JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(g.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport'", 3),
        ("按钮 核对流水", "SELECT COUNT(*) AS C FROM dbo.SysMetadataMethod mm JOIN dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId)=RTRIM(mm.MetadataFieldGroupId) JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(g.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport' AND mm.MethodName=N'核对流水' AND mm.SQLDoMethod='PDA_SMTKittingLogQueryDoMethod'", 1),
        ("按钮 未闭环NG", "SELECT COUNT(*) AS C FROM dbo.SysMetadataMethod mm JOIN dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId)=RTRIM(mm.MetadataFieldGroupId) JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(g.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport' AND mm.MethodName=N'未闭环NG' AND mm.SQLDoMethod='PDA_SMTKittingOpenNGQueryDoMethod'", 1),
        ("按钮 按班汇总", "SELECT COUNT(*) AS C FROM dbo.SysMetadataMethod mm JOIN dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId)=RTRIM(mm.MetadataFieldGroupId) JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(g.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport' AND mm.MethodName=N'按班汇总' AND mm.SQLDoMethod='PDA_SMTKittingShiftSummaryQueryDoMethod'", 1),
        # 查询条件：核对流水 6 个 / 未闭环NG 4 个 / 按班汇总 4 个 = 14
        ("查询条件 6 个（一组一套）", "SELECT COUNT(*) AS C FROM dbo.SysMetadataQuery q JOIN dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId)=RTRIM(q.MetadataFieldGroupId) JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(g.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport'", 6),
        ("条件 MOName 在这一组里", "SELECT COUNT(*) AS C FROM dbo.SysMetadataQuery q JOIN dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId)=RTRIM(q.MetadataFieldGroupId) JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(g.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport' AND q.FieldName='MOName'", 1),
        # 文案 9 条（条件标题 + 3 个页签名）
        ("文案 8 条（含插件名中英文繁）", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner='[Public Text]' AND TextModule IN ('BeginDate','EndDate','ShiftCode','MachineNumber','MOName','ResultStatus','套料核对记录','SMT套料检查报表')", 8),
        ("插件名中英文繁都填了", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner='[Public Text]' AND TextModule='SMT套料检查报表' AND ISNULL(Text1,'')<>'' AND ISNULL(Text2,'')<>'' AND ISNULL(Text3,'')<>''", 1),
        # 菜单：和 QUMR 同组、序号紧跟其后
        ("菜单挂 TV 通用查询组 seq 03", "SELECT COUNT(*) AS C FROM dbo.SysMenu m JOIN dbo.SysPlugIn p ON RTRIM(p.PluginId)=RTRIM(m.PlugInId) WHERE RTRIM(p.PluginCommand)='SKRP' AND RTRIM(m.MenuGroupId)='SUU10000023Q' AND RTRIM(m.MenuSequence)='03'", 1),
        # 过程口径：撤销统计 + 工单号过滤
        ("按班汇总含撤销统计列", "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTKittingShiftSummaryQueryDoMethod') AND definition LIKE '%撤销次数%' AND definition LIKE '%撤销机台数%'", 1),
        ("未闭环NG 含工单号过滤", "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTKittingOpenNGQueryDoMethod') AND definition LIKE '%@MOName%'", 1),
        ("按班汇总 含工单号过滤", "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTKittingShiftSummaryQueryDoMethod') AND definition LIKE '%@MOName%'", 1),
        # 开始日期必填 + 跨度上限（防数据爆炸）
        ("三个过程开始日期必填", "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id IN (OBJECT_ID('PDA_SMTKittingLogQueryDoMethod'), OBJECT_ID('PDA_SMTKittingOpenNGQueryDoMethod'), OBJECT_ID('PDA_SMTKittingShiftSummaryQueryDoMethod')) AND definition LIKE '%请先选择开始日期%'", 3),
        ("三个过程跨度上限 1 年", "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id IN (OBJECT_ID('PDA_SMTKittingLogQueryDoMethod'), OBJECT_ID('PDA_SMTKittingOpenNGQueryDoMethod'), OBJECT_ID('PDA_SMTKittingShiftSummaryQueryDoMethod')) AND definition LIKE '%查询跨度不能超过一年%'", 3),
        # QUMR「套料/物料核对记录查询」页签里新增的那 1 个按钮（2026-12-03 客户口径：只加一个）
        ("包装过程 Query_SMTKittingAuditDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='Query_SMTKittingAuditDoMethod'", 1),
        ("QUMR 页签新增 1 个按钮", "SELECT COUNT(*) AS C FROM dbo.SysMetadataMethod mm JOIN dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId)=RTRIM(mm.MetadataFieldGroupId) JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(g.MetadataId) WHERE m.MetadataName='MOLotOnRecordQuery' AND g.FieldGroupName='Query_NestingRecord Group' AND mm.MethodName=N'新套料记录管控查询'", 1),
        ("QUMR 按钮绑的过程正确", "SELECT COUNT(*) AS C FROM dbo.SysMetadataMethod mm JOIN dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId)=RTRIM(mm.MetadataFieldGroupId) JOIN dbo.SysMetadata m ON RTRIM(m.MetadataId)=RTRIM(g.MetadataId) WHERE m.MetadataName='MOLotOnRecordQuery' AND mm.MethodName=N'新套料记录管控查询' AND mm.SQLDoMethod='Query_SMTKittingAuditDoMethod' AND mm.MainViewParameter='DateFrom,DateTo,MOName'", 1),
        ("QUMR 按钮文案中英文繁", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner='[Public Text]' AND TextModule=N'新套料记录管控查询' AND ISNULL(Text1,'')<>'' AND ISNULL(Text2,'')<>'' AND ISNULL(Text3,'')<>''", 1),
    ],
}


def main():
    env = sys.argv[1]
    wanted = sys.argv[2].split(",") if len(sys.argv) > 2 else list(FEATURES.keys())

    conn = connect(env)
    cur = conn.cursor()
    cur.execute("SELECT DB_NAME() AS Db")
    print(f"=== verify {env} / {cur.fetchone()['Db']}")
    print(f"    检查功能: {wanted}")
    print()

    failed = 0
    total = 0
    for feat in wanted:
        if feat not in FEATURES:
            print(f"[{feat}] 未知功能，跳过")
            continue
        print(f"[{feat}]")
        for label, sql, expect in FEATURES[feat]:
            try:
                cur.execute(sql)
                got = cur.fetchone()["C"]
            except Exception as e:  # noqa: BLE001
                print(f"    FAIL  {label}  查询报错: {e}")
                failed += 1
                total += 1
                continue
            total += 1
            ok = int(got) >= expect
            if not ok:
                failed += 1
            print(f"    {'PASS ' if ok else 'FAIL '} {label}  (期望>={expect}, 实际 {got})")
        print()

    print(f"=== {total - failed}/{total} 通过")
    conn.close()
    if failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
