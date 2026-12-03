# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='CAPA',
        description='CapacityQuery（CAPA）移动事务对象测试执行器',
        default_controls=Path(__file__).with_suffix(".controls.json"),
        mobile=True, mobile_tab=None,
        default_env='jiban-mes-test',
    ))
