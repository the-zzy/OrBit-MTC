# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke

CONTROL_MAP = {'输入框': {'流水号': {'below': '流水号', 'type': 'ControlType.Edit'}},
 '值列表': {'客户': {'below': '客户', 'type': 'ControlType.ComboBox'}},
 '日期': {'维修日期': {'below': '维修日期', 'type': 'ControlType.Edit'}},
 '元对象按钮': {'查询': {'name': '查询', 'type': 'ControlType.Button'}},
 '查询结果': {'结果表': {'id': 'Data Area', 'type': 'ControlType.Custom'}}}

SMOKE_STEPS = [{'参数类型': '输入框', '参数名称': '流水号', '参数值': '23113/327100007574'},
 {'参数类型': '值列表', '参数名称': '客户', '参数值': '小米'},
 {'参数类型': '日期', '参数名称': '维修日期', '参数值': '2021-04-14'},
 {'按钮类型': '元对象按钮', '按钮名称': '查询', '操作': '点击'},
 {'参数类型': '查询结果', '参数名称': '结果表', '参数值': '读取'}]

PARAMETER_KEYS = {'流水号': 'serialNumber', '客户': 'customer', '维修日期': 'repairDate'}


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='CIZQ',
        description='整机维修查询（CIZQ）查询元对象测试执行器',
        control_map=CONTROL_MAP,
        smoke_steps=SMOKE_STEPS,
        parameter_keys=PARAMETER_KEYS,
        query=True,
        default_env='jiban-mes-test',
    ))
