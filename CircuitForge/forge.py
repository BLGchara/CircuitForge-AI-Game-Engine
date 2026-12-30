"""Circuit Forge developer launcher. The player project has no link to this process."""
import asyncio
import json
import os
import re
import secrets
import subprocess
import sys
from pathlib import Path
from urllib import request, parse

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "vendor"))
from websockets.asyncio.server import serve

BASE = os.getenv("ANTHROPIC_BASE_URL", "https://api.anthropic.com").rstrip("/")
MODEL = os.getenv("ANTHROPIC_MODEL", "")
KEY = os.getenv("ANTHROPIC_API_KEY", "")
TOKEN = os.getenv("ANTHROPIC_AUTH_TOKEN", "")
ONLINE = bool((TOKEN or KEY) and MODEL and parse.urlsplit(BASE).scheme == "https")
SCHEMA = """为游戏设计弹道芯片。只输出一个 JSON 对象，不要 Markdown。格式
{"name":"星雨","watts":4,"steps":[{"op":"split","count":5,"angle":60,"ratio":0.3},{"op":"seek"}]}
name 中文1至5字，watts 整数1至18，steps 包含 1 至 6 个玩法动作，还可额外附带至多 1 个 visual 弹幕外观动作（总步数 1 至 7，纯外观芯片也可仅含 1 个 visual）。
动作按顺序每0.2秒执行，激光光头沿各段实际速度实时推进触发，分裂支路以1.3倍速射出。只可使用如下20种已注册动作，不得增加字段。
split 必须带 count 整数2至9、angle 总角度1至360度、ratio 每支保留伤害0.05至1，分支乘积不能超过12。
nova 原地环爆，带 count 整数2至9、ratio 0.05至1（与 split/orbit/dual 的分支乘积不超过12，限一次）。
bounce 自制弹射 / pierce 自制穿透，各带 count 整数1至4（各限一次）。
turn 必须带 degrees -180至180，正数顺时针。speed 必须带 factor 0.25至3。
seek 持续索敌，heavy 重弹，wait 空等一步，这三项不带参数。blast 无参数是命中爆炸属性，最多一次，不占时间步。
以下属性实体弹与激光均适用，不占时间步，可独立组合，每种限一次。
star 无参数，主弹为五角星，激光节点为星芒。ammo 带 cost 整数1至8，实体弹为每次耗弹，激光为耗弹倍率。
orbit 在实体弹终结或激光末端/命中点周期生成环绕小星星，必须带 count 整数2至9、radius 半径16至100像素、rpm 转速15至180转/分钟、seconds 持续0.3至2秒、ratio 单颗伤害倍率0.05至1。默认5颗、52像素、90转/分、1.2秒、0.3。与 split/nova 数量乘积不超过12。不要用 split 代替 orbit。
visual 弹幕外观（最多一次，不计入6步玩法上限），带 shape（petal/sword/crescent/blade/crystal/ring/butterfly/note/shuriken/trident）、accent（none/crossguard/halo/aura_arc/core_star/twin_wings）、palette（sakura/jade/ice/gold/amethyst/mint/ink/solar/azure/pearl）、trail_fx（none/petals/sparks/mist/ribbon）、scale（0.75至1.55）、spin（0至8）。
zone 元素场域（限一次）：trigger（trail/hit/end）、element（ice/fire/poison/void/volt）、effect（slow/dot/pull/shock）、radius（20至88）、seconds（0.8至3.5）、power（0.10至0.55）。
status 附加状态（不同 kind 最多3种）：kind（chill/burn/poison/vuln/confuse/leech）、seconds（1.0至4.0）、strength（0.10至0.50）。
motion 特殊轨迹（限一次）：style（boomerang/wave/spiral）、amp（12至72）、freq（1.0至6.0）。
utility 战术装置（限一次）：kind（turret/convert_shots）、seconds（1.5至4.5）、power（0.20至0.60）。
只允许组合上述已注册动作，不能编写脚本、新增动作或类别。
trail 带 tone 为 red、blue、purple、dual 之一。dual 为同时发射红蓝双发/双光束，光幕带穿透与边界反弹。
fusion 要求同时有 trail，默认 dual。contact 是 body 弹体相撞、cross 拖尾交叉、touch 弹体触尾之一。scope 为 world 世界、gun 同枪、module 同模块、pair 同次配对之一。gain 为伤害和的倍率1至3，默认1.5。range_scale 为射程倍率1至5，默认3。融合后变为穿透反弹的紫色弹或紫激光。
若需求有多种关键解释，返回 {"question":"简短具体问题","choices":["具体方案一","具体方案二","可选第三方案"]}，提供2到3个能直接选择的中文方案，各不超过36字。优先遵循用户后续选择和补充，不重复询问已明确部分。
如有试射报告，可按需求修订当前草稿。无法满足时仅返回 {"error":"简短中文原因"}。"""




