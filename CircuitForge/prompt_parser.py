"""Zero-dependency offline natural-language parser for CircuitForge MCP tools.

Provides deterministic Chinese prompt parsing and multi-turn clarification without
any external WebSocket server, GUI workbench, or third-party packages.
"""
from __future__ import annotations

import json
import re
from copy import deepcopy
from functools import lru_cache

import sandbox


def intent(text: str) -> tuple[str | None, str | None]:
    # 最后的明确指令优先，允许在补充内容里修正选项。
    def last(pairs: dict[str, str]) -> str | None:
        found = [
            (m.start(), key)
            for key, pattern in pairs.items()
            for m in re.finditer(pattern, text)
        ]
        return max(found)[1] if found else None

    trigger = last({
        "body": r"(?:弹体|子弹|弹丸)(?:之间|互相|彼此|实体)?(?:碰撞|相碰|相撞|接触)",
        "touch": r"弹体触尾|(?:弹体|子弹|弹丸)(?:碰到|碰撞|触碰|击中|撞上|接触).{0,9}拖尾",
        "cross": r"(?:拖尾|光幕)(?:之间|互相|彼此|发生|相互)?(?:交叉|相交|交叠|重叠|碰撞)",
    })
    scope = last({
        "world": "世界|全局|全场",
        "gun": "同枪|同一把枪|枪械级|仅限枪械",
        "module": "同模块|同一模块|同一芯片|模块级",
        "pair": "指定弹对|同次齐射|同一对|配对弹",
    })
    return trigger, scope


def ask_first(text: str) -> dict | None:
    if re.search("融合|合体|合并成紫|红蓝合", text):
        trigger, scope = intent(text)
        if not trigger:
            return {
                "question": "红蓝弹满足什么条件时融合？",
                "choices": [
                    "弹体相撞 · 两颗子弹直接碰到",
                    "拖尾交叉 · 两条光幕的轨迹相交",
                    "弹体触尾 · 子弹碰到另一颗的光幕",
                ],
            }
        if not scope:
            return {
                "question": "融合规则对哪些弹丸生效？可在下方另填「指定弹对」。",
                "choices": [
                    "同模块 · 来自同一份试制配方",
                    "同枪 · 由同一把枪发射",
                    "世界 · 场内任意红蓝弹",
                ],
            }
    elif re.search("光幕|拖尾", text) and not re.search("红|蓝|紫", text):
        return {
            "question": "需要哪种光幕？也可以输入紫色。",
            "choices": [
                "红色光幕 · 单发",
                "蓝色光幕 · 单发",
                "红蓝双发 · 每次射出一对",
            ],
        }
    elif re.search("更强|强一点|增强|提高伤害|增加伤害", text) and not re.search("分裂|重弹|索敌|爆炸|加速", text):
        return {
            "question": "想优先加强哪种表现？",
            "choices": [
                "重弹 · 提升单发伤害，缩短射程",
                "爆炸 · 命中时波及周围的目标",
                "分裂5发，60度，每发30%，索敌",
            ],
        }
    return None


@lru_cache(maxsize=1)
def _prototypes() -> dict:
    """Read only the JSON object literal shared with the offline game. No GDScript execution."""
    source = (sandbox.CHARA_DIR / "scripts" / "nl_forge.gd").read_text(encoding="utf-8")
    _, _, data = source.partition("const CUSTOM_SHAPES :=")
    return json.JSONDecoder().raw_decode(data.lstrip())[0]


