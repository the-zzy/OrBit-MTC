"""按模型厂商查额度：MiniMax 查订阅额度，DeepSeek 查余额。

只读 secrets/llm.env 里的 LLM_BASE_URL / LLM_API_KEY，不打印 key，不落盘。
配置里可以加 LLM_BILLING_URL 直接指定查询接口（厂商没有公开接口时用）。
"""

from __future__ import annotations

import json
import threading
import urllib.error
import urllib.request
from datetime import datetime
from urllib.parse import urlparse

from agent import codex_rpc, runner

TIMEOUT = 12
# 活跃页面每分钟查询一次，短缓存供多个页面共享。
CACHE_TTL = 55
ERROR_CACHE_TTL = 15
STDERR_MAX = 4000

# 厂商识别 -> 额度种类。subscription 是订阅包剩余，balance 是账户余额。
# MiniMax 是本工作台默认厂商，放在第一个。
PROVIDERS = {
    "minimax": {"kind": "subscription", "label": "MiniMax", "origin": "https://api.minimaxi.com"},
    "deepseek": {"kind": "balance", "label": "DeepSeek", "origin": "https://api.deepseek.com"},
    "anthropic": {"kind": "none", "label": "Anthropic", "origin": ""},
}

_cache: dict = {"at": 0.0, "value": None}
_gpt_cache: dict = {"at": 0.0, "value": None}
_gpt_lock = threading.Lock()


def _codex_limits(cli: str) -> dict:
    with codex_rpc.connection(cli, runner.ROOT, TIMEOUT) as (request, _):
        return request("account/rateLimits/read")


def _gpt_windows(data: dict) -> list[dict]:
    limits = data.get("rateLimits") or {}
    items = []
    for key, fallback in (("primary", "主要窗口"), ("secondary", "次要窗口")):
        window = limits.get(key) or {}
        used = window.get("usedPercent")
        if type(used) is not int:
            continue
        duration = window.get("windowDurationMins")
        label = {300: "5 小时窗口", 10080: "7 天窗口"}.get(
            duration, f"{duration} 分钟窗口" if duration else fallback,
        )
        items.append({"label": label, "value": f"剩 {max(0, min(100, 100 - used))}%"})
    return items


def gpt_status(force: bool = False) -> dict:
    with _gpt_lock:
        now = datetime.now().timestamp()
        cached = _gpt_cache["value"]
        if (not force and cached is not None
                and now - _gpt_cache["at"] < (CACHE_TTL if cached["ok"] else ERROR_CACHE_TTL)):
            return cached
        result = {"label": "GPT", "ok": False, "items": [], "headline": "", "error": "",
                  "fetchedAt": datetime.now().astimezone().isoformat(timespec="seconds")}
        try:
            cli = runner._codex_path()
            if not cli:
                raise RuntimeError("未安装 Codex CLI")
            items = _gpt_windows(_codex_limits(cli))
            if not items:
                raise RuntimeError("Codex 未返回可用的订阅额度，请检查服务端登录方式")
            result.update(ok=True, items=items,
                          headline="GPT " + "，".join(f"{item['label']}{item['value']}" for item in items))
        except RuntimeError as error:
            result["error"] = str(error)
        except (OSError, ValueError):
            result["error"] = "暂时无法读取 Codex 额度"
        _gpt_cache.update(at=now, value=result)
        return result


def detect_provider(base_url: str) -> str:
    """按 base URL 的主机名认厂商。认不出就说认不出，不猜。"""
    host = (urlparse(str(base_url or "")).netloc or "").lower()
    if not host:
        return "unknown"
    if "minimax" in host:
        return "minimax"
    if "deepseek" in host:
        return "deepseek"
    if "anthropic" in host:
        return "anthropic"
    return "unknown"


def origin_of(base_url: str, fallback: str) -> str:
    """从 base URL 取协议+主机，保留厂商自己的域名（国内站和国际站接口不同）。"""
    parsed = urlparse(str(base_url or ""))
    if parsed.scheme and parsed.netloc:
        return f"{parsed.scheme}://{parsed.netloc}"
    return fallback


