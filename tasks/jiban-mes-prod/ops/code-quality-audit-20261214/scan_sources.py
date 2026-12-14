"""Read-only local source inventory. No database or network access.

Run from repository root with .venv/Scripts/python.exe -I -X utf8 <this file>.
Only writes audit artifacts next to this script. Pattern hits are review leads,
not confirmed defects. UTF-8 input/output; CSV uses UTF-8 BOM for Excel.
"""
from pathlib import Path
import collections
import csv
import hashlib
import json
import re
from datetime import datetime, timezone, timedelta

ROOT = Path(__file__).resolve().parents[4]
BASE = ROOT / 'library/jiban'
OUT = Path(__file__).resolve().parent


def walk(value, pointer=''):
    if isinstance(value, dict):
        for key, item in value.items():
            current = pointer + '/' + key
            yield key, item, current
            yield from walk(item, current)
    elif isinstance(value, list):
        for i, item in enumerate(value):
            yield from walk(item, pointer + '/' + str(i))


def masked_sql(text):
    # Preserve positions/newlines; handle nested T-SQL block comments and escaped quotes.
    chars = list(text)
    i = 0
    while i < len(text):
        start = i
        if text.startswith('--', i):
            end = text.find('\n', i)
            i = len(text) if end < 0 else end
        elif text.startswith('/*', i):
            depth = 1
            i += 2
            while i < len(text) and depth:
                if text.startswith('/*', i):
                    depth += 1
                    i += 2
                elif text.startswith('*/', i):
                    depth -= 1
                    i += 2
                else:
                    i += 1
        elif text[i] == "'":
            i += 1
            while i < len(text):
                if text.startswith("''", i):
                    i += 2
                elif text[i] == "'":
                    i += 1
                    break
                else:
                    i += 1
        else:
            i += 1
            continue
        for j in range(start, i):
            if chars[j] not in '\r\n':
                chars[j] = ' '
    return ''.join(chars)


def save_csv(name, rows, fields):
    with (OUT / name).open('w', encoding='utf-8-sig', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)


index = json.loads((BASE / '_procedures/index.json').read_text(encoding='utf-8-sig'))
indexed = {k.casefold(): v for k, v in index['procedures'].items()}
sqls = sorted((BASE / '_procedures').glob('*.sql'))
available = {p.stem.casefold() for p in sqls}
objects = []
references = []
scripts = []
for path in sorted(BASE.glob('*/object.json')):
    obj = json.loads(path.read_text(encoding='utf-8-sig'))
    refs = set()
    for key, value, pointer in walk(obj):
        if key == 'procedures' and isinstance(value, list):
            refs.update(v['name'] for v in value if isinstance(v, dict) and v.get('name'))
        if key in {'sql', 'SQLDoTxn', 'valueListName', 'ValueList', 'LabelFileSP'} and isinstance(value, str):
            if re.fullmatch(r'(?:\[?dbo\]?\.)?\[?[A-Za-z_][A-Za-z_0-9]*\]?', value):
                refs.add(value.removeprefix('dbo.').strip('[]'))
        if key == 'ObjectScript' and isinstance(value, str) and value.strip():
            scripts.append({'command': obj['command'], 'name': obj['name'],
                            'path': path.relative_to(ROOT).as_posix(), 'pointer': pointer,
                            'lines': len(value.splitlines()), 'sha256': hashlib.sha256(value.encode('utf-8')).hexdigest(),
                            'text': value})
    missing = sorted(r for r in refs if r.casefold() not in available)
    objects.append({'command': obj['command'], 'name': obj['name'], 'source': obj.get('source'),
                    'marked_missing': obj.get('missing', False), 'references': len(refs),
                    'available': len(refs) - len(missing), 'missing': len(missing),
                    'missing_names': ';'.join(missing)})
    for ref in sorted(refs):
        references.append({'command': obj['command'], 'name': obj['name'],
                           'procedure': ref, 'available': ref.casefold() in available})

