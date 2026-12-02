"""按 DeepSeek-Flash 高峰价折算每一回合的钱。

工作台实际跑的是 MiniMax 订阅，官方 CLI 自带的 costUsd 是按 Anthropic 价目折算的，
对订阅没有意义。这里统一按 DeepSeek-Flash 高峰价折算，给一个跨厂商可比的口径。

价格（每 100 万 token，人民币，官方定价页）：
    缓存命中输入 ¥0.04    缓存未命中输入 ¥2    输出 ¥8
高峰时段为北京时间工作日 09:00-12:00、14:00-18:00，其余为半价。这里固定用高峰价。
来源：https://api-docs.deepseek.com/quick_start/pricing
"""

from __future__ import annotations

MILLION = 1_000_000

BASIS = "DeepSeek-Flash 高峰价"
CURRENCY = "CNY"

PRICE_INPUT_MISS = 2.0
PRICE_INPUT_HIT = 0.04
PRICE_OUTPUT = 8.0

# 官方英文页的美元价，留个对照。
PRICE_USD = {"input_miss": 0.30, "input_hit": 0.006, "output": 1.20}


def _number(usage: dict, key: str) -> float:
    try:
        return float(usage.get(key) or 0)
    except (TypeError, ValueError):
        return 0.0


def estimate(usage: dict | None) -> dict:
    """把一轮的 token 用量折算成钱。

    口径：
      - input_tokens 算缓存未命中输入
      - cache_creation_input_tokens 也按未命中算（写入缓存的钱算在输入上）
      - cache_read_input_tokens 算缓存命中
      - output_tokens 算输出
    """
    usage = usage if isinstance(usage, dict) else {}
    fresh = _number(usage, "input_tokens")
    write = _number(usage, "cache_creation_input_tokens")
    hit = _number(usage, "cache_read_input_tokens")
    out = _number(usage, "output_tokens")
    details = usage.get("output_tokens_details") if isinstance(usage.get("output_tokens_details"), dict) else {}
    thinking = _number(details, "thinking_tokens")

    miss_tokens = fresh + write
    input_cost = miss_tokens / MILLION * PRICE_INPUT_MISS
    hit_cost = hit / MILLION * PRICE_INPUT_HIT
    output_cost = out / MILLION * PRICE_OUTPUT
    total = input_cost + hit_cost + output_cost

    return {
        "basis": BASIS,
        "currency": CURRENCY,
        "total": round(total, 8),
        "inputCost": round(input_cost, 8),
        "cacheCost": round(hit_cost, 8),
        "outputCost": round(output_cost, 8),
        "tokens": {
            "inputMiss": int(miss_tokens),
            "inputHit": int(hit),
            "output": int(out),
            "thinking": int(thinking),
            "total": int(miss_tokens + hit + out),
        },
    }


def format_money(value: float | None) -> str:
    """小数点后按量给位：几分钱以下给 6 位，再多给 4 位。"""
    try:
        amount = float(value or 0)
    except (TypeError, ValueError):
        amount = 0.0
    if amount and amount < 0.01:
        return f"¥{amount:.6f}"
    return f"¥{amount:.4f}"
