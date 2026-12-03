# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke

CONTROL_MAP = {'查询结果': {'AGV路线列表': {'id': 'Data Area', 'type': 'ControlType.Custom'}},
 '元对象按钮': {'新增': {'slot': 1, 'count': 9}, '取消': {'slot': 5, 'count': 9}},
 '值列表': {'场地': {'below': '场地', 'type': 'ControlType.ComboBox'}}}

SMOKE_STEPS = [{'参数类型': '查询结果', '参数名称': 'AGV路线列表', '参数值': '读取'},
 {'按钮类型': '元对象按钮', '按钮名称': '新增', '操作': '点击'},
 {'参数类型': '值列表', '参数名称': '场地', '参数值': '1000'},
 {'按钮类型': '元对象按钮', '按钮名称': '取消', '操作': '点击'},
 {'参数类型': '查询结果', '参数名称': 'AGV路线列表', '参数值': '读取'}]

PARAMETER_KEYS = {'场地': 'site'}


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='AGVS',
        description='AGV轨道（AGVS）标准元对象测试执行器',
        control_map=CONTROL_MAP,
        smoke_steps=SMOKE_STEPS,
        parameter_keys=PARAMETER_KEYS,
        default_env='jiban-mes-test',
    ))
