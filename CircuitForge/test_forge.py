import asyncio
import io
import json
import unittest
from unittest.mock import patch
import forge


class BridgeTest(unittest.TestCase):
    def ask(self, mode="local", prompt="「星雨」分裂5发，60度，每发30%，索敌，4W"):
        body = dict(id=11, mode=mode, prompt=prompt, draft={"name":"试制"},
                    report=[{"damage":21.5}])
        return json.loads(asyncio.run(forge.respond(body)))

    def test_offline(self):
        msg = self.ask()
        self.assertEqual(msg["id"],11)
        self.assertEqual(msg["spec"],dict(name="星雨",watts=4,steps=[
            dict(op="split",count=5,angle=60,ratio=0.3), dict(op="seek")]))

    def test_other_presets(self):
        self.assertEqual(self.ask(prompt="偏折-35度，加速1.5倍，索敌，爆炸")["spec"]["steps"][0]["degrees"], -35)
        self.assertEqual(self.ask(prompt="分裂8发，360度，25%，爆炸")["spec"]["steps"][0]["angle"],360)

    def test_star_request(self):
        msg = self.ask(prompt="我想让子弹变成星形状，每次消耗2发弹药，射出后会在消失前（命中后或者时间到头）变成五个小星星弹药，以一个半径为圆环较快的旋转。")
        self.assertEqual(msg["spec"]["steps"], [
            {"op":"star"},{"op":"ammo","cost":2},
            {"op":"orbit","count":5,"radius":52,"rpm":90,"seconds":1.2,"ratio":0.3}])
        custom = self.ask(prompt="星形，每次消耗两发。\n生成七颗小星星，半径68，转速120，环绕持续1.5秒")
        ring = custom["spec"]["steps"][2]
        self.assertEqual((ring["count"],ring["radius"],ring["rpm"],ring["seconds"]),(7,68,120,1.5))

    def test_clarification(self):
        for prompt in ("让子弹强一点", "给我拖尾", "红蓝融合", "两颗子弹相撞后融合"):
            reply = self.ask(prompt=prompt)
            self.assertIn(len(reply["choices"]), (2,3))
            self.assertNotIn("spec",reply)
        reply = self.ask(prompt="红蓝融合，子弹相撞时世界生效，改为弹体触尾 同枪 射程4倍")
        rule = reply["spec"]["steps"][-1]
        self.assertEqual((rule["contact"],rule["scope"],rule["range_scale"]),("touch","gun",4))
        self.assertEqual(self.ask(prompt="给我拖尾，蓝色光幕")["spec"]["steps"][0]["tone"],"blue")

    @patch.object(forge,"generate_ai")
    def test_ai_choices(self, model):
        model.return_value = dict(question="主要用途？",choices=["穿过密集队列","拦截移动目标"])
        self.assertEqual(len(self.ask("ai","生成一个好用的模块")["choices"]),2)
        model.return_value = dict(question="主要用途？",choices=["只有一种"])
        self.assertIn("error",self.ask("ai","生成一个好用的模块"))
        model.reset_mock()
        self.assertEqual(len(self.ask("ai","红蓝融合")["choices"]),3)
        model.assert_not_called()

    def test_reject(self):
        for prompt in ("", "a"*241, "附着敌人", "未知行为"):
            self.assertIn("error",self.ask(prompt=prompt))
        self.assertIn("error",self.ask("missing"))

    @patch.object(forge,"ONLINE",False)
    def test_model_disabled(self):
        self.assertIn("error",self.ask("ai"))

    @patch.multiple(forge,ONLINE=True,KEY="mock",TOKEN="",BASE="https://example.invalid",MODEL="test")
    @patch.object(forge.request,"build_opener")
    def test_model(self, make):
        spec = dict(name="修订",watts=5,steps=[{"op":"blast"}])
        reply = {"content":[{"type":"text","text":json.dumps(spec)}]}
        make.return_value.open.return_value = io.BytesIO(json.dumps(reply).encode())
        self.assertEqual(self.ask("ai")["spec"],spec)
        req = make.return_value.open.call_args.args[0]
        data = json.loads(json.loads(req.data)["messages"][0]["content"])
        self.assertEqual(data["report"],[{"damage":21.5}])
        self.assertEqual(data["draft"]["name"],"试制")
        self.assertEqual(req.full_url,"https://example.invalid/v1/messages")
        make.return_value.open.return_value = io.BytesIO(b"broken")
        self.assertIn("error",self.ask("ai"))
        make.return_value.open.side_effect = TimeoutError()
        self.assertIn("error",self.ask("ai"))


if __name__=="__main__":
    unittest.main()
