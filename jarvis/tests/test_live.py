"""Live mode, the mouse takeover and the click guard, against a stand-in for Google's live service.

Run from the jarvis folder, with a display:  python -m pytest tests
The stand-in speaks the real wire format, so the real google-genai package is used unchanged.
"""

import asyncio
import base64
import json
import threading
import time

import pytest
import websockets

from jarvis import live as live_mod
from jarvis.audio import EchoGate
from jarvis.computer import Computer, ComputerError
from jarvis.guard import Declined, Guard, is_risky
from jarvis.live import LiveSession, LiveUI
from jarvis.takeover import TakenOver, Takeover


class Service:
    """The stand-in. `script(service, ws, number)` plays the service for each connection."""

    def __init__(self, script):
        self.script, self.setups, self.got = script, [], []
        self.ready = threading.Event()
        threading.Thread(target=lambda: asyncio.run(self._main()), daemon=True).start()
        assert self.ready.wait(5)

    async def _main(self):
        async with websockets.serve(self._serve, "127.0.0.1", 0, max_size=None) as server:
            self.port = server.sockets[0].getsockname()[1]
            self.ready.set()
            await asyncio.Future()

    async def _serve(self, ws):
        self.setups.append(json.loads(await ws.recv())["setup"])
        number = len(self.setups)
        try:
            if await self.script(self, ws, number) == "refused":
                return
            async for raw in ws:
                self.got.append((time.monotonic(), json.loads(raw)))
        except websockets.ConnectionClosed:
            pass

    async def ok(self, ws):
        await ws.send(json.dumps({"setupComplete": {}}))

    async def until(self, ws, want, seconds=8):
        """Read what the client sends until want(message) is true; returns that message."""
        async with asyncio.timeout(seconds):
            while True:
                message = json.loads(await ws.recv())
                self.got.append((time.monotonic(), message))
                if want(message):
                    return message


def call(name, args, id="c1"):
    return json.dumps({"toolCall": {"functionCalls": [{"id": id, "name": name, "args": args}]}})


def heard(text):
    return json.dumps({"serverContent": {"inputTranscription": {"text": text}}})


class FakeSound:
    def __init__(self, on_mic, headphones):
        self.on_mic, self.played, self.hushed, self.closed = on_mic, b"", 0, False
        self.silent = self.muted = self.speaking = False
        self.gate = EchoGate(headphones)

    def start(self):
        def talk():
            while not self.closed:
                self.on_mic(b"\x01\x02" * 640)
                time.sleep(0.04)

        threading.Thread(target=talk, daemon=True).start()
        return []

    def play(self, pcm):
        self.played += pcm

    def hush(self):
        self.hushed += 1

    def close(self):
        self.closed = True


class Hands(Computer):
    """The real screen, but actions are only written down."""

    log: list = []

    def run(self, name, inp):
        if self.guard and name == "left_click":
            self.guard.before_click(*self.to_screen(inp["coordinate"]))
        with self._hands():
            Hands.log.append((name, inp.get("text") or inp.get("coordinate")))
            time.sleep(0.05)
        return "OK"


class Rig:
    def __init__(self, script, answer=True, **kw):
        from google import genai

        Hands.log = []
        self.service = Service(script)
        self.events, self.asked = [], []

        def log(kind):
            return lambda *a: self.events.append((kind, *a))

        def confirm(action, details):
            self.asked.append(action)
            return answer, ""

        ui = LiveUI(state=log("state"), heard=log("heard"), said=log("said"), turn_done=log("turn"),
                    step=log("step"), note=log("note"), confirm=confirm, point=log("point"),
                    big_task=kw.pop("big_task", lambda r: "done: " + r))
        client = genai.Client(api_key="k")
        client._api_client._websocket_base_url = lambda *_: f"ws://127.0.0.1:{self.service.port}"  # else wss
        client._api_client._websocket_ssl_ctx = {}  # plain ws on this computer has no encryption to set up
        self.session = LiveSession(
            key="k", ui=ui, sound_factory=FakeSound,
            computer_factory=lambda: Hands(max_edge=1536, max_tokens=10**9, image_format="JPEG"),
            client=client,
            **kw)
        self.session.start()

    def wait(self, want, seconds=10):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            if want():
                return
            time.sleep(0.02)
        raise AssertionError(f"timed out; events: {self.events}; log: {Hands.log}")

    def results(self):
        return [r for _, m in self.service.got if "toolResponse" in m or "tool_response" in m
                for r in (m.get("toolResponse") or m["tool_response"])["functionResponses"]]

    def end(self):
        self.session.stop()
        self.session.thread.join(5)
        assert not self.session.running
        assert self.session.sound.closed


def has(key):
    return lambda m: key in (m.get("realtimeInput") or m.get("realtime_input") or {})


