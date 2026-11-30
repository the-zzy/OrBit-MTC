"""按目标库实时计算新 ID，并把模板里的占位符替换掉。

用法：
    .venv/Scripts/python.exe config/gen_config.py <env> <template.sql.tpl> <out.sql>

ID 规则：前缀 + 固定中段 + 3 位 base36 计数器（取该表该前缀现值最大值 +1）。
正式库与测试库的计数器不同，**必须按目标库实时计算**，硬编码会撞到别人的对象。

模板占位符形如 {{MBO_ID}} / {{SMQ_ID1}} / {{SMQ_ID2}}：
    MBO_ID   —— 单个
    SMQ_ID1  —— 同表连续取号，序号从 1 开始
同一张表的多个占位符按序号从小到大依次取号。
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
import pymssql  # noqa: E402

# 占位符前缀 -> (表, ID 列, ID 前缀, 固定中段, 计数器位数)
# 计数器位数：多数表 3 位 base36；SysText 是 4 位（STX + 10000 + 4 位）
REGISTRY = {
    "MBO_ID": ("MobileObject", "MobileObjectId", "MBO", "100000", 3),
    "MBOM_ID": ("MobileObjectMethod", "MobileObjectMethodId", "MBOM", "00000", 3),
    "OMO_ID": ("OrDroid_MobileObject", "OrDroid_MobileObjectId", "OMO", "100000", 3),
    "SPI_ID": ("SysPlugIn", "PluginId", "SPI", "100000", 3),
    "SMU_ID": ("SysMenu", "MenuId", "SMU", "100000", 3),
    "MTD_ID": ("SysMetadata", "MetadataId", "MTD", "100000", 3),
    "MFG_ID": ("SysMetadataFieldGroup", "MetadataFieldGroupId", "MFG", "100000", 3),
    "MDF_ID": ("SysMetadataField", "MetadataFieldId", "MDF", "100000", 3),
    "SMQ_ID": ("SysMetadataQuery", "MetadataQueryId", "SMQ", "100000", 3),
    "SMM_ID": ("SysMetadataMethod", "MetadataMethodId", "SMM", "100000", 3),
    "SPR_ID": ("SysParameter", "ParameterId", "SPR", "100000", 3),
    "STX_ID": ("SysText", "SysTextId", "STX", "10000", 4),
}

DIGITS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"


def read_env(p):
    v = {}
    for line in p.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            k, val = line.split("=", 1)
            v[k.strip()] = val.strip().strip("'").strip('"')
    return v


def b36(s):
    s = s.strip()
    if not s:
        return -1
    try:
        return int(s, 36)
    except ValueError:
        return -1


def b36str(n, width=3):
    out = ""
    while n > 0:
        n, r = divmod(n, 36)
        out = DIGITS[r] + out
    return out.rjust(width, "0")[-width:]


def connect(env):
    cat = read_env(ROOT / "db" / "catalog" / env)
    sec = read_env(ROOT / "secrets" / f"{env}.env")
    return pymssql.connect(
        server=sec.get("DB_HOST") or cat.get("HOST", ""),
        port=int(sec.get("DB_PORT") or "1433"),
        user=sec.get("DB_USER", ""),
        password=sec.get("DB_PASSWORD", ""),
        database=cat.get("DB", ""),
        login_timeout=10,
        timeout=120,
        as_dict=True,
    )


def split_placeholder(name):
    """MBO_ID -> ('MBO_ID', None); SMQ_ID12 -> ('SMQ_ID', 12)"""
    m = re.fullmatch(r"([A-Z]+_ID)(\d*)", name)
    if not m:
        return None, None
    base = m.group(1)
    seq = int(m.group(2)) if m.group(2) else None
    return base, seq


def main():
    env, tpl_path, out_path = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
    tpl = tpl_path.read_text(encoding="utf-8")

    found = re.findall(r"\{\{(\w+)\}\}", tpl)
    if not found:
        raise SystemExit(f"模板里没有占位符: {tpl_path}")

    # 归组：同一张表的占位符按序号排序
    groups = {}
    for name in found:
        base, seq = split_placeholder(name)
        if base not in REGISTRY:
            raise SystemExit(f"未知占位符: {name}")
        groups.setdefault(base, []).append((seq if seq is not None else 1, name))
    for base in groups:
        groups[base] = sorted(set(groups[base]))

    conn = connect(env)
    cur = conn.cursor()

    assigned = {}
    for base, items in groups.items():
        table, col, prefix, mid, width = REGISTRY[base]
        cur.execute(f"SELECT {col} AS Id FROM dbo.{table} WITH (NOLOCK)")
        existing = [r["Id"] for r in cur.fetchall() if r.get("Id")]
        best = -1
        for i in existing:
            if i.startswith(prefix):
                v = b36(i[-width:])
                if v > best:
                    best = v
        seq = best + 1
        used = set(existing)
        for _, name in items:
            new_id = prefix + mid + b36str(seq, width)
            if new_id in used:
                raise SystemExit(f"撞号：{table}.{col} = {new_id}")
            used.add(new_id)
            assigned[name] = new_id
            seq += 1

    for name, val in assigned.items():
        tpl = tpl.replace("{{" + name + "}}", val)

    left = re.findall(r"\{\{(\w+)\}\}", tpl)
    if left:
        raise SystemExit(f"模板占位符未替换: {sorted(set(left))}")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(tpl, encoding="utf-8")
    print(f"生成 {out_path}")
    for name in sorted(assigned, key=lambda n: (split_placeholder(n)[0], split_placeholder(n)[1] or 0)):
        print(f"  {name} = {assigned[name]}")
    conn.close()


if __name__ == "__main__":
    main()