def query_url(provider: str, base_url: str, override: str = "") -> str:
    """各家查额度的接口地址。"""
    override = str(override or "").strip()
    if override:
        return override
    if provider == "minimax":
        return f"{origin_of(base_url, PROVIDERS['minimax']['origin'])}/v1/token_plan/remains"
    if provider == "deepseek":
        return f"{origin_of(base_url, PROVIDERS['deepseek']['origin'])}/user/balance"
    return ""


def _walk_numbers(payload: object, prefix: str = "") -> dict:
    """把返回里的额度数字挑出来。厂商没公开字段说明，按 key 名兜底。"""
    found: dict = {}
    if isinstance(payload, dict):
        for key, value in payload.items():
            name = f"{prefix}.{key}" if prefix else str(key)
            low = str(key).lower()
            if isinstance(value, (int, float)) and not isinstance(value, bool):
                if any(word in low for word in ("remain", "quota", "used", "usage", "total", "limit", "balance", "count", "token")):
                    found[name] = value
            elif isinstance(value, (dict, list)):
                found.update(_walk_numbers(value, name))
    elif isinstance(payload, list):
        for index, item in enumerate(payload):
            found.update(_walk_numbers(item, f"{prefix}[{index}]"))
    return found


def _human_ms(value) -> str:
    """毫秒数说成人话：还有多久重置。"""
    try:
        ms = float(value)
    except (TypeError, ValueError):
        return ""
    if ms <= 0:
        return ""
    hours = ms / 3_600_000
    if hours >= 48:
        return f"约 {hours / 24:.1f} 天后重置"
    return f"约 {hours:.1f} 小时后重置"


def _normalize_minimax(payload: dict) -> dict:
    """解析 token_plan/remains。

    已知结构：model_remains[] 里是 5 小时窗口和本周窗口的剩余百分比与重置时间。
    结构变了就退回按 key 名抓数字，别硬套。
    """
    base = payload.get("base_resp") if isinstance(payload.get("base_resp"), dict) else {}
    status = base.get("status_code")
    status_msg = str(base.get("status_msg") or "")
    if status not in (0, None) and status_msg:
        raise RuntimeError(f"MiniMax 返回 {status}：{status_msg}")

    entries = payload.get("model_remains")
    if isinstance(entries, list) and entries:
        items: list[dict] = []
        numbers: dict = {}
        percents: list[str] = []
        for entry in entries:
            if not isinstance(entry, dict):
                continue
            name = str(entry.get("model_name") or "general")
            interval = entry.get("current_interval_remaining_percent")
            weekly = entry.get("current_weekly_remaining_percent")
            if interval is not None:
                items.append({"label": f"5 小时窗口剩余（{name}）", "value": f"{interval}%"})
                percents.append(f"5 小时窗口剩 {interval}%")
                numbers[f"model_remains[{name}].current_interval_remaining_percent"] = interval
            if weekly is not None:
                items.append({"label": f"本周窗口剩余（{name}）", "value": f"{weekly}%"})
                percents.append(f"本周剩 {weekly}%")
                numbers[f"model_remains[{name}].current_weekly_remaining_percent"] = weekly
            for key, label in (("remains_time", "5 小时窗口"), ("weekly_remains_time", "本周窗口")):
                human = _human_ms(entry.get(key))
                if human:
                    items.append({"label": f"{label}重置（{name}）", "value": human})
        if items:
            return {"items": items, "numbers": numbers, "headline": "，".join(percents)}

    numbers = _walk_numbers(payload)
    numbers.pop("base_resp.status_code", None)
    items = [{"label": key, "value": str(value)} for key, value in numbers.items()]
    return {"items": items, "numbers": numbers}


