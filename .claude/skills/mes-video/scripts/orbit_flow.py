"""Validate and execute an ordered OrBit test case against a reusable control map."""
import json
from datetime import date


FIXED_PARAMETER_TYPES = {"回读", "查询结果"}


def parameter_fields(template):
    return dict.fromkeys(step["参数名称"] for step in template
                         if "参数名称" in step and step.get("参数类型") not in FIXED_PARAMETER_TYPES)


def bind_parameters(template, values, parameter_keys=None, *, query=False):
    if not isinstance(values, dict):
        raise ValueError("业务参数必须是 JSON 对象")
    fields = parameter_fields(template)
    keys = parameter_keys if parameter_keys is not None else {field: field for field in fields}
    expected = set(keys.values())
    missing = set() if query else expected - values.keys()
    unknown = values.keys() - expected
    if missing or unknown:
        details = []
        if missing:
            details.append("缺少参数 " + "、".join(sorted(missing)))
        if unknown:
            details.append("未知参数 " + "、".join(sorted(unknown)))
        raise ValueError("；".join(details))
    steps = [
        dict(step, 参数值=values.get(keys[step["参数名称"]], ""))
        if "参数名称" in step and step.get("参数类型") not in FIXED_PARAMETER_TYPES else step
        for step in template
    ]
    if query:
        conditions = [step["参数值"] for step in steps if step.get("参数类型") in {"输入框", "日期"}]
        if not any(isinstance(value, str) and value.strip() for value in conditions):
            raise ValueError("至少提供一个查询条件")
        dates = [step["参数值"] for step in steps if step.get("参数类型") == "日期"]
        if any(dates):
            if not all(is_query_date(value) and value for value in dates):
                raise ValueError("请同时提供有效的开始和结束日期，格式 YYYY-MM-DD")
            if dates != sorted(dates):
                raise ValueError("开始日期不能晚于结束日期")
    return steps


def is_query_date(value):
    if value == "":
        return True
    try:
        return date.fromisoformat(value).isoformat() == value
    except (TypeError, ValueError):
        return False


def require_date_bounds(steps):
    dates = [step["参数值"] for step in steps if step.get("参数类型") == "日期"]
    if len(dates) != 2 or not all(value and is_query_date(value) for value in dates) or dates[0] >= dates[1]:
        raise ValueError("必须提供有效的开始日期和结束日期，且结束日期晚于开始日期")


def prepare(steps, controls, handlers):
    if not isinstance(steps, list) or not steps:
        raise ValueError("用例必须是非空 JSON 数组")
    plan = []
    for index, step in enumerate(steps, 1):
        if not isinstance(step, dict):
            raise ValueError(f"第 {index} 步必须是 JSON 对象")
        for fields in (("按钮类型", "按钮名称", "操作"), ("参数类型", "参数名称", "参数值")):
            if step.keys() == set(fields):
                kind, name, value = (step[field] for field in fields)
                break
        else:
            raise ValueError(f"第 {index} 步的字段与按钮或参数格式不符")
        if not isinstance(kind, str) or not isinstance(name, str) or (kind, name) not in controls:
            raise ValueError(f"第 {index} 步未映射控件 {kind!r}/{name!r}")
        if kind not in handlers:
            raise ValueError(f"第 {index} 步未注册控件类型 {kind!r}")
        expected_field, validate, execute = handlers[kind]
        if fields[-1] != expected_field or not validate(value):
            raise ValueError(f"第 {index} 步的{fields[-1]}无效")
        plan.append((name, execute, controls[kind, name], value))
    return plan


def run(plan, before, after, report=print):
    for index, (name, execute, selector, value) in enumerate(plan, 1):
        try:
            before()
            execute(selector, value)
            after()
        except Exception as error:
            raise RuntimeError(f"第 {index} 步「{name}」失败：{error}") from error
        report(f"[OK] 第 {index} 步 {name}")


def read_map(path):
    return parse_map(json.loads(path.read_text(encoding="utf-8-sig")))


def parse_map(raw):
    if not isinstance(raw, dict) or not raw:
        raise ValueError("控件映射必须是非空 JSON 对象")
    controls = {}
    for kind, names in raw.items():
        if not isinstance(names, dict) or not names:
            raise ValueError(f"类型 {kind!r} 必须包含控件名称")
        for name, selector in names.items():
            if isinstance(selector, dict) and selector.keys() == {"slot", "count"}:
                slot, count = selector["slot"], selector["count"]
                if (kind != "元对象按钮" or type(slot) is not int or type(count) is not int
                        or not 1 <= slot <= count):
                    raise ValueError(f"控件 {name!r} 的工具栏位置无效")
                controls[kind, name] = selector
                continue
            if (not isinstance(selector, dict) or not selector
                    or selector.keys() - {"name", "id", "type", "below", "feedback"}
                    or any(not isinstance(value, str) or not value for value in selector.values())):
                raise ValueError(f"控件 {name!r} 的定位必须包含有效的 name、id 或 type")
            if "feedback" in selector and kind != "元对象按钮":
                raise ValueError(f"控件 {name!r} 的反馈文本仅适用于元对象按钮")
            if not (selector.keys() & {"name", "id", "below"}):
                raise ValueError(f"控件 {name!r} 的定位需要 name、id 或 below")
            controls[kind, name] = selector
    return controls