rules = {
    'nolock': r'\bNOLOCK\b', 'cursor': r'\bCURSOR\b', 'while': r'\bWHILE\b',
    'read_uncommitted': r'\bREAD\s+UNCOMMITTED\b',
    'xp_cmdshell': r'\bxp_cmdshell\b',
    'reconfigure': r'\bRECONFIGURE\b',
    'goto': r'\bGOTO\b', 'select_star': r'\bSELECT\s+(?:\w+\.)?\*',
    'dynamic_exec': r'\bEXEC(?:UTE)?\s*(?:\(\s*@|@\w+\s*(?:;|\r?$))',
    'sp_executesql': r'\bsp_executesql\b', 'begin_tran': r'\bBEGIN\s+TRAN(?:SACTION)?\b',
    'begin_catch': r'\bBEGIN\s+CATCH\b', 'xact_abort': r'\bXACT_ABORT\s+ON\b',
    'dml': r'\b(?:UPDATE|DELETE|INSERT|MERGE)\b',
    'null_assignment_or_comparison': r'(?:=|<>|!=)\s*NULL\b',
    'date_column_function': r'\b(?:CONVERT|CAST|DATEDIFF|YEAR|MONTH|DAY)\s*\(',
}
metrics = []
hits = []
for path in sqls:
    raw = path.read_bytes()
    text = raw.decode('utf-8-sig')
    code = masked_sql(text)
    entry = indexed.get(path.stem.casefold(), {})
    actual_hash = hashlib.sha256(raw).hexdigest()
    normalized_hash = hashlib.sha256(text.replace('\r\n', '\n').replace('\r', '\n').encode('utf-8')).hexdigest()
    row = {'procedure': path.stem, 'path': path.relative_to(ROOT).as_posix(),
           'lines': len(text.splitlines()), 'bytes': len(raw),
           'used_by': ';'.join(entry.get('usedBy', [])), 'source': entry.get('source', ''),
           'pulled_at': entry.get('pulledAt', ''), 'sha256': actual_hash,
           'index_sha_match': normalized_hash == entry.get('sha256')}
    for rule, pattern in rules.items():
        found = list(re.finditer(pattern, code, re.I | re.M))
        row[rule] = len(found)
        for match in found:
            hits.append({'procedure': path.stem, 'rule': rule,
                         'line': text.count('\n', 0, match.start()) + 1})
    metrics.append(row)

source_hashes = []
for path in sorted(BASE.rglob('*')):
    if path.is_file():
        raw = path.read_bytes()
        source_hashes.append({'path': path.relative_to(ROOT).as_posix(), 'bytes': len(raw),
                              'sha256': hashlib.sha256(raw).hexdigest()})
save_csv('source-manifest.csv', source_hashes, ['path', 'bytes', 'sha256'])
save_csv('procedure-metrics.csv', metrics, list(metrics[0]))
save_csv('pattern-hits.csv', hits, ['procedure', 'rule', 'line'])
save_csv('function-coverage.csv', objects, list(objects[0]))
save_csv('procedure-references.csv', references, ['command', 'name', 'procedure', 'available'])
save_csv('embedded-script-inventory.csv', [{k: v for k, v in s.items() if k != 'text'} for s in scripts],
         ['command', 'name', 'path', 'pointer', 'lines', 'sha256'])
script_rules = {
    'raw_sql_api': r'GetSqlDataSet\s*\(', 'sleep': r'Thread\.Sleep\s*\(',
    'empty_catch': r'catch\s*(?:\([^)]*\))?\s*\{\s*\}',
    'file_move': r'File\.Move\s*\(', 'serial_callback': r'void\s+RSDataReceived\s*\(',
    'discard_input': r'DiscardInBuffer\s*\(',
}
script_hits = []
for script in scripts:
    for rule, pattern in script_rules.items():
        for match in re.finditer(pattern, script['text']):
            script_hits.append({'command': script['command'], 'pointer': script['pointer'],
                                'rule': rule, 'decoded_line': script['text'].count('\n', 0, match.start()) + 1})
save_csv('embedded-script-hits.csv', script_hits, ['command', 'pointer', 'rule', 'decoded_line'])
standard = json.loads((BASE / 'standard-metadata.json').read_text(encoding='utf-8-sig'))

summary = {
    'scope': 'Local library/jiban snapshot only; no database connection or execution.',
    'scan_time': datetime.now(timezone(timedelta(hours=8))).isoformat(timespec='seconds'),
    'standard_metadata_objects': len(standard['objects']),
    'standard_metadata_pulled_at': standard.get('pulledAt'),
    'function_count': len(objects), 'function_sources': dict(collections.Counter(o['source'] for o in objects)),
    'functions_marked_missing': sum(bool(o['marked_missing']) for o in objects),
    'functions_with_missing_references': sum(o['missing'] > 0 for o in objects),
    'unique_referenced_procedures': len({r['procedure'].casefold() for r in references}),
    'unique_missing_references': len({r['procedure'].casefold() for r in references if not r['available']}),
    'sql_files': len(metrics), 'sql_lines': sum(m['lines'] for m in metrics),
    'sql_bytes': sum(m['bytes'] for m in metrics),
    'scripts': len(scripts), 'script_commands': len({s['command'] for s in scripts}),
    'script_lines': sum(s['lines'] for s in scripts),
    'all_source_files': len(source_hashes),
    'index_hash_mismatch': [m['procedure'] for m in metrics if not m['index_sha_match']],
    'rule_file_counts': {rule: sum(m[rule] > 0 for m in metrics) for rule in rules},
    'over_500_lines': sum(m['lines'] > 500 for m in metrics),
    'over_1000_lines': sum(m['lines'] > 1000 for m in metrics),
    'largest': [{'procedure': m['procedure'], 'lines': m['lines']} for m in sorted(metrics, key=lambda m: m['lines'], reverse=True)[:15]],
}
(OUT / 'scan-summary.json').write_text(json.dumps(summary, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(json.dumps(summary, ensure_ascii=False, indent=2))
