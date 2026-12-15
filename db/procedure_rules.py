"""Static checks for OrBit procedure deployment scripts."""

from dataclasses import dataclass
import re


IDENTIFIER = r'(?:\[(?:[^\]\r\n]|\]\])+\]|"(?:[^"\r\n]|"")+"|[\w#][\w$#@]*)'
NAME = rf"(?:(?P<schema>{IDENTIFIER})\s*\.\s*)?(?P<name>{IDENTIFIER})"
DEFINITION = re.compile(rf"\b(?P<verb>CREATE\s+OR\s+ALTER|CREATE|ALTER)\s+PROC(?:EDURE)?\s+{NAME}", re.I)
DROP = re.compile(r"\bDROP\s+PROC(?:EDURE)?\b", re.I)
TRANSACTION = re.compile(
    r"(?<![@\w])(?:BEGIN\s+(?:DISTRIBUTED\s+)?TRAN(?:SACTION)?|SAVE\s+TRAN(?:SACTION)?|"
    r"COMMIT(?!\s*=)|ROLLBACK(?!\s*=))\b", re.I,
)
MARKER = re.compile(
    r"--[^\r\n]*|/\*|'(?:''|[^'])*'|\[(?:\]\]|[^\]])*\]|"
    r'"(?:""|[^"])*"'
)
COMMENT_MARKER = re.compile(r"/\*|\*/")
BATCH_SEPARATOR = re.compile(r"(?im)^[ \t]*GO[ \t]*(?=\r?$)")
RETURN_MESSAGE = re.compile(r"\b(?:SET|SELECT)\s+@I_ReturnMessage\s*=", re.I)
DYNAMIC_EXEC = re.compile(r"\bEXEC(?:UTE)?\s*(?:\(|(?:sys\s*\.\s*)?sp_executesql\b)", re.I)
STUB = re.compile(
    r"\s*IF\s+OBJECT_ID\s*\(\s*N?'(?P<object>[^']+)'\s*,\s*N?'P'\s*\)"
    r"\s+IS\s+NULL\s+EXEC(?:UTE)?\s*\(\s*N?'(?P<body>(?:''|[^'])*)'\s*\)\s*;?\s*",
    re.I,
)
STUB_BODY = re.compile(
    rf"\s*CREATE\s+PROC(?:EDURE)?\s+{NAME}\s+AS\s+BEGIN\s+SET\s+NOCOUNT\s+ON\s*;"
    rf"\s*SELECT\s+N?''\s+AS\s+{IDENTIFIER}\s*;?\s+END\s*;?\s*",
    re.I,
)


@dataclass(frozen=True)
class Procedure:
    name: str
    verb: str
    line: int


def sql_views(text: str) -> tuple[str, str, str]:
    """Keep offsets while hiding comments, then strings, then quoted identifiers."""
    visible, identifiers, code = [], [], []
    offset = 0
    while match := MARKER.search(text, offset):
        before = text[offset:match.start()]
        visible.append(before)
        identifiers.append(before)
        code.append(before)
        offset = match.end()
        token = match.group()
        if token == "/*":
            depth = 1
            for marker in COMMENT_MARKER.finditer(text, offset):
                depth += 1 if marker.group() == "/*" else -1
                if not depth:
                    offset = marker.end()
                    break
            else:
                offset = len(text)
            token = text[match.start():offset]
        hidden = re.sub(r"[^\r\n]", " ", token)
        comment = token.startswith(("--", "/*"))
        visible.append(hidden if comment else token)
        identifiers.append(hidden if comment or token.startswith("'") else token)
        code.append(hidden)
    for view in (visible, identifiers, code):
        view.append(text[offset:])
    return "".join(visible), "".join(identifiers), "".join(code)


def procedure_name(match: re.Match) -> str:
    def unquote(value: str) -> str:
        if value.startswith("["):
            return value[1:-1].replace("]]", "]")
        if value.startswith('"'):
            return value[1:-1].replace('""', '"')
        return value

    return f"{unquote(match['schema'] or 'dbo')}.{unquote(match['name'])}".casefold()


