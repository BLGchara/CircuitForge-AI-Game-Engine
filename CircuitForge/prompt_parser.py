"""Zero-dependency offline natural-language parser for CircuitForge MCP tools.

Provides deterministic Chinese prompt parsing and multi-turn clarification without
any external WebSocket server, GUI workbench, or third-party packages.
"""
from __future__ import annotations

import re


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


def local(prompt: str) -> dict:
    """Restricted deterministic grammar for offline DSL synthesis."""
    steps = []
    if re.search("黑洞|回旋|吸引|穿墙|附着|闪电|雷电|追踪玩家|召唤|传导", prompt):
        raise ValueError("该效果没有对应指令，试试分裂、偏折、变速、索敌或爆炸。")
    name = re.search(r"[「『“](.{1,5}?)[」』”]", prompt)
    power = re.search(r"(\d+)\s*(?:[wW]|点电力|瓦)", prompt)
    words = re.sub(
        r"[一二两三四五六七八九](?=[发枚颗个])",
        lambda m: str("一二三四五六七八九".index(m[0].replace("两", "二")) + 1),
        prompt,
    )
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
    if re.search("融合|合体|合并成紫|红蓝合", prompt):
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
        if not re.search("分裂|偏折|加速|减速|索敌|追踪|重弹|爆炸|等待", words):
            return dict(name=name[1] if name else "红蓝融合", watts=int(power[1]) if power else 6, steps=steps)
    elif re.search("光幕|拖尾|红蓝双发", prompt):
        tone = "dual" if "红" in prompt and "蓝" in prompt else ("blue" if "蓝" in prompt else ("purple" if "紫" in prompt else "red"))
        steps.append({"op": "trail", "tone": tone})
    for m in re.finditer(r"分裂|偏折|加速|减速|索敌|追踪|重弹|爆炸|等待", prompt):
        op = m[0]
        tail = prompt[m.end():]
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
    return dict(
        name=name[1] if name else ("星环" if any(s["op"] == "orbit" for s in steps) else "新芯片"),
        watts=int(power[1]) if power else 4,
        steps=steps,
    )
