# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke

CONTROL_MAP = {'日期': {'开始日期': {'below': '开始日期', 'type': 'ControlType.Edit'},
        '结束日期': {'below': '结束日期', 'type': 'ControlType.Edit'}},
 '输入框': {'设备资产条码': {'below': '设备资产条码', 'type': 'ControlType.Edit'},
         '负载编码': {'below': '负载编码', 'type': 'ControlType.Edit'}},
 '元对象按钮': {'汇总查询': {'name': '汇总查询', 'type': 'ControlType.Button', 'feedback': '查询成功'}},
 '查询结果': {'结果表': {'id': 'Data Area', 'type': 'ControlType.Custom'}}}

SMOKE_STEPS = [{'参数类型': '日期', '参数名称': '开始日期', '参数值': '2026-10-29'},
 {'参数类型': '日期', '参数名称': '结束日期', '参数值': '2026-10-30'},
 {'参数类型': '输入框', '参数名称': '设备资产条码', '参数值': '9999999'},
 {'参数类型': '输入框', '参数名称': '负载编码', '参数值': '9999999-001'},
 {'按钮类型': '元对象按钮', '按钮名称': '汇总查询', '操作': '点击'},
 {'参数类型': '查询结果', '参数名称': '结果表', '参数值': '读取'}]

PARAMETER_KEYS = {'开始日期': 'startDate',
 '结束日期': 'endDate',
 '设备资产条码': 'assetBarcode',
 '负载编码': 'loadCode'}


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='ACLWB',
        description='老化柜负载维保统计（ACLWB）查询元对象测试执行器',
        control_map=CONTROL_MAP,
        smoke_steps=SMOKE_STEPS,
        parameter_keys=PARAMETER_KEYS,
        query=True,
        require_date_range=True,
        default_env='jiban-mes-test',
    ))