_BUILTINS = {
    "petal": "樱花瓣|樱花|落樱|桃花瓣?|梅花瓣?|花瓣", "sword": "飞剑|光剑|长剑|古剑|剑形",
    "crescent": "月牙剑气|月牙|弯月|剑气", "blade": "利刃|飞刀|匕首|苦无", "crystal": "水晶|冰晶|棱晶|晶体",
    "ring": "光轮|光环|月轮", "butterfly": "蝴蝶|蝶翼|彩蝶", "note": "八分音符|音符|乐符",
    "shuriken": "手里剑|十字镖|飞镖", "trident": "三叉戟|海神戟|长戟",
}
_PALETTES = {
    "gold": "暖金|金色|金光", "ice": "冰蓝|霜蓝|天蓝", "sakura": "樱粉|桃粉|粉红",
    "amethyst": "星紫|紫晶", "jade": "青玉|翠玉", "mint": "翠青|薄荷绿",
    "ink": "水墨|墨色", "pearl": "银白|月白", "solar": "琥珀|橙金", "azure": "深蓝|湛蓝",
}
_ZONES = {
    "ice": ("寒冰|冰霜|冰道|结冰", "slow"), "void": ("引力黑洞|黑洞|牵引|引力场|虚空引力", "pull"),
    "fire": ("火焰|炽炎", "dot"), "poison": ("毒雾|毒气|剧毒(?=路径|池|区域)", "dot"),
    "volt": ("雷池|雷电(?!弹)|闪电(?=路径|轨迹|场域|池)", "shock"),
}
_MOTIONS = {"boomerang": "回旋飞镖|回旋折返|回旋", "wave": "蛇形波浪|蛇形|波浪", "spiral": "螺旋展开|螺旋"}
_STATUSES = {"chill": "寒缓", "burn": "点燃|灼伤|命中(?:附加)?燃烧|附加燃烧", "poison": "中毒|剧毒",
             "vuln": "破甲(?:易伤)?|易伤", "confuse": "混乱", "leech": "微量汲取|汲取|吸血"}
_UTILITIES = {"turret": "(?:召唤|部署)?(?:迷你)?浮游炮", "convert_shots": "(?:转化|转换|反制)(?:敌方弹幕|敌弹)"}


def _choices(options: dict) -> str:
    return "|".join(f"(?P<{key}>{pattern})" for key, pattern in options.items())


def _events(words: str, steps: list) -> str:
    zones = _choices({"zone_" + key: value[0] for key, value in _ZONES.items()})
    pattern = (rf"(?:(?:沿途|沿路|飞行中|命中点?|终点|末端)?(?:留下|生成|形成|释放)?"
               rf"(?:{zones})(?:路径|轨迹|场域|区域|池|带)?)|{_choices(_MOTIONS)}|"
               rf"{_choices(_STATUSES)}|{_choices(_UTILITIES)}")
    markers = list(re.finditer(pattern, words))
    last_end = 0
    previous = None
    for i, match in enumerate(markers):
        key, token = match.lastgroup, match[0]
        args = words[match.end():markers[i + 1].start() if i + 1 < len(markers) else len(words)]

        def param(label, default, lo, hi):
            found = re.search(label + r"\s*(\d+(?:\.\d+)?)", args)
            return max(lo, min(hi, float(found[1]))) if found else default

        if key.startswith("zone_"):
            key = key[5:]
            if token.startswith(("终点", "末端")):
                trigger = "end"
            elif "命中" not in token and re.search("路径|轨迹|沿途|沿路|飞行|冰道|留下", token):
                trigger = "trail"
            elif previous and words[last_end:match.start()].strip() in ("和", "与", "及", "、") and "命中" not in token:
                trigger = previous
            else:
                trigger = "hit"
            radius = param("半径", 34 if trigger == "trail" else 60, 20, 88)
            seconds = param("持续", 2, 0.8, 3.5)
            steps.append(dict(op="zone", trigger=trigger, element=key, effect=_ZONES[key][1],
                              radius=min(88, radius * 1.35) if "范围大一点" in words else radius,
                              seconds=min(3.5, seconds + 1) if "持久一点" in words else seconds,
                              power=param(r"(?:减速|强度|威力)(?=\s*\d+(?:\.\d+)?[%％])", 40, 10, 55) / 100))
        elif key in _MOTIONS:
            steps.append(dict(op="motion", style=key, amp=param("振幅", 24, 12, 72), freq=param("频率", 2, 1, 6)))
        elif key in _UTILITIES:
            steps.append(dict(op="utility", kind=key, seconds=param("持续", 3, 1.5, 4.5),
                              power=param(r"威力(?=\s*\d+[%％])", 35, 20, 60) / 100))
        else:
            steps.append(dict(op="status", kind=key, seconds=param("持续", 2, 1, 4),
                              strength=param("强度", 30, 10, 50) / 100))
        last_end, previous = match.end(), steps[-1].get("trigger")
    return re.sub(pattern, " ", words).replace("范围大一点", "")