def definition_matches(identifiers: str, code: str, start: int = 0, end: int | None = None):
    return (match for match in DEFINITION.finditer(identifiers, start, len(code) if end is None else end)
            if code[match.start()].isalpha())


def definitions(text: str) -> list[Procedure]:
    _, identifiers, code = sql_views(text)
    return [Procedure(procedure_name(match), " ".join(match["verb"].lower().split()),
                      text.count("\n", 0, match.start()) + 1)
            for match in definition_matches(identifiers, code)]


def check_procedures(text: str, path: str, *, required_name: str = "") -> list[Procedure]:
    """Reject violations before execution and return definitions found in the script."""
    visible, identifiers, code = sql_views(text)
    procedures = definitions(text)
    issues = []
    stubs = []

    def report(offset: int, message: str) -> None:
        issues.append(f"{path}:{text.count(chr(10), 0, offset) + 1} {message}")

    start = 0
    ends = [(match.start(), match.end()) for match in BATCH_SEPARATOR.finditer(code)]
    for end, next_start in [*ends, (len(code), len(code))]:
        body = code[start:end]
        if drop := DROP.search(body):
            report(start + drop.start(), "禁止 DROP PROCEDURE；修改现有过程请用 ALTER。")
        match = next(definition_matches(identifiers, code, start, end), None)
        if match:
            name = procedure_name(match)
            procedure_body = code[match.end():end]
            if re.search(r"\bIF\s+(?:NOT\s+EXISTS|EXISTS)\b", code[start:match.start()], re.I):
                report(match.start(), f"{name} 禁止用 IF EXISTS / IF NOT EXISTS 包裹正式定义。")
            if transaction := TRANSACTION.search(procedure_body):
                report(match.end() + transaction.start(), f"{name} 禁止显式事务，事务由调用方管理。")
            if not re.search(r"\bBEGIN\s+TRY\b.*\bEND\s+TRY\s*;?\s*BEGIN\s+CATCH\b.*\bEND\s+CATCH\b",
                             procedure_body, re.I | re.S):
                report(match.start(), f"{name} 必须有完整的 TRY/CATCH。")
            if not all(re.search(rf"\bRETURN\s*\(?\s*{value}(?![\w.])", procedure_body, re.I)
                       for value in ("0", r"-\s*1")):
                report(match.start(), f"{name} 必须有成功 RETURN 0 和失败 RETURN -1。")
            assignments = RETURN_MESSAGE.finditer(code, match.end(), end)
            if not any(re.match(r"\s*N?'ServerMessage:", visible[assignment.end():], re.I)
                       for assignment in assignments):
                report(match.start(), f"{name} 必须设置带 ServerMessage: 前缀的 @I_ReturnMessage。")
        batch = visible[start:end]
        dynamic_definitions = [
            (call.start(), literal[1].replace("''", "'"))
            for call in DYNAMIC_EXEC.finditer(code, start, end)
            if (literal := re.match(r"\s*N?'((?:''|[^'])*)'", visible[call.end():end], re.I))
        ]
        dynamic_ddl = next((offset for offset, sql in dynamic_definitions if DEFINITION.search(sql) or DROP.search(sql)), None)
        if dynamic_ddl is not None:
            stub = STUB.fullmatch(batch)
            stub_body = STUB_BODY.fullmatch(stub["body"].replace("''", "'")) if stub else None
            if stub_body and procedure_name(stub_body) == stub["object"].casefold():
                stubs.append((start, procedure_name(stub_body)))
            else:
                report(dynamic_ddl, "过程定义请使用普通 CREATE/ALTER；动态 SQL 只允许规范中的条件空壳。")
        start = next_start

    for offset, name in stubs:
        if not any(item.name == name and item.verb == "alter" and item.line > text.count("\n", 0, offset) + 1
                   for item in procedures):
            report(offset, f"{name} 的空壳后必须有同名 ALTER PROCEDURE。")
    if required_name and (len(procedures) != 1 or procedures[0].name != required_name.casefold() or stubs):
        report(0, f"文件必须只定义目标存储过程 {required_name}。")
    if issues:
        raise ValueError("\n".join(issues))
    return procedures