def _normalize_deepseek(payload: dict) -> dict:
    infos = payload.get("balance_infos")
    if not isinstance(infos, list) or not infos:
        raise RuntimeError("DeepSeek 没返回余额明细")
    items = []
    total = 0.0
    for info in infos:
        if not isinstance(info, dict):
            continue
        currency = str(info.get("currency") or "")
        for label, key in (("总额", "total_balance"), ("赠送", "granted_balance"), ("充值", "topped_up_balance")):
            value = info.get(key)
            if value in (None, ""):
                continue
            items.append({"label": f"{label}({currency})" if currency else label, "value": str(value)})
            # total_balance 已经包含赠送和充值，余额只按总额算，别重复加。
            if key == "total_balance":
                try:
                    total += float(value)
                except (TypeError, ValueError):
                    pass
    return {"items": items, "balance": total}


def _request_json(url: str, api_key: str) -> dict:
    request = urllib.request.Request(
        url,
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
        method="GET",
    )
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
            body = response.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as error:
        detail = (error.read() or b"").decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"HTTP {error.code}：{detail[:200] or error.reason}") from None
    except urllib.error.URLError as error:
        raise RuntimeError(f"连不上 {urlparse(url).netloc}：{error.reason}") from None
    try:
        payload = json.loads(body)
    except json.JSONDecodeError:
        raise RuntimeError("返回不是 JSON") from None
    if not isinstance(payload, dict):
        raise RuntimeError("返回格式不认识") from None
    return payload


def fetch(force: bool = False) -> dict:
    """查一次额度。结果缓存 60 秒，页面别把厂商接口打爆。"""
    now = datetime.now().timestamp()
    cached = _cache["value"]
    if (not force and cached is not None
            and now - float(_cache["at"]) < (CACHE_TTL if cached["ok"] else ERROR_CACHE_TTL)):
        return _cache["value"]

    config = runner._load_config()
    base_url = str(config.get("LLM_BASE_URL") or "")
    api_key = str(config.get("LLM_API_KEY") or "")
    provider = detect_provider(base_url)
    label = PROVIDERS.get(provider, {}).get("label", provider or "未知")
    kind = PROVIDERS.get(provider, {}).get("kind", "none")
    result = {
        "provider": provider,
        "label": label,
        "kind": kind,
        "ok": False,
        "headline": "",
        "items": [],
        "error": "",
        "fetchedAt": datetime.now().astimezone().isoformat(timespec="seconds"),
        "url": "",
    }

    if not base_url or not api_key:
        result["error"] = "secrets/llm.env 里没有 LLM_BASE_URL 或 LLM_API_KEY"
        _cache["at"], _cache["value"] = now, result
        return result
    if provider == "unknown":
        result["error"] = f"认不出厂商（base URL 是 {urlparse(base_url).netloc}）"
        _cache["at"], _cache["value"] = now, result
        return result
    if kind == "none":
        result["error"] = f"{label} 没有公开的额度查询接口"
        _cache["at"], _cache["value"] = now, result
        return result

    url = query_url(provider, base_url, str(config.get("LLM_BILLING_URL") or ""))
    result["url"] = url
    try:
        payload = _request_json(url, api_key)
        if provider == "minimax":
            normalized = _normalize_minimax(payload)
        else:
            normalized = _normalize_deepseek(payload)
        result["ok"] = True
        result["items"] = normalized.get("items") or []
        result["headline"] = _headline(label, kind, normalized)
    except RuntimeError as error:
        result["error"] = str(error)[:300]

    _cache["at"], _cache["value"] = now, result
    return result


def status(force: bool = False) -> dict:
    """给接口用：查一次额度，60 秒内走缓存。轮询时传 force=True 跳过缓存。"""
    return fetch(force=force)


def _headline(label: str, kind: str, normalized: dict) -> str:
    ready = normalized.get("headline")
    if ready:
        return f"{label} {ready}"
    numbers = normalized.get("numbers") or {}
    if kind == "subscription":
        for key, value in numbers.items():
            if "remain" in key.lower():
                return f"{label} 订阅额度剩余 {value}"
        return f"{label} 订阅额度已读取"
    balance = normalized.get("balance")
    if balance is not None:
        return f"{label} 余额 {balance}"
    items = normalized.get("items") or []
    if items:
        return f"{label} {items[0]['label']} {items[0]['value']}"
    return f"{label} 额度已读取"
