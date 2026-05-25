"""
KimiService — RedPulse AI 内容生成与风险检测服务

优化策略（v2）：
1. 风险检测优先走本地词库，只有模糊 / 无命中且内容较长时才调用 Kimi
2. 内容生成 prompt 精简（system ≤200 tokens，user 尽量简短）
3. 内存缓存：相同 (product_id, tone, length) 的生成结果缓存 5 分钟
4. 降级模板：Kimi 不可用时用结构化本地模板兜底，支持风格参数
"""

import json
import time
import re
from pathlib import Path
from openai import OpenAI
from app.config import settings
from app import schemas

# ---------------------------------------------------------------------------
# 本地词库加载（模块级，只读一次）
# ---------------------------------------------------------------------------
_WORDBANK_PATH = Path(__file__).parent.parent / "data" / "wordbank.json"

def _load_wordbank() -> list[dict]:
    try:
        with open(_WORDBANK_PATH, encoding="utf-8") as f:
            data = json.load(f)
        return data.get("words", [])
    except Exception:
        return []

_WORDBANK: list[dict] = _load_wordbank()

# ---------------------------------------------------------------------------
# 内存缓存（key → {"result": ..., "ts": float}）
# ---------------------------------------------------------------------------
_CACHE: dict[str, dict] = {}
_CACHE_TTL = 300  # 5 分钟

def _cache_get(key: str):
    entry = _CACHE.get(key)
    if entry and (time.time() - entry["ts"]) < _CACHE_TTL:
        return entry["result"]
    return None

def _cache_set(key: str, result):
    _CACHE[key] = {"result": result, "ts": time.time()}

# ---------------------------------------------------------------------------
# 本地风险检测（基于词库精确匹配）
# ---------------------------------------------------------------------------
def _local_risk_check(content: str) -> dict:
    """
    在本地词库中查找违规词。
    返回 {"riskWords": [...], "safetyScore": int, "totalChecked": int}
    """
    found: list[schemas.RiskWord] = []
    lower_content = content.lower()

    for entry in _WORDBANK:
        word = entry["word"]
        # 大小写不敏感搜索
        pos = lower_content.find(word.lower())
        if pos != -1:
            found.append(schemas.RiskWord(
                word=word,
                category=entry["category"],
                position=pos,
            ))

    # 每命中一个词扣 8 分，最低 0
    deduction = min(len(found) * 8, 100)
    score = max(100 - deduction, 0)

    return {
        "riskWords": found,
        "safetyScore": score,
        "totalChecked": len(content),
    }

# ---------------------------------------------------------------------------
# 降级模板（Kimi 不可用时兜底）
# ---------------------------------------------------------------------------
_FALLBACK_TEMPLATES = {
    "种草": (
        "✨ {name} 真的绝了！",
        "最近入手了{name}，用了一段时间来认真测评。\n\n"
        "【产品亮点】\n{points}\n\n"
        "【使用感受】\n质感不错，性价比也高，{audience}可以考虑入手。\n\n"
        "有问题欢迎评论区交流～",
    ),
    "专业测评": (
        "📊 {name} 深度测评报告",
        "这次来聊聊{name}的实际表现。\n\n"
        "【参数概览】\n规格：{spec}\n价格：{price}\n\n"
        "【核心卖点】\n{points}\n\n"
        "【综合评价】\n适合{audience}，理性入手，不盲目追风。",
    ),
    "情感共鸣": (
        "💕 找到了！{name} 就是我一直在找的",
        "你有没有过这种感觉——找了很久，终于遇到对的那个。\n\n"
        "{name} 就给了我这种感觉。\n\n"
        "{points}\n\n"
        "适合{audience}，价格{price}，是我觉得值得的选择。",
    ),
    "生活方式": (
        "🌿 把生活过成理想中的样子 ft. {name}",
        "分享一个最近融入日常的好物——{name}。\n\n"
        "{points}\n\n"
        "生活需要一点小确幸，{audience}们，这个可以有。",
    ),
}

_DEFAULT_HASHTAGS = ["好物推荐", "小红书种草", "真实测评", "好物分享", "生活方式"]

def _fallback_generate(product, tone: str, length: str | None) -> dict:
    template = _FALLBACK_TEMPLATES.get(tone, _FALLBACK_TEMPLATES["种草"])
    title_tpl, body_tpl = template

    points = product.selling_points or "品质优良，值得信赖"
    audience = product.target_audience or "大家"
    spec = product.product_spec or "详见商品页"
    price = product.price_range or "价格合理"

    title = title_tpl.format(name=product.name)
    body = body_tpl.format(
        name=product.name,
        points=points,
        audience=audience,
        spec=spec,
        price=price,
    )

    # 根据长度裁剪 / 补充
    if length == "short" and len(body) > 150:
        body = body[:140] + "……"

    hashtags = [product.name, product.category or "好物推荐", tone] + _DEFAULT_HASHTAGS[:3]

    return {"title": title, "body": body, "hashtags": hashtags[:5]}