def _visuals(words: str, steps: list) -> str:
    recipes = _prototypes()
    shapes = {**_BUILTINS, **{key: item["aliases"] for key, item in recipes.items()}}
    ids = [m.lastgroup for m in re.finditer(_choices(shapes), words)]
    colors = [m.lastgroup for m in re.finditer(_choices(_PALETTES), words)]
    scale = next((size for pattern, size in (("超大|巨无霸", 1.55), ("大一点|巨大|巨型|大号|大(?=子弹|弹丸)", 1.4),
                                            ("小巧|迷你", 0.8)) if re.search(pattern, words)), None)
    if not ids and (scale or colors):
        ids = ["crystal"]
    for i, key in enumerate(ids):
        recipe = recipes.get(key, {})
        default = {"sword": "jade", "petal": "sakura", "ring": "gold", "butterfly": "amethyst"}.get(key, "ice")
        color = colors[min(i, len(colors)-1)] if colors else recipe.get("palette", default)
        vis = dict(op="visual", shape="custom" if recipe else key, accent="none", palette=color,
                   trail_fx="sparks", scale=scale or 1.0, spin=3.0 if key == "gear" else 0.0)
        if recipe:
            vis.update(label=recipe["label"], primitives=deepcopy(recipe["primitives"]))
        steps.append(vis)
    return re.sub(_choices(shapes), " ", words)


