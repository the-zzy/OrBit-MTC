# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke

CONTROL_MAP = {'元对象按钮': {'新增': {'slot': 1, 'count': 9}, '取消': {'slot': 5, 'count': 9}},
 '输入框': {'采集项名称': {'below': '采集项名称', 'type': 'ControlType.Edit'},
         '备注': {'below': '备注', 'type': 'ControlType.Edit'}},
 '值列表': {'产品类别': {'below': '产品类别', 'type': 'ControlType.ComboBox'}}}

SMOKE_STEPS = [{'按钮类型': '元对象按钮', '按钮名称': '新增', '操作': '点击'},
 {'参数类型': '输入框', '参数名称': '采集项名称', '参数值': 'PDRD自动化测试'},
 {'参数类型': '输入框', '参数名称': '备注', '参数值': '基板测试表单输入验证'},
 {'按钮类型': '元对象按钮', '按钮名称': '取消', '操作': '点击'}]

PARAMETER_KEYS = {'采集项名称': 'itemName', '备注': 'remarks'}


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='PDRD',
        description='物料基础数据维护（PDRD）元对象测试执行器',
        control_map=CONTROL_MAP,
        smoke_steps=SMOKE_STEPS,
        parameter_keys=PARAMETER_KEYS,
        default_env='jiban-mes-test',
    ))