# ---------------------------------------------------------------------------
# 主服务类
# ---------------------------------------------------------------------------
class KimiService:
    def __init__(self):
        self.client = OpenAI(
            api_key=settings.KIMI_API_KEY,
            base_url=settings.KIMI_BASE_URL,
        )
        self.model = settings.KIMI_MODEL

    # ------------------------------------------------------------------
    # 内容生成（带缓存 + 精简 prompt）
    # ------------------------------------------------------------------
    def generate_content(
        self,
        product,
        tone: str,
        keywords: list | None,
        length: str | None,
    ) -> dict:
        # 1. 缓存命中
        product_id = getattr(product, "id", None) or product.name
        cache_key = f"gen:{product_id}:{tone}:{length}:{','.join(keywords or [])}"
        cached = _cache_get(cache_key)
        if cached:
            return cached

        # 2. 构造精简 prompt（system + user 分离，总 token ≤ 400）
        length_hint = {"short": "≤150字", "long": "≥500字"}.get(length or "", "200-300字")
        kw_part = f"关键词:{','.join(keywords)}" if keywords else ""

        system_msg = (
            "你是小红书文案专家。输出严格遵守 JSON 格式，不含多余文字。"
            "JSON结构：{\"title\":\"...\",\"body\":\"...\",\"hashtags\":[...]}"
        )
        user_msg = (
            f"产品:{product.name}|风格:{tone}|字数:{length_hint}"
            f"|卖点:{product.selling_points or '优质好物'}"
            f"|受众:{product.target_audience or '年轻女性'}"
            f"|价格:{product.price_range or '未知'}"
        )
        if kw_part:
            user_msg += f"|{kw_part}"
        user_msg += "\n标题≤25字含emoji，hashtags给5个，body末尾不加标签。"

        try:
            response = self.client.chat.completions.create(
                model=self.model,
                messages=[
                    {"role": "system", "content": system_msg},
                    {"role": "user", "content": user_msg},
                ],
                temperature=0.8,
                max_tokens=600,
            )
            text = response.choices[0].message.content.strip()
            start = text.find("{")
            end = text.rfind("}") + 1
            result = json.loads(text[start:end])
            _cache_set(cache_key, result)
            return result
        except Exception:
            fallback = _fallback_generate(product, tone, length)
            # 降级结果也缓存（避免频繁重试）
            _cache_set(cache_key, fallback)
            return fallback

    # ------------------------------------------------------------------
    # 风险检测（本地词库优先，减少 API 调用）
    # ------------------------------------------------------------------
    def risk_check(self, content: str) -> dict:
        # 1. 本地词库快速扫描
        local_result = _local_risk_check(content)

        # 2. 判断是否需要调用 Kimi
        #    条件：本地已命中词 → 直接返回（本地已足够可信）
        #          内容较短（≤80字）→ 直接返回（减少短文本 API 开销）
        #          内容较长 且 本地未命中 → 调用 Kimi 做深度语义分析
        if local_result["riskWords"] or len(content) <= 80:
            return local_result

        # 3. 深度语义检测（仅针对本地未命中的较长内容）
        #    精简 prompt，只让 Kimi 补充本地词库覆盖不到的语义风险
        already_checked = ", ".join(w.word for w in local_result["riskWords"]) or "无"
        system_msg = (
            "你是小红书违规词检测器。输出只含 JSON，不含其他文字。"
            "JSON结构：{\"riskWords\":[{\"word\":\"...\",\"category\":\"...\",\"position\":0}],"
            "\"safetyScore\":100,\"totalChecked\":0}"
        )
        user_msg = (
            f"检测以下文案中的违规内容（绝对化用语/虚假宣传/医疗声明/引流词）。"
            f"已知安全词无需重复。文案：\n{content[:500]}"  # 最多截取500字，节省token
        )

        try:
            response = self.client.chat.completions.create(
                model=self.model,
                messages=[
                    {"role": "system", "content": system_msg},
                    {"role": "user", "content": user_msg},
                ],
                temperature=0.1,
                max_tokens=300,
            )
            text = response.choices[0].message.content.strip()
            start = text.find("{")
            end = text.rfind("}") + 1
            data = json.loads(text[start:end])

            # 合并 Kimi 结果与本地结果
            ai_words = [
                schemas.RiskWord(
                    word=w["word"],
                    category=w["category"],
                    position=w.get("position", 0),
                )
                for w in data.get("riskWords", [])
            ]
            merged_words = local_result["riskWords"] + ai_words
            # 去重（按 word 字段）
            seen = set()
            unique_words = []
            for w in merged_words:
                if w.word not in seen:
                    seen.add(w.word)
                    unique_words.append(w)

            deduction = min(len(unique_words) * 8, 100)
            final_score = max(100 - deduction, 0)

            return {
                "riskWords": unique_words,
                "safetyScore": int(data.get("safetyScore", final_score)),
                "totalChecked": len(content),
            }
        except Exception:
            # Kimi 不可用时直接返回本地结果，不抛错
            return local_result


kimi = KimiService()