def local(prompt: str) -> dict:
    """Restricted deterministic grammar for offline DSL synthesis."""
    steps = []
    if re.search("吸引|穿墙|附着|追踪玩家|召唤(?!(?:迷你)?浮游炮)|传导|永久|秒杀", prompt):
        raise ValueError("该效果没有对应指令，试试分裂、偏折、变速、索敌或爆炸。")
    name = re.search(r"[「『“](.{1,5}?)[」』”]", prompt)
    if name:
        prompt = prompt[:name.start()] + prompt[name.end():]
    power = re.search(r"(\d+)\s*(?:[wW]|点电力|瓦)", prompt)
    words = re.sub(
        r"[一二两三四五六七八九](?=[发枚颗个次倍度秒])",
        lambda m: str("一二三四五六七八九".index(m[0].replace("两", "二")) + 1),
        prompt,
    )
    words = _events(words, steps)
    words = _visuals(words, steps)
    fusion = bool(re.search("融合|合体|合并成紫|红蓝合", words))
    mult = re.search(r"(威能|威力|伤害)(?:倍率)?(?:为|改成|改为)?\s*(\d+(?:\.\d+)?)\s*[倍xX×]", words)
    if mult and not (fusion and mult[1] == "伤害"):
        steps.append(dict(op="damage", mult=round(min(3.0, max(0.5, float(mult[2]))), 2)))
    else:
        for phrase, value in (("超高伤|毁天灭地|极致伤害", 2.2), ("高伤|很痛|强力|伤害猛一点", 1.6), ("轻伤|省电一点", 0.75)):
            if re.search(phrase, words):
                steps.append(dict(op="damage", mult=value))
                break
    if re.search(r"星形|星型|五角星|星星弹|星状", words):
        steps.append({"op": "star"})
    cost = re.search(r"(?:消耗|耗弹|扣除|扣|消耗弹药|耗费)\s*(\d+)\s*(?:发|枚|颗)?", words)
    if cost:
        steps.append(dict(op="ammo", cost=int(cost[1])))
    if re.search("环绕|星环|圆环|公转|小星星.*旋转|旋转.*小星星", words, re.S):
        def measure(pattern: str, default, convert=int):
            match = re.search(pattern, words)
            return convert(match[1]) if match else default

        count = measure(r"(\d+)\s*[枚个颗发]\s*(?:小?星|环绕|子弹)", 5)
        radius = measure(r"半径\s*(?:为|是|设为)?\s*(\d+)", 52)
        rpm = measure(r"(?:转速(?:为)?|每分钟)\s*(\d+)", 45 if "慢" in words else 90)
        seconds = measure(r"持续\s*(\d+(?:\.\d+)?)\s*秒", 1.2, float)
        ratio = measure(r"(?:伤害|每颗)\s*(?:为)?\s*(\d+)\s*[%％]", 30) / 100
        steps.append(dict(op="orbit", count=count, radius=radius, rpm=rpm, seconds=seconds, ratio=ratio))
    if fusion:
        trigger, scope = intent(prompt)
        if not trigger or not scope:
            raise ValueError("需要明确触发方式和适用范围。")

        def scale(key: str, default: float) -> float:
            matches = re.findall(key + r"(?:为|改成|改为|乘|变为|提高到|变成)?\s*(\d+(?:\.\d+)?)\s*[倍xX×]?", prompt)
            return float(matches[-1]) if matches else default

        gain = scale(r"(?:伤害倍率|伤害)", 1.5)
        distance = scale(r"(?:射程倍率|最大距离|射程)", 3)
        steps.extend([
            dict(op="trail", tone="dual"),
            dict(op="fusion", contact=trigger, scope=scope, gain=gain, range_scale=distance),
        ])
    elif re.search("光幕|拖尾|红蓝双发", prompt):
        tone = "dual" if "红" in prompt and "蓝" in prompt else ("blue" if "蓝" in prompt else ("purple" if "紫" in prompt else "red"))
        steps.append({"op": "trail", "tone": tone})
    words = re.sub(r"减速\s*\d+(?:\.\d+)?[%％]", "", words)
    for m in re.finditer(r"分裂|环爆|弹射|反弹|穿透|穿刺|偏折|加速|减速|索敌|追踪|重弹|爆炸|等待", words):
        op = m[0]
        tail = words[m.end():]
        if op == "分裂":
            n = re.match(r"(?:成|为)?\s*(\d+)", tail)
            angle = re.search(r"(\d+)\s*[度°]", re.split("偏折|分裂", tail)[0])
            ratio = re.search(r"(\d+)\s*[%％]", tail.split("分裂")[0])
            steps.append(dict(
                op="split",
                count=int(n[1]) if n else 3,
                angle=int(angle[1]) if angle else 45,
                ratio=int(ratio[1]) / 100 if ratio else 0.4,
            ))
        elif op in ("弹射", "反弹", "穿透", "穿刺", "环爆"):
            count = re.match(r"\s*(\d+)", tail)
            if op == "环爆":
                steps.append(dict(op="nova", count=max(2, min(9, int(count[1]))) if count else 5, ratio=0.36))
            else:
                steps.append(dict(op="bounce" if op in ("弹射", "反弹") else "pierce",
                                  count=max(1, min(4, int(count[1]))) if count else 1))
        elif op == "偏折":
            deg = re.match(r"\s*(-?\d+)", tail)
            steps.append(dict(op="turn", degrees=int(deg[1]) if deg else 20))
        elif op in ("加速", "减速"):
            factor = re.match(r"\s*(\d+(?:\.\d+)?)\s*倍", tail)
            steps.append(dict(op="speed", factor=float(factor[1]) if factor else (1.5 if op == "加速" else 0.7)))
        else:
            steps.append({"op": {"爆炸": "blast", "索敌": "seek", "追踪": "seek", "等待": "wait", "重弹": "heavy"}[op]})
    if not steps:
        raise ValueError("未识别动作。试试「星雨」分裂5发，60度，每发30%，索敌，4W")
    spec = dict(
        name=name[1] if name else "红蓝融合" if fusion else ("星环" if any(s["op"] == "orbit" for s in steps) else "新芯片"),
        watts=int(power[1]) if power else (6 if fusion else 4),
        steps=steps,
    )
    sandbox.precheck_spec(spec)
    return spec
