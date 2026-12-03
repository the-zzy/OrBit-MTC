# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke

CONTROL_MAP = {'元对象按钮': {'新增': {'slot': 1, 'count': 9}, '保存': {'slot': 4, 'count': 9}},
 '输入框': {'产品组': {'below': '产品组', 'type': 'ControlType.Edit'},
         '产品组简称': {'below': '产品组简称', 'type': 'ControlType.Edit'},
         '产品组描述': {'below': '产品组描述', 'type': 'ControlType.Edit'}},
 '布尔': {'是否采集D/C': {'below': '是否采集D/C', 'type': 'ControlType.CheckBox'},
        '是否采集 LotNO': {'below': '是否采集 LotNO', 'type': 'ControlType.CheckBox'}},
 '值列表': {'产品总类': {'below': '产品总类', 'type': 'ControlType.ComboBox'}},
 '保存后校验': {'产品组': {'below': '产品组', 'type': 'ControlType.Edit'},
           '产品组简称': {'below': '产品组简称', 'type': 'ControlType.Edit'},
           '产品组描述': {'below': '产品组描述', 'type': 'ControlType.Edit'}}}

SMOKE_STEPS = [{'按钮类型': '元对象按钮', '按钮名称': '新增', '操作': '点击'},
 {'参数类型': '输入框', '参数名称': '产品组', '参数值': 'PROF smoke'},
 {'参数类型': '输入框', '参数名称': '产品组简称', '参数值': 'PROF'},
 {'参数类型': '输入框', '参数名称': '产品组描述', '参数值': 'Product family form test'},
 {'参数类型': '布尔', '参数名称': '是否采集D/C', '参数值': True},
 {'参数类型': '布尔', '参数名称': '是否采集 LotNO', '参数值': False},
 {'参数类型': '值列表', '参数名称': '产品总类', '参数值': '产品'},
 {'按钮类型': '元对象按钮', '按钮名称': '保存', '操作': '点击'},
 {'参数类型': '保存后校验', '参数名称': '产品组', '参数值': 'PROF smoke'},
 {'参数类型': '保存后校验', '参数名称': '产品组简称', '参数值': 'PROF'},
 {'参数类型': '保存后校验', '参数名称': '产品组描述', '参数值': 'Product family form test'}]

PARAMETER_KEYS = {'产品组': 'groupName',
 '产品组简称': 'shortName',
 '产品组描述': 'description',
 '是否采集D/C': 'collectDateCode',
 '是否采集 LotNO': 'collectLotNumber',
 '产品总类': 'category'}


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='PROF',
        description='产品族（PROF）标准元对象测试执行器',
        control_map=CONTROL_MAP,
        smoke_steps=SMOKE_STEPS,
        parameter_keys=PARAMETER_KEYS,
        default_env='jiban-mes-test',
    ))