def intent(text):
    # 最后的明确指令优先，允许在补充框里修正选项。
    def last(pairs):
        found = [(m.start(), key) for key,pattern in pairs.items()
                 for m in re.finditer(pattern, text)]
        return max(found)[1] if found else None
    trigger = last({"body":r"(?:弹体|子弹|弹丸)(?:之间|互相|彼此|实体)?(?:碰撞|相碰|相撞|接触)",
                    "touch":r"弹体触尾|(?:弹体|子弹|弹丸)(?:碰到|碰撞|触碰|击中|撞上|接触).{0,9}拖尾",
                    "cross":r"(?:拖尾|光幕)(?:之间|互相|彼此|发生|相互)?(?:交叉|相交|交叠|重叠|碰撞)"})
    scope = last({"world":"世界|全局|全场","gun":"同枪|同一把枪|枪械级|仅限枪械",
                  "module":"同模块|同一模块|同一芯片|模块级","pair":"指定弹对|同次齐射|同一对|配对弹"})
    return trigger,scope


def ask_first(text):
    if re.search("融合|合体|合并成紫|红蓝合",text):
        trigger, scope = intent(text)
        if not trigger:
            return {"question":"红蓝弹满足什么条件时融合？","choices":[
                "弹体相撞 · 两颗子弹直接碰到", "拖尾交叉 · 两条光幕的轨迹相交",
                "弹体触尾 · 子弹碰到另一颗的光幕"]}
        if not scope:
            return {"question":"融合规则对哪些弹丸生效？可在下方另填「指定弹对」。",
                    "choices":["同模块 · 来自同一份试制配方","同枪 · 由同一把枪发射",
                               "世界 · 场内任意红蓝弹"]}
    elif re.search("光幕|拖尾",text) and not re.search("红|蓝|紫",text):
        return {"question":"需要哪种光幕？也可以输入紫色。","choices":[
            "红色光幕 · 单发","蓝色光幕 · 单发","红蓝双发 · 每次射出一对"]}
    elif re.search("更强|强一点|增强|提高伤害|增加伤害",text) and not re.search("分裂|重弹|索敌|爆炸|加速",text):
        return {"question":"想优先加强哪种表现？","choices":[
            "重弹 · 提升单发伤害，缩短射程","爆炸 · 命中时波及周围的目标","分裂5发，60度，每发30%，索敌"]}
    return None


