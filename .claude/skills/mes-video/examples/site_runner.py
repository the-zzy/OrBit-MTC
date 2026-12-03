# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / '..\\scripts').resolve()))

import orbit_smoke


if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin='SITE',
        description='场地（SITE）元对象测试执行器',
        default_controls=Path(__file__).with_suffix(".controls.json"),
        default_env='jiban-mes-test',
    ))
