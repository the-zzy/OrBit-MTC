# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke

CONTROL_MAP = {'日期': {'开始日期': {'below': '开始日期', 'type': 'ControlType.Edit'},
        '结束日期': {'below': '结束日期', 'type': 'ControlType.Edit'}},
 '元对象按钮': {'查询': {'name': '查询', 'type': 'ControlType.Button'}},
 '查询结果': {'结果表': {'id': 'Data Area', 'type': 'ControlType.Custom'}}}

SMOKE_STEPS = [{'参数类型': '日期', '参数名称': '开始日期', '参数值': '2026-10-26'},
 {'参数类型': '日期', '参数名称': '结束日期', '参数值': '2026-10-26'},
 {'按钮类型': '元对象按钮', '按钮名称': '查询', '操作': '点击'},
 {'参数类型': '查询结果', '参数名称': '结果表', '参数值': '读取'}]

PARAMETER_KEYS = {'开始日期': 'startDate', '结束日期': 'endDate'}


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='CERR',
        description='无尘车间环境记录（CERR）查询元对象测试执行器',
        control_map=CONTROL_MAP,
        smoke_steps=SMOKE_STEPS,
        parameter_keys=PARAMETER_KEYS,
        query=True,
        default_env='jiban-mes-test',
    ))