def local(prompt):
    """Restricted deterministic grammar for offline examples, never a model fallback."""
    steps = []
    if re.search("黑洞|回旋|吸引|穿墙|附着|闪电|雷电|追踪玩家|召唤|传导", prompt):
        raise ValueError("该效果没有对应指令，试试分裂、偏折、变速、索敌或爆炸。")
    name = re.search(r"[「『“](.{1,5}?)[」』”]", prompt)
    power = re.search(r"(\d+)\s*(?:[wW]|点电力|瓦)", prompt)
    words = re.sub(r"[一二两三四五六七八九](?=[发枚颗个])",
                   lambda m: str("一二三四五六七八九".index(m[0].replace("两","二"))+1),prompt)
    if re.search(r"星形|星型|五角星|星星弹|星状", words):
        steps.append({"op":"star"})
    cost = re.search(r"(?:消耗|耗弹|扣除|扣|消耗弹药|耗费)\s*(\d+)\s*(?:发|枚|颗)?",words)
    if cost:
        steps.append(dict(op="ammo",cost=int(cost[1])))
    if re.search("环绕|星环|圆环|公转|小星星.*旋转|旋转.*小星星",words,re.S):
        def measure(pattern,default,convert=int):
            match = re.search(pattern,words)
            return convert(match[1]) if match else default
        count = measure(r"(\d+)\s*[枚个颗发]\s*(?:小?星|环绕|子弹)",5)
        radius = measure(r"半径\s*(?:为|是|设为)?\s*(\d+)",52)
        rpm = measure(r"(?:转速(?:为)?|每分钟)\s*(\d+)",45 if "慢" in words else 90)
        seconds = measure(r"持续\s*(\d+(?:\.\d+)?)\s*秒",1.2,float)
        ratio = measure(r"(?:伤害|每颗)\s*(?:为)?\s*(\d+)\s*[%％]",30)/100
        steps.append(dict(op="orbit",count=count,radius=radius,rpm=rpm,seconds=seconds,ratio=ratio))
    if re.search("融合|合体|合并成紫|红蓝合",prompt):
        trigger, scope = intent(prompt)
        if not trigger or not scope:
            raise ValueError("需要明确触发方式和适用范围。")
        def scale(key, default):
            matches = re.findall(key+r"(?:为|改成|改为|乘|变为|提高到|变成)?\s*(\d+(?:\.\d+)?)\s*[倍xX×]?",prompt)
            return float(matches[-1]) if matches else default
        gain = scale(r"(?:伤害倍率|伤害)",1.5)
        distance = scale(r"(?:射程倍率|最大距离|射程)",3)
        steps.extend([dict(op="trail",tone="dual"),
                      dict(op="fusion",contact=trigger,scope=scope,gain=gain,range_scale=distance)])
        if not re.search("分裂|偏折|加速|减速|索敌|追踪|重弹|爆炸|等待",words):
            return dict(name=name[1] if name else "红蓝融合",watts=int(power[1]) if power else 6,steps=steps)
    elif re.search("光幕|拖尾|红蓝双发",prompt):
        tone = "dual" if "红" in prompt and "蓝" in prompt else ("blue" if "蓝" in prompt else ("purple" if "紫" in prompt else "red"))
        steps.append({"op":"trail","tone":tone})
    for m in re.finditer(r"分裂|偏折|加速|减速|索敌|追踪|重弹|爆炸|等待", prompt):
        op = m[0]
        tail = prompt[m.end():]
        if op == "分裂":
            n = re.match(r"(?:成|为)?\s*(\d+)", tail)
            angle = re.search(r"(\d+)\s*[度°]", re.split("偏折|分裂", tail)[0])
            ratio = re.search(r"(\d+)\s*[%％]", tail.split("分裂")[0])
            steps.append(dict(op="split", count=int(n[1]) if n else 3,
                              angle=int(angle[1]) if angle else 45,
                              ratio=int(ratio[1])/100 if ratio else 0.4))
        elif op == "偏折":
            deg = re.match(r"\s*(-?\d+)", tail)
            steps.append(dict(op="turn", degrees=int(deg[1]) if deg else 20))
        elif op in ("加速", "减速"):
            factor = re.match(r"\s*(\d+(?:\.\d+)?)\s*倍", tail)
            steps.append(dict(op="speed", factor=float(factor[1]) if factor else
                              (1.5 if op=="加速" else 0.7)))
        else:
            steps.append({"op":{"爆炸":"blast","索敌":"seek","追踪":"seek",
                                "等待":"wait","重弹":"heavy"}[op]})
    if not steps:
        raise ValueError("未识别动作。试试「星雨」分裂5发，60度，每发30%，索敌，4W")
    return dict(name=name[1] if name else ("星环" if any(s["op"]=="orbit" for s in steps) else "新芯片"), watts=int(power[1]) if power else 4, steps=steps)


class NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def generate_ai(data):
    if not ONLINE:
        raise ValueError("未配置模型，仍可使用本地规则或编辑 JSON。")
    payload = {"model":MODEL, "max_tokens":650, "system":SCHEMA, "messages":[
        {"role":"user", "content":json.dumps(data, ensure_ascii=False)}]}
    headers = {"Content-Type":"application/json","anthropic-version":"2023-06-01"}
    if TOKEN:
        headers["Authorization"] = "Bearer " + TOKEN
    else:
        headers["x-api-key"] = KEY
    req = request.Request(BASE + "/v1/messages", json.dumps(payload).encode(), headers)
    with request.build_opener(NoRedirect).open(req, timeout=22) as response:
        result = json.loads(response.read(100000))
    text = "".join(block["text"] for block in result["content"] if block.get("type")=="text")
    result = json.loads(text.strip().removeprefix("```json").removesuffix("```"))
    if isinstance(result, dict) and "error" in result:
        raise ValueError(str(result["error"])[:70])
    return result


async def respond(msg):
    ident = msg.get("id")
    try:
        prompt = msg["prompt"].strip()
        if not 1 <= len(prompt) <= 800:
            raise ValueError("请输入 1 至 800 字。")
        followup = msg.get("followup","")
        if not isinstance(followup,str) or len(followup)>1200:
            raise ValueError("补充内容过长，请重新描述。")
        combined = prompt + ("\n" + followup if followup else "")
        question = ask_first(combined)
        if question:
            return json.dumps({"id":ident,**question})
        if msg["mode"]=="local":
            spec = local(combined)
        elif msg["mode"]=="ai":
            data = dict(prompt=combined, draft=msg.get("draft"), report=msg.get("report"), previous_questions=msg.get("questions",[]))
            spec = await asyncio.wait_for(asyncio.to_thread(generate_ai, data), 26)
        else:
            raise ValueError("未知请求。")
        if isinstance(spec,dict) and "question" in spec:
            items = spec.get("choices")
            if (not isinstance(items,list) or not 2<=len(items)<=3 or
                    not all(isinstance(t,str) and 0<len(t)<=60 for t in items) or
                    len(set(items))!=len(items) or not isinstance(spec["question"],str) or not 1<=len(spec["question"])<=90):
                raise ValueError("模型给出的备选方案格式有误，原草稿已保留。")
            return json.dumps({"id":ident,"question":spec["question"],"choices":items})
        return json.dumps({"id":ident, "spec":spec},allow_nan=False)
    except (json.JSONDecodeError, TypeError, KeyError, AttributeError, RecursionError):
        error = "模型响应格式错误，请检查草稿或重试。"
    except ValueError as exc:
        error = str(exc)[:90]
    except Exception:
        error = "模型连接失败或超时。请检查配置，草稿已保留。"
    return json.dumps({"id":ident,"error":error})


async def main():
    secret = secrets.token_urlsafe(32)
    async def handler(socket):
        try:
            if await asyncio.wait_for(socket.recv(), 4) != secret:
                return
            await socket.send(json.dumps({"ready":True,"ai":ONLINE}))
            async for raw in socket:
                msg = json.loads(raw)
                if isinstance(msg, dict):
                    await socket.send(await respond(msg))
        except Exception:
            return

    async with serve(handler, "127.0.0.1", 0, origins=[None], max_size=16384,
                     compression=None) as server:
        port = server.sockets[0].getsockname()[1]
        game = HERE.parent / "chara"
        engine = HERE.parent / "Godot_v4.8-stable_win64.exe" / "Godot_v4.8-stable_win64.exe"
        env = {k:v for k,v in os.environ.items() if not k.startswith("ANTHROPIC_")}
        env.update(FORGE_PORT=str(port), FORGE_SESSION=secret, FORGE_DIR=HERE.as_posix())
        cmd = [str(engine), "--path", str(game), "--script", str(HERE / "main.gd")]
        if "--capture" in sys.argv:
            cmd += ["--quit-after","150","--","--capture"]
        elif "--check" in sys.argv:
            cmd[0] = str(engine.with_name(engine.stem+"_console.exe"))
            cmd += ["--headless","--quit-after","600","--","--check"]
        proc = await asyncio.create_subprocess_exec(*cmd, env=env)
        return await proc.wait()


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
