"""Generate a reusable OrBit test entry point from a pulled object."""
import argparse
import json
import os
import re
from pathlib import Path
from pprint import pformat

from orbit_flow import parameter_fields, parse_map


def generate(source, output, env=None, *, controls=None, smoke_steps=None, parameter_keys=(),
             mobile_object=None, tab=None, require_date_range=False):
    definition = json.loads(source.read_text(encoding="utf-8-sig"))
    if not isinstance(definition, dict) or definition.get("kind") not in (
            "标准元对象", "移动事务对象", "查询元对象"):
        raise ValueError("对象定义必须是标准元对象、移动事务对象或查询元对象")
    mobile = definition["kind"] == "移动事务对象"
    if require_date_range and (definition["kind"] != "查询元对象" or smoke_steps is None):
        raise ValueError("限定日期需要查询元对象及内置用例")
    command = definition.get("command")
    name = definition.get("name")
    if not isinstance(command, str) or not re.fullmatch(r"[A-Z0-9]{1,5}", command):
        raise ValueError("对象定义缺少有效的插件命令")
    if not isinstance(name, str) or not name.strip():
        raise ValueError("对象定义缺少功能名称")
    if mobile:
        name, tab = mobile_target(definition, mobile_object, tab)
    elif mobile_object is not None or tab is not None:
        raise ValueError("--mobile-object 和 --tab 仅适用于移动事务对象")
    if output.suffix != ".py":
        raise ValueError("执行器输出文件必须以 .py 结尾")
    if smoke_steps is not None and controls is None:
        raise ValueError("内置用例需要同时提供控件映射")
    if parameter_keys and smoke_steps is None:
        raise ValueError("英文入参键需要同时提供内置用例")

    runtime = Path(__file__).resolve().parent
    try:
        runtime_path = os.path.relpath(runtime, output.resolve().parent)
    except ValueError:
        runtime_path = str(runtime)  # Windows drive letters can differ.
    description = f"{name}（{command}）{definition['kind']}测试执行器"
    constants = ""
    options = '        default_controls=Path(__file__).with_suffix(".controls.json"),'
    if controls is not None:
        mapping = json.loads(controls.read_text(encoding="utf-8-sig"))
        mapped = parse_map(mapping)
        constants = f"\nCONTROL_MAP = {pformat(mapping, width=88, sort_dicts=False)}\n"
        options = "        control_map=CONTROL_MAP,"
    if smoke_steps is not None:
        steps = json.loads(smoke_steps.read_text(encoding="utf-8-sig"))
        if not isinstance(steps, list) or not steps:
            raise ValueError("内置用例必须是非空 JSON 数组")
        for index, step in enumerate(steps, 1):
            if not isinstance(step, dict) or not any(
                step.keys() == {kind, name, value}
                and isinstance(step[kind], str) and isinstance(step[name], str)
                and (step[kind], step[name]) in mapped
                for kind, name, value in (
                    ("参数类型", "参数名称", "参数值"), ("按钮类型", "按钮名称", "操作"))
            ):
                raise ValueError(f"内置用例第 {index} 步缺少有效的控件映射")
        constants += f"\nSMOKE_STEPS = {pformat(steps, width=88, sort_dicts=False)}\n"
        options += "\n        smoke_steps=SMOKE_STEPS,"
        if parameter_keys:
            aliases = {}
            fields = parameter_fields(steps)
            for entry in parameter_keys:
                key, _, field = entry.partition("=")
                if (not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", key) or field not in fields
                        or field in aliases or key in aliases.values()):
                    raise ValueError(f"英文入参键定义无效或重复：{entry!r}")
                aliases[field] = key
            if aliases.keys() != fields.keys():
                raise ValueError("每个内置用例的业务字段都需要一个英文入参键")
            constants += f"\nPARAMETER_KEYS = {pformat(aliases, sort_dicts=False)}\n"
            options += "\n        parameter_keys=PARAMETER_KEYS,"
    if mobile:
        options += f"\n        mobile=True, mobile_tab={tab!r},"
    if definition["kind"] == "查询元对象":
        options += "\n        query=True,"
    if require_date_range:
        options += "\n        require_date_range=True,"
    code = f"""# 由 generate_object_runner.py 生成。
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str((HERE / {runtime_path!r}).resolve()))

import orbit_smoke
{constants}

if __name__ == "__main__":
    raise SystemExit(orbit_smoke.main(
        plugin={command!r},
        description={description!r},
{options}
        default_env={env!r},
    ))
"""
    with output.open("x", encoding="utf-8", newline="\n") as handle:
        handle.write(code)


def mobile_target(definition, requested, tab):
    if definition.get("channel") == "OrDroid" or definition.get("application") == "OrDroid":
        raise ValueError("请拉取 PC 通道的移动事务对象")
    objects = definition.get("objects")
    if not isinstance(objects, list) or not objects or any(
            not isinstance(item, dict) or not isinstance(item.get("name"), str)
            or not item["name"].strip() for item in objects):
        raise ValueError("对象定义缺少已拉取的移动事务对象")
    if requested is None and len(objects) > 1:
        raise ValueError("插件包含多个移动事务对象，请使用 --mobile-object 指定名称或 ID")
    matches = [item for item in objects
               if requested is None or requested in (item.get("id"), item["name"])]
    if len(matches) != 1:
        raise ValueError("必须唯一匹配一个移动事务对象")
    target = matches[0]
    if tab is None and len(objects) > 1:
        tab = target.get("text")
        if any(item is not target and item.get("text") == tab for item in objects):
            raise ValueError("移动事务对象的显示名重复，请使用 --tab 指定实际页签")
    if (len(objects) > 1 or tab is not None) and (not isinstance(tab, str) or not tab.strip()):
        raise ValueError("请使用 --tab 指定客户端页签的实际显示名")
    return target["name"], tab


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("object", type=Path, help="拉取的对象 object.json")
    parser.add_argument("--output", type=Path, required=True, help="生成的 Python 执行器路径")
    parser.add_argument("--env", help="执行器默认使用的测试环境")
    parser.add_argument("--controls", type=Path, help="嵌入已采集的功能控件映射")
    parser.add_argument("--smoke-steps", type=Path, help="嵌入默认冒烟用例 JSON")
    parser.add_argument("--param-key", action="append", default=[], metavar="KEY=FIELD",
                        help="将英文 JSON 键映射到业务字段，可重复指定")
    parser.add_argument("--require-date-range", action="store_true", help="内置查询必须提供递增的日期范围")
    parser.add_argument("--mobile-object", help="移动事务对象名称或 ID")
    parser.add_argument("--tab", help="覆盖移动事务页签的实际显示名")
    args = parser.parse_args()
    try:
        generate(args.object, args.output, args.env,
                 controls=args.controls, smoke_steps=args.smoke_steps, parameter_keys=args.param_key,
                 require_date_range=args.require_date_range,
                 mobile_object=args.mobile_object, tab=args.tab)
    except (OSError, ValueError) as error:
        parser.exit(1, f"生成失败：{error}\n")
    print(args.output)


if __name__ == "__main__":
    main()
