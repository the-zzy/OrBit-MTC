"""按目标库实时计算新 ID，并把模板里的占位符替换掉。

用法：
    .venv/Scripts/python.exe config/gen_config.py <env> <tpl1> <out1> [<tpl2> <out2> ...]

ID 规则：前缀 + 固定中段 + 3 位 base36 计数器（取该表该前缀现值最大值 +1）。
正式库与测试库的计数器不同，**必须按目标库实时计算**，硬编码会撞到别人的对象。

⚠️ **一次调用可以带多个模板**：所有模板的占位符**共享同一套计数器**，
   避免两个模板各自算出同一个 ID（例如都从 SPR100000xxx 开始分配，
   结果两边的 SysParameter 主键撞车）。deploy.ps1 一次把所有模板传进来。

模板占位符形如 {{MBO_ID}} / {{SMQ_ID1}} / {{SMQ_ID2}}：
    MBO_ID   —— 单个
    SMQ_ID1  —— 同表连续取号，序号从 1 开始
同一张表的多个占位符按序号从小到大依次取号；跨模板按模板顺序接着往下排。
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
    env = sys.argv[1]
    rest = sys.argv[2:]
    if len(rest) < 2 or len(rest) % 2 != 0:
        raise SystemExit("用法: gen_config.py <env> <tpl1> <out1> [<tpl2> <out2> ...]")

    # 模板按给定顺序处理；占位符按 (模板序号, 占位符序号) 排序
    jobs = []
    for idx in range(0, len(rest), 2):
        tpl_path, out_path = rest[idx], rest[idx + 1]
        tpl = Path(tpl_path).read_text(encoding="utf-8")
        found = re.findall(r"\{\{(\w+)\}\}", tpl)
        if not found:
            raise SystemExit(f"模板里没有占位符: {tpl_path}")
        jobs.append({"idx": idx, "tpl_path": tpl_path, "out_path": out_path, "text": tpl, "found": found})

    # 归组：同一张表的所有占位符（跨模板）按模板顺序 + 序号排序，共用一个计数器
    groups = {}
    for job in jobs:
        for name in job["found"]:
            base, seq = split_placeholder(name)
            if base not in REGISTRY:
                raise SystemExit(f"未知占位符: {name}")
            groups.setdefault(base, []).append((job["idx"], seq if seq is not None else 1, name, job))
    for base in groups:
        uniq = {}
        for job_idx, seq, name, job in groups[base]:
            uniq[(job_idx, seq, name)] = job
        groups[base] = sorted(uniq.items(), key=lambda kv: (kv[0][0], kv[0][1]))

    conn = connect(env)
    cur = conn.cursor()

    assigned = {}   # (job idx, name) -> id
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
        for (_, _, name), job in items:
            new_id = prefix + mid + b36str(seq, width)
            if new_id in used:
                raise SystemExit(f"撞号：{table}.{col} = {new_id}")
            used.add(new_id)
            assigned[(job["idx"], name)] = new_id
            seq += 1

    for job in jobs:
        tpl = job["text"]
        for name in job["found"]:
            val = assigned[(job["idx"], name)]
            tpl = tpl.replace("{{" + name + "}}", val)

        left = re.findall(r"\{\{(\w+)\}\}", tpl)
        if left:
            raise SystemExit(f"模板占位符未替换: {job['tpl_path']} -> {sorted(set(left))}")

        out_path = Path(job["out_path"])
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(tpl, encoding="utf-8")
        print(f"生成 {out_path}")
        for name in sorted(set(job["found"]), key=lambda n: (split_placeholder(n)[0], split_placeholder(n)[1] or 0)):
            print(f"  {name} = {assigned[(job['idx'], name)]}")
    conn.close()


if __name__ == "__main__":
    main()
