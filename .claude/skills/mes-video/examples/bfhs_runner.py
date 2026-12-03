# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke

CONTROL_MAP = {'查询结果': {'配置列表': {'id': 'Data Area', 'type': 'ControlType.Custom'}},
 '元对象按钮': {'新增': {'slot': 1, 'count': 9}, '取消': {'slot': 5, 'count': 9}},
 '输入框': {'控制类型': {'below': '控制类型', 'type': 'ControlType.Edit'},
         '控制值': {'below': '控制值', 'type': 'ControlType.Edit'},
         '老化时间(小时)': {'below': '老化时间(小时)', 'type': 'ControlType.Edit'},
         '备注': {'below': '备注', 'type': 'ControlType.Edit'}},
 '布尔': {'启动否': {'below': '启动否', 'type': 'ControlType.CheckBox'}}}

SMOKE_STEPS = [{'参数类型': '查询结果', '参数名称': '配置列表', '参数值': '读取'},
 {'按钮类型': '元对象按钮', '按钮名称': '新增', '操作': '点击'},
 {'参数类型': '输入框', '参数名称': '控制类型', '参数值': 'MO'},
 {'参数类型': '输入框', '参数名称': '控制值', '参数值': 'BFHS-V11-DRAFT-20261203'},
 {'参数类型': '输入框', '参数名称': '老化时间(小时)', '参数值': '2'},
 {'参数类型': '布尔', '参数名称': '启动否', '参数值': False},
 {'参数类型': '输入框', '参数名称': '备注', '参数值': 'Draft cancel training'},
 {'按钮类型': '元对象按钮', '按钮名称': '取消', '操作': '点击'},
 {'参数类型': '查询结果', '参数名称': '配置列表', '参数值': '读取'}]

PARAMETER_KEYS = {'控制类型': 'controlType',
 '控制值': 'controlValue',
 '老化时间(小时)': 'agingHours',
 '启动否': 'enabled',
 '备注': 'remarks'}


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='BFHS',
        description='烽火料号设置（BFHS）标准元对象测试执行器',
        control_map=CONTROL_MAP,
        smoke_steps=SMOKE_STEPS,
        parameter_keys=PARAMETER_KEYS,
        default_env='jiban-mes-test',
    ))