def is_result(m):
    return "toolResponse" in m or "tool_response" in m


def test_talks_sees_and_acts():
    async def script(s, ws, n):
        await s.ok(ws)
        await s.until(ws, has("video"))
        await ws.send(heard("open the search box"))
        await ws.send(json.dumps({"serverContent": {
            "modelTurn": {"parts": [{"inlineData": {"mimeType": "audio/pcm;rate=24000",
                                                    "data": base64.b64encode(b"voice!").decode()}}]},
            "outputTranscription": {"text": "On it."}}}))
        await ws.send(call("act", {"commits": False, "steps": [
            {"action": "left_click", "x": 500, "y": 500}, {"action": "type", "text": "héllo 🎉"},
            {"action": "key", "text": "enter"}]}))
        await s.until(ws, is_result)
        await ws.send(json.dumps({"serverContent": {"turnComplete": True}}))

    rig = Rig(script)
    rig.wait(lambda: ("turn",) in rig.events)
    setup = rig.service.setups[0]
    assert setup["model"].endswith("gemini-3.8-live")
    assert "contextWindowCompression" in setup and "sessionResumption" in setup
    names = [f["name"] for f in setup["tools"][0]["functionDeclarations"]]
    assert {"act", "confirm_with_user", "point_at", "big_task"} <= set(names)
    assert [a for a, _ in Hands.log] == ["left_click", "type", "key"]
    assert "3 of 3 steps done" in rig.results()[0]["response"]["result"]
    assert rig.session.sound.played == b"voice!"
    assert ("said", "On it.") in rig.events and ("heard", "open the search box") in rig.events
    kinds = [k for _, m in rig.service.got for k in (m.get("realtimeInput") or m.get("realtime_input") or {})]
    assert "audio" in kinds
    # the picture taken after acting goes out before the result, and never two within a second
    order = ["video" if has("video")(m) else "result" for _, m in rig.service.got if has("video")(m) or is_result(m)]
    assert order.index("result") >= 2
    times = [t for t, m in rig.service.got if has("video")(m)]
    assert all(b - a > 0.9 for a, b in zip(times, times[1:]))
    rig.end()


def test_reconnects_where_it_left_off():
    async def script(s, ws, n):
        await s.ok(ws)
        if n == 1:
            await ws.send(json.dumps({"sessionResumptionUpdate": {"newHandle": "H1", "resumable": True}}))
            await ws.send(json.dumps({"goAway": {"timeLeft": "5s"}}))

    rig = Rig(script)
    rig.wait(lambda: len(rig.service.setups) == 2 and rig.session._session)
    assert rig.service.setups[1]["sessionResumption"]["handle"] == "H1"
    assert rig.session.running
    rig.end()


def test_does_without_a_refused_setting_and_explains_quota():
    async def script(s, ws, n):
        reason = "media_resolution is not supported" if n == 1 else "You exceeded your current quota"
        await ws.close(1007 if n == 1 else 1011, reason)
        return "refused"

    rig = Rig(script)
    rig.wait(lambda: not rig.session.running)
    assert len(rig.service.setups) == 2
    assert "MEDIA_RESOLUTION_HIGH" in json.dumps(rig.service.setups[0])
    assert "MEDIA_RESOLUTION_HIGH" not in json.dumps(rig.service.setups[1])
    assert any(e[0] == "note" and "allowance" in e[1] for e in rig.events)


def test_stop_word_drops_the_rest():
    async def script(s, ws, n):
        await s.ok(ws)
        await ws.send(call("act", {"commits": False, "steps": [
            {"action": "key", "text": "a"}, {"action": "wait", "duration": 5}, {"action": "key", "text": "b"}]}))
        await asyncio.sleep(0.6)
        await ws.send(heard(" Stop"))
        await s.until(ws, is_result, 4)

    rig = Rig(script)
    rig.wait(rig.results)
    assert ("key", "b") not in Hands.log
    assert "said stop" in rig.results()[0]["response"]["result"]
    rig.end()


@pytest.mark.parametrize("answer", [True, False])
def test_commit_needs_a_click(answer):
    async def script(s, ws, n):
        await s.ok(ws)
        await ws.send(call("act", {"commits": True, "purpose": "Send the mail",
                                   "steps": [{"action": "key", "text": "ctrl+enter"}]}))
        await s.until(ws, is_result)

    asked = []
    guard = Guard(lambda a, d: (asked.append(a), (answer, ""))[1], lookup=lambda *a: None)
    rig = Rig(script, guard=guard)
    rig.wait(rig.results)
    assert asked == ["Send the mail"]
    assert bool(Hands.log) == answer
    rig.end()


