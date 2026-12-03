# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke

CONTROL_MAP = {'输入框': {'扫描条码': {'below': '扫描条码', 'type': 'ControlType.Pane'}},
 '事务按钮': {'解锁': {'name': '解锁', 'type': 'ControlType.Pane'},
          '设置锁定': {'name': '设置锁定', 'type': 'ControlType.Pane'}}}

SMOKE_STEPS = [{'参数类型': '输入框', '参数名称': '扫描条码', '参数值': ''},
 {'按钮类型': '事务按钮', '按钮名称': '解锁', '操作': '点击'},
 {'参数类型': '输入框', '参数名称': '扫描条码', '参数值': ''},
 {'按钮类型': '事务按钮', '按钮名称': '设置锁定', '操作': '点击'}]

PARAMETER_KEYS = {'扫描条码': 'lotNumber'}


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='PCNLK',
        description='PCNLockManage（PCNLK）移动事务对象测试执行器',
        control_map=CONTROL_MAP,
        smoke_steps=SMOKE_STEPS,
        parameter_keys=PARAMETER_KEYS,
        mobile=True, mobile_tab=None,
        default_env='jiban-mes-test',
    ))
