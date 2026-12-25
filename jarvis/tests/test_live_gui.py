"""The app window with Live mode on, against the same stand-in. Needs a display."""

import json
import time
import tkinter as tk

import pytest

from test_live import FakeSound, Hands, Service, call, heard, is_result


@pytest.mark.parametrize("style", ["bar", "robot"])
def test_live_in_the_window(tmp_path, monkeypatch, style):
    monkeypatch.setenv("APPDATA", str(tmp_path))
    monkeypatch.setenv("GEMINI_API_KEY", "k")
    (tmp_path / "JARVIS").mkdir()
    (tmp_path / "JARVIS" / "settings.json").write_text(
        json.dumps({"provider": "gemini", "live_ok": True, "desktop_style": style}))
    from google import genai

    from jarvis import gui
    from jarvis.live import LiveSession

    typed = []

    async def script(s, ws, n):
        await s.ok(ws)
        await ws.send(heard("where is the clock?"))
        await ws.send(json.dumps({"serverContent": {"outputTranscription": {"text": "Bottom right, here."}}}))
        await ws.send(call("point_at", {"x": 900, "y": 900, "label": "The clock"}))
        await s.until(ws, is_result)
        await ws.send(call("act", {"commits": False, "steps": [{"action": "key", "text": "a"}]}, "c2"))
        await s.until(ws, is_result)
        await ws.send(json.dumps({"serverContent": {"turnComplete": True}}))
        await s.until(ws, lambda m: "typed words" in json.dumps(m) and typed.append(1) is None, 15)

    service = Service(script)
    client = genai.Client(api_key="k")
    client._api_client._websocket_base_url = lambda *_: f"ws://127.0.0.1:{service.port}"
    client._api_client._websocket_ssl_ctx = {}
    root = tk.Tk()
    app = gui.JarvisApp(root, client=object())
    app.make_live_session = lambda **kw: LiveSession(
        **kw, client=client, sound_factory=FakeSound,
        computer_factory=lambda: Hands(max_edge=1536, max_tokens=10**9, image_format="JPEG"))

    def run(until, seconds=12):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            root.update()
            if until():
                return
            time.sleep(0.01)
        raise AssertionError(app.log.get("1.0", "end"))

    try:
        run(lambda: app.jarvis)
        app.hide_var.set(False)
        app.toggle_live()
        run(lambda: app._live_log)
        text = app.log.get("1.0", "end")
        assert "You: where is the clock?" in text and "JARVIS: Bottom right, here." in text
        assert "Pressing A" in text
        assert app.live_on() and app.live_btn.cget("text") == "End live"
        app.entry.insert("1.0", "typed words")
        app.send()
        run(lambda: typed)
        app.events.put(("esc_stop",))
        run(lambda: app.live is None)
        assert app.live_btn.cget("text") == "Go live" and not app._busy()
        assert "where is the clock?" in (tmp_path / "JARVIS" / "history.jsonl").read_text()
        root.update()
        from PIL import ImageGrab

        ImageGrab.grab(xdisplay=None).save(tmp_path / f"{style}.png")
    finally:
        app.takeover.close()
        root.destroy()
