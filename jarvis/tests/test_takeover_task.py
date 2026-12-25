"""In a typed task: the mouse taken over and given back, and a declined Send button."""

import json
import threading
from types import SimpleNamespace

from jarvis.agent import UI
from jarvis.computer import Computer
from jarvis.free_agent import OpenAIJarvis
from jarvis.guard import Guard
from jarvis.providers import PROVIDERS
from jarvis.takeover import Takeover


def agent(computer, said):
    ui = UI(say=said.append, note=lambda t: said.append(t), confirm=lambda a, d: (False, ""))
    return OpenAIJarvis(ui=ui, client=None, model="m", provider=PROVIDERS["gemini"], computer=computer,
                        stop_event=threading.Event())


def tool_call(**args):
    return SimpleNamespace(id="1", function=SimpleNamespace(name="computer", arguments=json.dumps(args)))


def test_waits_for_the_mouse_then_looks_again():
    pos = [100, 100]
    computer = Computer(max_edge=800, max_tokens=10**9, image_format="JPEG")
    computer.takeover = Takeover(position=lambda: tuple(pos), esc_down=lambda: False)
    computer.takeover._acted_at = computer.takeover.clock()
    pos[0] = 600  # you grab the mouse mid-task, then hold still
    said = []
    results, images = agent(computer, said)._run_tools([tool_call(action="key", text="shift")])
    assert "let go" in results[0]["content"] and images
    assert any("You've got the mouse" in s for s in said)
    results, _ = agent(computer, said)._run_tools([tool_call(action="key", text="shift")])
    assert results[0]["content"] == "OK"


def test_declined_send_button():
    computer = Computer(max_edge=800, max_tokens=10**9, image_format="JPEG")
    computer.guard = Guard(lambda a, d: (False, ""), lookup=lambda *a: ("Send", "ButtonControl"))
    results, _ = agent(computer, [])._run_tools([tool_call(action="left_click", x=500, y=500)])
    assert "declined" in results[0]["content"]
