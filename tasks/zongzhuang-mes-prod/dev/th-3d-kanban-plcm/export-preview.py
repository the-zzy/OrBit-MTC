"""Execute the reviewed SQL file and save its ECharts option as a local preview."""

import html
import json
import runpy
import sys
from pathlib import Path
from time import perf_counter

directory = Path(__file__).resolve().parent
connect = runpy.run_path(str(directory.parents[3] / "scripts/proc_tool.py"))["connect"]
sql_file = Path(sys.argv[1]).resolve()
output_file = Path(sys.argv[2]).resolve()
sql = sql_file.read_text(encoding="utf-8")
with connect("zongzhuang-mes-prod") as connection:
    connection.autocommit(True)
    cursor = connection.cursor()
    started = perf_counter()
    cursor.execute(sql)
    rows = cursor.fetchall()
    duration = (perf_counter() - started) * 1000

if len(rows) != 1 or not isinstance(rows[0].get("value"), str):
    raise SystemExit("Expected exactly one row with an ECharts value string")
option = rows[0]["value"]
if not option.lstrip().startswith("option"):
    raise SystemExit("Unexpected ECharts result")
library = Path("E:/work/th-h-monitor/echarts/lib/echarts-4.9.0.min.js").read_text(encoding="utf-8")
safe_option = json.dumps(option, ensure_ascii=True).replace("<", r"\u003c")
output_file.write_text(
    f"""<!doctype html>
<html lang="zh-CN">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>总装温湿度看板 · 正式库测试</title>
<style>body{{margin:0;background:#0b131d;color:#dbe9f6;font:14px system-ui}}header{{padding:12px 20px}}main{{overflow:auto}}#chart{{width:1920px;height:980px}}</style></head>
<body><header>总装正式库 · {html.escape(sql_file.stem)} · 查询及取回结果 {duration:.0f} ms</header>
<main><div id="chart"></div></main>
<script>{library.replace("</script", "<\\/script")}</script>
<script>
const source = {safe_option};
const option = new Function("var option; " + source + "; return option;")();
echarts.init(document.getElementById("chart")).setOption(option);
</script></body></html>""",
    encoding="utf-8",
)
print(json.dumps({"elapsed_ms": round(duration, 1), "characters": len(option), "html": str(output_file)}))