def test_big_task_runs_while_you_talk():
    release = threading.Event()

    async def script(s, ws, n):
        await s.ok(ws)
        await ws.send(call("big_task", {"request": "write an essay"}, "big"))
        await asyncio.sleep(0.3)
        await ws.send(call("act", {"commits": False, "steps": [{"action": "key", "text": "a"}]}, "small"))
        await s.until(ws, is_result)
        release.set()
        await s.until(ws, is_result)

    rig = Rig(script, big_task=lambda r: (release.wait(5), "essay")[1])
    rig.wait(lambda: len(rig.results()) == 2)
    small, big = rig.results()
    assert small["id"] == "small" and "big task is using" in small["response"]["result"]
    assert big["id"] == "big" and big["response"]["result"] == "essay" and big["scheduling"] == "WHEN_IDLE"
    assert not Hands.log
    rig.end()


def test_goodbye_ends_it():
    async def script(s, ws, n):
        await s.ok(ws)
        await ws.send(call("end_live", {}))

    rig = Rig(script)
    rig.wait(lambda: not rig.session.running)
    assert ("state", "ended") in rig.events


def test_quiet_session_turns_itself_off():
    async def script(s, ws, n):
        await s.ok(ws)

    rig = Rig(script, idle_limit=0.8)
    rig.wait(lambda: not rig.session.running)
    assert any("turned itself off" in str(e) for e in rig.events)


# ---- takeover ----------------------------------------------------------------------------------

class Desk:
    def __init__(self):
        self.now, self.pos, self.esc, self.stops = 100.0, (500, 500), False, 0
        self.t = Takeover(on_stop=lambda: setattr(self, "stops", self.stops + 1), position=lambda: self.pos,
                          esc_down=lambda: self.esc, clock=lambda: self.now)

    def act(self, to=None):
        with self.t.acting():
            self.pos = to or self.pos

    def tap_esc(self):
        self.esc = True
        self.t.poll()
        self.esc = False
        self.now += 0.1
        self.t.poll()


def test_your_hand_wins():
    d = Desk()
    d.act((10, 10))
    d.now += 1
    d.act((900, 900))  # JARVIS's own moves don't count
    d.now += 0.5
    d.pos = (905, 903)  # a bumped desk doesn't either
    d.act()
    d.pos = (700, 300)
    with pytest.raises(TakenOver):
        d.act()
    d.now += 10
    with pytest.raises(TakenOver):  # still yours until you say so
        d.act()
    d.t.reset()
    d.act()


def test_moving_the_mouse_between_tasks_is_fine():
    d = Desk()
    d.act()
    d.now += 5
    d.pos = (1, 1)
    d.t.poll()
    d.now += 1
    d.act()


def test_escape_twice():
    d = Desk()
    d.tap_esc()
    d.now += 2
    d.tap_esc()
    assert d.stops == 0
    d.tap_esc()
    assert d.stops == 1
    with d.t.acting():  # JARVIS pressing Esc itself
        d.tap_esc()
        d.tap_esc()
    assert d.stops == 1


# ---- guard -------------------------------------------------------------------------------------

def test_risky_names():
    for name in ("Send", "Send (Ctrl+Enter)", "Place your order", "Delete", "Buy now", "Install", "I agree"):
        assert is_risky(name), name
    for name in ("Search", "Sender", "Postal code", "Cancel", None, "",
                 "Buy now, pay later: what the new rules mean for you"):
        assert not is_risky(name), name
    assert not is_risky("Send me the file", "TextControl")


def test_one_yes_covers_one_click():
    asked = []
    guard = Guard(lambda a, d: (asked.append(a), (False, ""))[1], lookup=lambda *a: ("Send", "ButtonControl"))
    guard.approved()
    guard.before_click(1, 1)
    with pytest.raises(Declined):
        guard.before_click(1, 1)
    assert asked == ['Click "Send"']


def test_enter_in_a_message_box_asks():
    guard = Guard(lambda a, d: (False, ""), lookup=lambda *a: ("Type a message", "EditControl"))
    with pytest.raises(ComputerError):
        guard.before_key(["enter"])
    guard.before_key(["shift", "enter"])
    guard.before_key(["a"])


# ---- sound -------------------------------------------------------------------------------------

def tone(level, n=640):
    return (level.to_bytes(2, "little", signed=True) + (-level).to_bytes(2, "little", signed=True)) * (n // 2)


def test_echo_is_dropped_but_you_can_talk_over_it():
    gate = EchoGate()
    assert gate(tone(300), speaking=False) == tone(300)
    for _ in range(30):
        assert not any(gate(tone(700), speaking=True))
    gate(tone(6000), True)
    gate(tone(6000), True)
    assert gate(tone(6000), True) == tone(6000) * 3
    assert gate(tone(300), True) == tone(300)


def test_errors_are_explained():
    assert "key" in live_mod.explain(Exception("API key not valid"))
    assert "internet" in live_mod.explain(ConnectionError("x"))
