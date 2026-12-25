"""The JARVIS agent loop for OpenAI-compatible chat APIs: Google Gemini's free tier, or a local
model in Ollama.

These services have no built-in computer-use tool on a free plan, so JARVIS gives the model its
own `computer` function. Coordinates are on a 0-1000 grid over the screenshot (0,0 top-left,
1000,1000 bottom-right), which is how Gemini and Qwen-VL models point at things on an image.
After every batch of actions JARVIS sends a fresh screenshot back, so the model sees the result
without spending another request on a screenshot call.

The safety rules are the same as with Claude: the same system prompt, the confirm_with_user tool
before consequential actions, the per-action approval option, the Stop button and the mouse-in-a-
corner emergency stop.
"""

from __future__ import annotations

import json
import logging
import os
import re
import sys
import threading
import time
import webbrowser
from urllib.parse import urlparse
from dataclasses import dataclass, field
from typing import Any

import pyautogui

from .agent import (CONFIRM_TOOL, NOT_EXECUTED, UI, Stopped, extend_for_plan, run_alpaca_tool, run_blender_tool,
                    run_chess_tool, run_plan_tool, wait_for_mouse)
from . import alpaca, blender3d, chess_engine, files, knowledge, memory as memory_mod, skills, tasks
from .computer import Computer, ComputerError, describe_action
from .takeover import TakenOver
from .guidance import WRAP_UP_STEPS, Watcher, image_fingerprint, plain_lookup, plain_step, task_context
from .prompt import SYSTEM_PROMPT

log = logging.getLogger("jarvis")

GRID = 1000
MAX_WAIT = 180.0  # longest JARVIS waits in one step for a model to come free before giving up
BUSY_COOLDOWN = 300.0  # after a busy/timeout error, stay on the next model this long
SIGNATURE_DUMMY = "skip_thought_signature_validator"  # Google's documented value for foreign history
UNKNOWN_SPEED = 12.0  # assumed seconds per answer for a model JARVIS hasn't timed yet
RECENT_FAIL = 15 * 60  # a timeout or "busy" within this many seconds counts against a model
KEEP_SCREENSHOTS = 2  # older screenshots are removed from the conversation to save the quota
# After acting, JARVIS waits until the screen stops changing (min, max seconds) before it takes
# the screenshot, so the model sees the result without long fixed pauses.
SETTLE = (0.3, 2.0)
SETTLE_OPEN = (1.0, 6.0)  # opening a website or app

ACTIONS = [
    "screenshot", "left_click", "double_click", "triple_click", "right_click", "middle_click",
    "mouse_move", "left_click_drag", "scroll", "type", "key", "hold_key", "wait", "zoom",
    "open_url", "open_app",
]

COMPUTER_FUNCTION = {
    "type": "function",
    "function": {
        "name": "computer",
        "description": (
            "Act on the user's screen. Positions x and y are on a 0-1000 grid over the latest "
            "screenshot: x=0 is the left edge, x=1000 the right edge, y=0 the top, y=1000 the "
            "bottom. Actions: screenshot; left_click, double_click, triple_click, right_click, "
            "middle_click and mouse_move at (x, y); left_click_drag from (x, y) to (x2, y2); "
            "scroll at (x, y) in direction up/down/left/right by amount notches; type text; key "
            "presses a key or combination in text such as 'enter', 'ctrl+c', 'alt+tab', 'win'; "
            "hold_key holds text for duration seconds; wait for duration seconds; zoom shows the "
            "area from (x, y) to (x2, y2) enlarged; open_url opens the web address in text (browser "
            "'edge' for Microsoft Edge, else the default browser); open_app starts the app named in "
            "text from the Start menu, e.g. 'Notepad'. For clicks, text may hold modifier keys to hold "
            "down, such as 'ctrl' or 'shift'. A new screenshot is sent to you after your actions."
        ),
        "parameters": {
            "type": "object",
            "properties": {
                "action": {"type": "string", "enum": ACTIONS},
                "x": {"type": "integer", "description": "0-1000, left to right"},
                "y": {"type": "integer", "description": "0-1000, top to bottom"},
                "x2": {"type": "integer", "description": "End x for left_click_drag and zoom"},
                "y2": {"type": "integer", "description": "End y for left_click_drag and zoom"},
                "text": {"type": "string", "description": "Text to type, key name(s), or modifiers"},
                "direction": {"type": "string", "enum": ["up", "down", "left", "right"]},
                "amount": {"type": "integer", "description": "Scroll notches, default 3"},
                "duration": {"type": "number", "description": "Seconds, for wait and hold_key"},
                "browser": {"type": "string", "enum": ["default", "edge"], "description": "For open_url"},
                "new_window": {"type": "boolean",
                               "description": "For open_url: open in a new browser window, not a tab"},
            },
            "required": ["action"],
        },
    },
}

CONFIRM_FUNCTION = {
    "type": "function",
    "function": {
        "name": CONFIRM_TOOL["name"],
        "description": CONFIRM_TOOL["description"],
        "parameters": {k: v for k, v in CONFIRM_TOOL["input_schema"].items() if k != "additionalProperties"},
    },
}

RESEARCH_FUNCTION = {
    "type": "function",
    "function": {"name": "research", "description": knowledge.DESCRIPTION,
                 "parameters": knowledge.SCHEMA},
}

MEMORY_FUNCTION = {
    "type": "function",
    "function": {"name": "memory", "description": memory_mod.DESCRIPTION, "parameters": memory_mod.SCHEMA},
}

SKILL_FUNCTION = {
    "type": "function",
    "function": {"name": "use_skill", "description": skills.DESCRIPTION_USE, "parameters": skills.SCHEMA_USE},
}
SAVE_FUNCTION = {
    "type": "function",
    "function": {"name": "save_file", "description": skills.DESCRIPTION_SAVE, "parameters": skills.SCHEMA_SAVE},
}

CHESS_FUNCTION = {
    "type": "function",
    "function": {"name": "play_chess", "description": skills.DESCRIPTION_CHESS, "parameters": skills.SCHEMA_CHESS},
}
ENGINE_FUNCTION = {
    "type": "function",
    "function": {"name": "chess_engine", "description": chess_engine.DESCRIPTION, "parameters": chess_engine.SCHEMA},
}

BLENDER_FUNCTION = {
    "type": "function",
    "function": {"name": "blender", "description": blender3d.DESCRIPTION, "parameters": blender3d.SCHEMA},
}
PLAN_FUNCTION = {
    "type": "function",
    "function": {"name": "task_plan", "description": tasks.DESCRIPTION, "parameters": tasks.SCHEMA},
}

ALPACA_FUNCTION = {
    "type": "function",
    "function": {"name": "alpaca", "description": alpaca.DESCRIPTION, "parameters": alpaca.SCHEMA},
}

TOOLS = [COMPUTER_FUNCTION, CONFIRM_FUNCTION, RESEARCH_FUNCTION, SKILL_FUNCTION, SAVE_FUNCTION,
         CHESS_FUNCTION, ENGINE_FUNCTION, BLENDER_FUNCTION, PLAN_FUNCTION, ALPACA_FUNCTION]
KEEP_LOOKUPS = 3  # older lookup results are shortened, to keep requests small

PROMPT_ADDENDUM = """

# Your tools in this app
- `computer` sees and controls the screen. Point with x and y on a 0-1000 grid over the latest \
screenshot (0,0 is the top-left corner, 1000,1000 the bottom-right). Aim for the center of the \
thing you click.
- Every request is limited, so use as few replies as you can:
  - You get a screenshot with each new request and after your actions. Don't call the \
screenshot action just to look again.
  - To open a website use open_url (with browser "edge" if the user wants Microsoft Edge, and \
new_window true if they ask for a new window), and \
to start an app use open_app. Don't click through the Start menu or the taskbar.
  - When you're sure of the next few steps, send several computer calls in one reply (for \
example click a search box, type the text, press enter). You see the result once, afterwards. \
Only group steps that don't depend on seeing the result of the one before, and never group a \
step with confirm_with_user.
- Look at the new screenshot to check the result before going on.
- `research` looks things up on the internet (web search, web pages, Wikipedia, books) as \
text, without the screen, in one step. Use it instead of the browser when the user only needs \
information.
- `use_skill` loads a playbook (writing, design, study, coding, 3d, chess, alpaca) before a task that \
fits it. `save_file` saves what you make into the user's Documents\\JARVIS Creations folder.
- `blender` builds 3D models: you write a bpy script, it runs in Blender in the background and \
you see a render. Never drive Blender's window or console by clicking to run scripts.
- `task_plan` keeps the plan of a big job, so you can keep working through it without stopping.
- `alpaca` sets up and uses an Alpaca PAPER trading account (fake money). Load the alpaca skill \
first. It types the password and saves the keys itself, so you never see them.
- `confirm_with_user` asks the user before a consequential action (see the list above). Call it \
on its own, and wait for its answer before the committing click or key press.
- When the task is done, or you need the user, reply in plain text without calling a tool.

# Doing demanding work well
- Think before you act. For a big task (building, a long document, many steps), call task_plan \
first with two to eight steps, then work through them, marking each done, and adjust the plan if \
something unexpected happens. Keep going until it's finished; don't stop to ask "should I \
continue?". For a smaller multi-step task, a short plan in your reply is enough.
- For writing, code, explanations and analysis, give a complete, finished result, not an outline \
of one. Match the length to the request.
- Before your final answer, check it against everything the user asked: every part answered, \
facts and numbers right, code that would run. Fix what's wrong before you send it.
- Say plainly what you couldn't do or couldn't verify. Never present a guess as a fact.
"""

# A note added to demanding requests, so the model plans and checks its work.
DEMANDING_NOTE = ("[This looks like a demanding task. If it has several steps, plan first. Take "
                  "the time to get it right, and check your answer before you send it.]")

# Words that mark a request as demanding: writing, code, analysis, teaching, several steps.
DEMANDING_WORDS = re.compile(
    r"\b(write|rewrite|essay|story|poem|report|letter|plan|analy[sz]e|analysis|explain|compare|"
    r"design|code|program|script|function|debug|bug|research|summari[sz]e|why|how (do|does|can|"
    r"would|should)|step[- ]by[- ]step|calculate|solve|prove|math|study|teach|quiz|translate|"
    r"review|strategy|build|create|make me|draft|outline|pros and cons|best way|3d|model|"
    r"sculpt|render|blender|realistic|detailed|better|improve)\b", re.I)

REVIEW_SYSTEM = """You check answers before they reach the user. You get the user's request and \
a draft answer. Check it for: mistakes in facts, numbers, logic or code; parts of the request it \
missed; claims it can't back up; and unclear writing.
Parts that depend on the user's screen or on tools you can't see are fine: assume they're right.
If the draft is good, reply with exactly OK and nothing else. Otherwise reply with only the \
corrected answer, complete and ready to send, in the same voice and format as the draft, with no \
note about what you changed."""


def is_demanding(text: str, attachments: list | None = None) -> bool:
    """Whether a request deserves the strongest model, more thinking, a plan and a self-check."""
    if attachments:
        return True
    text = text.strip()
    if len(text) > 280:
        return True
    return bool(DEMANDING_WORDS.search(text))

# Effort in the app -> reasoning_effort for Gemini's OpenAI-compatible API. One step lower than the
# name, because long thinking makes the busy free-tier models time out more often.
REASONING = {"low": "low", "medium": "low", "high": "medium", "xhigh": "high", "max": "high"}
# For demanding tasks: the full level, never below medium.
REASONING_HARD = {"low": "medium", "medium": "medium", "high": "high", "xhigh": "high", "max": "high"}

NO_IMAGE_ACTIONS = {"cursor_position"}


# Windows ProgId of the default browser -> the command `start` knows it by, and its new-window flag.
BROWSER_COMMANDS = {
    "chromehtml": ("chrome", "--new-window"),
    "msedgehtm": ("msedge", "--new-window"),
    "firefoxurl": ("firefox", "-new-window"),
    "bravehtml": ("brave", "--new-window"),
    "operastable": ("opera", "--new-window"),
}


def app_path(exe: str) -> str | None:
    """Full path of an installed program, from Windows' App Paths list (how `start` finds it)."""
    try:
        import winreg
    except ImportError:
        return None
    sub = r"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths" + "\\" + exe + ".exe"
    for root in (winreg.HKEY_CURRENT_USER, winreg.HKEY_LOCAL_MACHINE):
        try:
            path = str(winreg.QueryValue(root, sub)).strip('"')
        except OSError:
            continue
        if path and os.path.exists(path):
            return path
    return None


def default_browser_command() -> tuple[str, str] | None:
    """The default browser's command and new-window flag, on Windows, if it is one we know."""
    if sys.platform != "win32":
        return None
    try:
        import winreg

        key = winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\Shell\Associations"
                                                       r"\UrlAssociations\https\UserChoice")
        prog_id = str(winreg.QueryValueEx(key, "ProgId")[0]).lower()
    except OSError:
        return None
    for prefix, command in BROWSER_COMMANDS.items():
        if prog_id.startswith(prefix):
            return command
    return None


def open_url(url: str, browser: str | None, new_window: bool = False) -> str:
    url = (url or "").strip()
    if re.match(r"^[\w-]+(\.[\w-]+)*\.[a-z]{2,}(/|$)", url, re.I):  # a bare address like youtube.com
        url = "https://" + url
    parts = urlparse(url)
    if parts.scheme not in ("http", "https") or not parts.netloc or any(c.isspace() for c in url):
        raise ComputerError(f"open_url needs a web address starting with http:// or https://, got {url!r}")
    command = None
    if new_window and sys.platform == "win32":
        known = BROWSER_COMMANDS["msedgehtm"] if browser == "edge" else default_browser_command()
        exe = app_path(known[0]) if known else None
        command = (exe, known[1]) if exe and known else None
    if command:
        import subprocess

        # Started directly, without a shell, so nothing in the address is read as a command.
        subprocess.Popen([command[0], command[1], url])
    elif browser == "edge" and sys.platform == "win32":
        os.startfile("microsoft-edge:" + url)  # type: ignore[attr-defined]
    elif not webbrowser.open(url, new=1 if new_window else 2):
        raise ComputerError("No web browser could be opened")
    where = " in a new window" if command else (" (as a new tab; a new window wasn't possible)"
                                                if new_window else "")
    return (f"Opened {url}{where}. Look at the new screenshot: if the page is showing, this part "
            "of the task is done. Don't open it again.")


def open_app(name: str) -> str:
    name = (name or "").strip()
    if not name or len(name) > 60 or not name.isprintable() or not name.isascii():
        raise ComputerError("open_app needs a short app name, such as 'Notepad'")
    if sys.platform != "win32":
        raise ComputerError("open_app works on Windows only. Use the screen instead.")
    pyautogui.press("win")
    time.sleep(0.6)
    pyautogui.write(name, interval=0.01)
    time.sleep(1.0)  # let Windows search find it
    pyautogui.press("enter")
    return "OK"


class ModelStats:
    """How fast each model has been answering, and when it last failed, saved between runs so
    JARVIS starts each session on the model that has actually been quick (on the free tier the
    newest model is often the slowest or the most overloaded)."""

    def __init__(self, path=None) -> None:
        self.path = path
        self.data: dict = {}
        if path:
            try:
                self.data = json.loads(path.read_text(encoding="utf-8"))
            except Exception:
                self.data = {}

    def _save(self) -> None:
        if self.path:
            try:
                self.path.write_text(json.dumps(self.data, indent=1), encoding="utf-8")
            except Exception:
                log.exception("Could not save model stats")

    def answered(self, model: str, seconds: float) -> None:
        d = self.data.setdefault(model, {})
        d["ema"] = round(seconds if "ema" not in d else 0.6 * d["ema"] + 0.4 * seconds, 2)
        d["ok"] = d.get("ok", 0) + 1
        self._save()

    def failed(self, model: str) -> None:
        d = self.data.setdefault(model, {})
        d["fails"] = d.get("fails", 0) + 1
        d["last_fail"] = time.time()
        self._save()

    def score(self, model: str) -> float:
        """Expected seconds to get an answer: lower is better."""
        d = self.data.get(model, {})
        score = d.get("ema", UNKNOWN_SPEED)
        if time.time() - d.get("last_fail", 0) < RECENT_FAIL:
            score += 45.0  # it timed out or was busy recently
        return score

    def timeout(self, model: str, ceiling: float) -> float:
        """How long to wait for this model before trying the next one."""
        d = self.data.get(model, {})
        if "ema" not in d:
            return min(ceiling, 40.0)
        return min(ceiling, max(20.0, d["ema"] * 3 + 5))


@dataclass
class OpenAIJarvis:
    ui: UI
    client: Any  # openai.OpenAI
    model: str
    provider: Any  # providers.Provider
    effort: str = "medium"
    max_steps: int = 60
    computer: Computer = field(default_factory=Computer)
    messages: list[dict] = field(default_factory=list)
    stop_event: threading.Event = field(default_factory=threading.Event)
    # Which models are resting after an error (model -> monotonic time it may be used again),
    # which are out for this session (no free quota, used up today, or not found), and when
    # each was last asked, for pacing.
    cooldown: dict = field(default_factory=dict)
    dead: set = field(default_factory=set)
    last_call: dict = field(default_factory=dict)
    call_times: dict = field(default_factory=dict)  # model -> times of recent requests
    active_model: str | None = None
    task_index: int | None = None
    stats: ModelStats = field(default_factory=ModelStats)
    request_lock: threading.Lock = field(default_factory=threading.Lock)  # one request at a time
    watcher: Watcher = field(default_factory=Watcher)
    aside: str | None = None  # what watch mode last said, so "yes, do it" makes sense
    memory: Any = None  # memory.Memory, or None when memory is off
    media_key: str | None = None  # a Gemini key, for videos, audio and PDFs
    keep_parts: set = field(default_factory=set)  # ids of attached pictures, never pruned
    hard: bool = False  # the current task is demanding: strongest model first, more thinking
    hard_follow_ups: int = 0  # follow-ups to a demanding task that are treated as demanding too
    plan: tasks.Plan = field(default_factory=tasks.Plan)  # the plan of a big task
    images_label: str | None = None  # how to label images a tool returned (not the screen)
    self_check: bool = True  # review demanding written answers once before showing them

    # ---- helpers -------------------------------------------------------------------------

    def _system(self) -> dict:
        return {"role": "system", "content": SYSTEM_PROMPT + PROMPT_ADDENDUM}

    def _point(self, x: Any, y: Any) -> list[int]:
        """0-1000 grid -> pixel position in the screenshot the Computer works in."""
        try:
            gx, gy = float(x), float(y)
        except (TypeError, ValueError):
            raise ComputerError(f"x and y must be numbers on the 0-1000 grid, got {x!r}, {y!r}")
        gx, gy = min(max(gx, 0), GRID), min(max(gy, 0), GRID)
        w, h = self.computer.image_w, self.computer.image_h
        return [min(round(gx * w / GRID), w - 1), min(round(gy * h / GRID), h - 1)]

    def _translate(self, args: dict) -> tuple[str, dict]:
        """Our function's arguments -> (member-tool name, input) for Computer.run."""
        action = args.get("action")
        if action == "open_url":
            return action, {"text": str(args.get("text") or ""), "browser": args.get("browser"),
                            "new_window": bool(args.get("new_window"))}
        if action == "open_app":
            return action, {"text": str(args.get("text") or "")}
        if action not in ACTIONS:
            raise ComputerError(f"Unknown action {action!r}. Use one of: {', '.join(ACTIONS)}")
        inp: dict = {}
        needs_point = action in ("left_click", "double_click", "triple_click", "right_click",
                                 "middle_click", "mouse_move", "left_click_drag", "zoom")
        if action == "scroll" and args.get("x") is not None and args.get("y") is not None:
            inp["coordinate"] = self._point(args["x"], args["y"])
        elif needs_point:
            if args.get("x") is None or args.get("y") is None:
                raise ComputerError(f"{action} needs x and y")
            inp["coordinate"] = self._point(args["x"], args["y"])
        if action in ("left_click_drag", "zoom"):
            if args.get("x2") is None or args.get("y2") is None:
                raise ComputerError(f"{action} needs x2 and y2")
            end = self._point(args["x2"], args["y2"])
            if action == "zoom":
                start = inp.pop("coordinate")
                inp["region"] = [min(start[0], end[0]), min(start[1], end[1]),
                                 max(start[0], end[0]) + 1, max(start[1], end[1]) + 1]
            else:
                inp["start_coordinate"], inp["coordinate"] = inp["coordinate"], end
        if args.get("text") is not None:
            inp["text"] = str(args["text"])
        if action == "scroll":
            inp["scroll_direction"] = args.get("direction")
            inp["scroll_amount"] = args.get("amount") or 3
        if args.get("duration") is not None:
            inp["duration"] = args["duration"]
        return action, inp

    @staticmethod
    def _image_part(block: dict) -> dict:
        src = block["source"]
        return {"type": "image_url",
                "image_url": {"url": f"data:{src['media_type']};base64,{src['data']}"}}

    def _prune_old_lookups(self) -> None:
        seen = 0
        for msg in reversed(self.messages):
            if msg.get("role") == "tool" and str(msg.get("content", "")).startswith("[Internet content"):
                seen += 1
                if seen > KEEP_LOOKUPS:
                    msg["content"] = "[older lookup result removed to save space; look it up again if needed]"

    def _prune_old_screenshots(self) -> None:
        seen = 0
        for msg in reversed(self.messages):
            if msg.get("role") != "user" or not isinstance(msg.get("content"), list):
                continue
            if not any(p.get("type") == "image_url" for p in msg["content"]):
                continue
            seen += 1
            if seen > KEEP_SCREENSHOTS:
                msg["content"] = [p if p.get("type") != "image_url" or id(p) in self.keep_parts
                                  else {"type": "text", "text": "[older screenshot removed]"}
                                  for p in msg["content"]]

    # ---- one model request ---------------------------------------------------------------

    def _sleep(self, seconds: float) -> None:
        """Wait, but give up at once if the user presses Stop."""
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            if self.stop_event.wait(0.25):
                raise Stopped()

    @staticmethod
    def _rate_limit_wait(err: Exception) -> float | None:
        """Seconds until a rate-limited model may be tried again, or None if it's out for today."""
        text = str(err)
        if "limit: 0" in text or re.search(r"per ?day", text, re.I):
            return None  # no free quota for this model, or today's is used up
        m = re.search(r"retry(?:Delay)?\D{0,12}?(\d+(?:\.\d+)?)\s*s", text, re.I)
        return min(float(m.group(1)) + 1 if m else 30.0, 120.0)

    def _timeout(self, model: str) -> float:
        ceiling = getattr(self.client, "timeout", None)
        ceiling = float(ceiling) if isinstance(ceiling, (int, float)) else 60.0
        if self.provider.id == "ollama":
            return ceiling  # a local model can be slow to load; never cut it short
        return self.stats.timeout(model, ceiling)

    def _models(self, strong: bool = False) -> list[str]:
        fallbacks = getattr(self.provider, "fallback_models", ()) or ()
        strongest = [m for m in (getattr(self.provider, "strong_models", ()) or ()) if m != self.model]
        models = [self.model] + [m for m in fallbacks if m != self.model and m not in strongest]
        if getattr(self.provider, "fastest_first", False):
            # Quickest recent answers first; the chosen model wins ties.
            order = {m: i for i, m in enumerate(models)}
            models.sort(key=lambda m: (self.stats.score(m), order[m]))
        # Demanding work goes to the most capable model first; quick tasks try it last.
        return strongest + models if strong else models + strongest

    def _pick_model(self, strong: bool = False) -> str | None:
        now = time.monotonic()
        for m in self._models(strong):
            if m not in self.dead and self.cooldown.get(m, 0) <= now:
                return m
        return None

    def _sign_current_turn(self) -> None:
        """Another model can't check the first model's thought signatures, so mark this turn's
        earlier tool calls with Google's documented placeholder."""
        start = self.task_index or 0
        for msg in self.messages[start:]:
            for call in msg.get("tool_calls") or []:
                call.setdefault("extra_content", {}).setdefault("google", {})["thought_signature"] = SIGNATURE_DUMMY

    def _pace(self, model: str) -> None:
        """Stay under the per-minute limit without pausing when there's room: requests go out at
        once until `rpm` have been sent to this model in the last minute, then JARVIS waits."""
        now = time.monotonic()
        gap = getattr(self.provider, "min_gap", 0.0) - (now - self.last_call.get(model, -1e9))
        rpm = getattr(self.provider, "rpm", 0)
        if rpm:
            recent = [t for t in self.call_times.get(model, []) if now - t < 60.0]
            self.call_times[model] = recent
            if len(recent) >= rpm:
                gap = max(gap, 60.0 - (now - recent[-rpm]) + 0.2)
                self.ui.note(f"  Pausing {round(gap)} s to stay under the free per-minute limit…")
        if gap > 0:
            self._sleep(gap)
        self.call_times.setdefault(model, []).append(time.monotonic())

    def _request(self, messages: list[dict] | None = None, effort: str | None = None,
                 strong: bool | None = None):
        import openai

        if strong is None:
            strong = self.hard and messages is None
        extra: dict = {}
        if self.provider.id == "gemini":
            extra["reasoning_effort"] = (REASONING_HARD if strong else REASONING).get(
                effort or self.effort, "low")
        if messages is None:
            messages = self.messages
            extra["tools"], extra["tool_choice"] = TOOLS + ([MEMORY_FUNCTION] if self.memory else []), "auto"
        label = self.provider.name.split(" –")[0]
        can_switch = len(self._models()) > 1
        deadline = time.monotonic() + MAX_WAIT
        last_err: Exception | None = None
        signature_retry = False
        while True:
            if self.stop_event.is_set():
                raise Stopped()
            model = self._pick_model(strong)
            if model is None:
                waits = [t for m, t in self.cooldown.items() if m not in self.dead and m in self._models()]
                if not waits:
                    raise last_err or RuntimeError("No model is available.")
                wait = max(min(waits) - time.monotonic(), 1.0)
                if time.monotonic() + wait > deadline:
                    raise last_err or RuntimeError("No model is available.")
                self.ui.note(f"  All free {label} models are busy or at their limit. "
                             f"Waiting {round(wait)} seconds…")
                self._sleep(wait)
                continue
            if model != self.active_model:
                if self.active_model is not None:
                    self.ui.note(f"  Switching to {model}.")
                    self._sign_current_turn()
                self.active_model = model
            self._pace(model)
            started = time.monotonic()
            self.last_call[model] = started
            log.info("Request to %s (%s), %d messages", label, model, len(messages))
            try:
                with self.request_lock:  # a watch-mode look and a task never ask at the same time
                    started = time.monotonic()
                    response = self.client.chat.completions.create(
                        model=model,
                        messages=messages,
                        timeout=self._timeout(model),
                        **extra,
                    )
            except openai.RateLimitError as err:
                last_err = err
                wait = self._rate_limit_wait(err)
                log.warning("%s rate limited (%s): %s", model, "today" if wait is None else f"{wait}s", err)
                if wait is None:
                    self.dead.add(model)
                    if can_switch:
                        self.ui.note(f"  {model} has used up its free requests for today.")
                else:
                    self.cooldown[model] = time.monotonic() + wait
                    if not can_switch:
                        self.ui.note(f"  Free limit hit. Trying again in {round(wait)} seconds…")
            except openai.NotFoundError as err:
                last_err = err
                log.warning("%s not found: %s", model, err)
                if not can_switch:
                    raise
                self.dead.add(model)
            except (openai.APITimeoutError, openai.APIConnectionError, openai.InternalServerError) as err:
                last_err = err
                log.warning("%s busy or not answering: %r", model, err)
                self.stats.failed(model)
                if self.provider.id == "ollama":
                    raise  # a local server that isn't answering won't start answering by waiting
                self.cooldown[model] = time.monotonic() + (BUSY_COOLDOWN if can_switch else 10.0)
                if can_switch:
                    self.ui.note(f"  {model} is busy.")
            except openai.BadRequestError as err:
                if "signature" in str(err).lower() and not signature_retry:
                    log.warning("Signature problem, retrying with placeholders: %s", err)
                    signature_retry = True
                    self._sign_current_turn()
                    continue
                if model in (getattr(self.provider, "strong_models", ()) or ()) and can_switch:
                    # The strongest model may not take everything (tools, some files): use the others.
                    last_err = err
                    log.warning("%s refused the request, using the other models: %s", model, err)
                    self.dead.add(model)
                    continue
                raise
            else:
                took = time.monotonic() - started
                log.info("Answer from %s in %.1fs", model, took)
                self.stats.answered(model, took)
                if not response.choices:
                    raise RuntimeError("The AI service sent back an empty reply. Try again.")
                return response.choices[0]

    @staticmethod
    def _assistant_dict(message: Any) -> dict:
        # model_dump keeps extra fields such as Gemini's thought signatures on tool calls,
        # which must be sent back unchanged on the next request.
        msg = message.model_dump(exclude_none=True)
        for k in ("refusal", "annotations", "audio", "function_call"):
            msg.pop(k, None)
        msg["role"] = "assistant"
        if not msg.get("tool_calls"):
            msg.pop("tool_calls", None)
        msg.setdefault("content", "")
        return msg

    def _check_answer(self, request: str, draft: str) -> str:
        """One extra request on demanding work: a second look that fixes mistakes and gaps.
        Returns the draft unchanged if it's fine or the check can't be done."""
        self.ui.doing("Double-checking the answer…")
        try:
            choice = self._request([
                {"role": "system", "content": REVIEW_SYSTEM},
                {"role": "user", "content": f"The user asked:\n{request}\n\nDraft answer:\n{draft}"},
            ], strong=True)
        except Stopped:
            raise
        except Exception as err:
            log.warning("Self-check skipped: %r", err)
            return draft
        checked = (choice.message.content or "").strip()
        if (not checked or checked.rstrip(".").upper() == "OK" or choice.finish_reason == "length"
                or len(checked) < len(draft.strip()) * 0.4):
            return draft
        log.info("Self-check improved the answer (%d -> %d chars)", len(draft), len(checked))
        return checked

    def ask_once(self, system: str, text: str, images: list[dict]) -> str:
        """One request outside the conversation, without tools (watch mode, daily report)."""
        content = [{"type": "text", "text": text}, *[self._image_part(b) for b in images]]
        choice = self._request([{"role": "system", "content": system},
                                {"role": "user", "content": content}], effort="low")
        return choice.message.content or ""

    # ---- running the tool calls ----------------------------------------------------------

    def _run_tools(self, tool_calls: list[Any]) -> tuple[list[dict], list[dict]]:
        """Returns (tool messages, image blocks to show the model next)."""
        results: list[dict] = []
        images: list[dict] = []
        previews: list[dict] = []  # rendered 3D previews
        acted = False
        opened = False
        failed = False
        stopped = False
        for call in tool_calls:
            name = call.function.name
            out = {"role": "tool", "tool_call_id": call.id}
            try:
                args = json.loads(call.function.arguments or "{}")
                if not isinstance(args, dict):
                    raise ValueError("arguments must be a JSON object")
            except ValueError as err:
                results.append({**out, "content": f"Error: could not read the arguments: {err}"})
                failed = failed or name == "computer"
                continue

            if name == "computer":
                if self.stop_event.is_set():
                    stopped = True
                if failed or stopped:
                    out["content"] = NOT_EXECUTED if failed else "Not executed: the user stopped this action."
                    results.append(out)
                    continue
                try:
                    action, inp = self._translate(args)
                except ComputerError as err:
                    failed = True
                    results.append({**out, "content": f"Error: {err}"})
                    self.ui.note(f"    ✗ {err}")
                    continue
                desc = (f"{action} {inp.get('text')!r}" + (" in Edge" if inp.get("browser") == "edge" else "")
                        + (" (new window)" if inp.get("new_window") else "")
                        if action in ("open_url", "open_app") else describe_action(action, inp))
                if self.ui.approve_action and action not in ("screenshot", "zoom") \
                        and not self.ui.approve_action(desc):
                    stopped = True
                    results.append({**out, "content": "The user declined this action. Stop and ask them how to proceed."})
                    continue
                if action in ("open_url", "open_app"):
                    refusal = self.watcher.check_open(inp.get("text", ""))
                    if refusal:
                        self.ui.note(f"  · skipped {desc}: already opened")
                        results.append({**out, "content": refusal})
                        failed = True  # run nothing else from this reply
                        continue
                self.ui.doing(plain_step(action, inp))
                self.watcher.action(action, inp)
                try:
                    opened = opened or action in ("open_url", "open_app")
                    if action == "open_url":
                        value = open_url(inp.get("text", ""), inp.get("browser"), inp.get("new_window", False))
                    elif action == "open_app":
                        value = open_app(inp.get("text", ""))
                    else:
                        value = self.computer.run(action, inp)
                except pyautogui.FailSafeException:
                    raise
                except TakenOver as err:
                    failed = acted = True  # a fresh screenshot goes back with the answer
                    out["content"] = wait_for_mouse(self.ui, self.computer, self.stop_event, err)
                except (ComputerError, ValueError, TypeError) as err:
                    failed = True
                    out["content"] = f"Error: {err}"
                    self.ui.note(f"    ✗ {err}")
                except Exception as err:  # display locked, permission missing, etc.
                    failed = True
                    out["content"] = f"Error: {type(err).__name__}: {err}"
                else:
                    if isinstance(value, list):  # screenshot or zoom
                        images = value
                        if action == "screenshot":
                            self.watcher.screen(image_fingerprint(value), acted=False)
                        out["content"] = ("Zoomed image attached below." if action == "zoom"
                                          else "Screenshot attached below.")
                    else:
                        out["content"] = value
                        if action not in NO_IMAGE_ACTIONS:
                            acted = True
                results.append(out)
            elif name == "confirm_with_user":
                approved, note = self.ui.confirm(str(args.get("action", "")), str(args.get("details", "")))
                verdict = "approved" if approved else "denied"
                results.append({**out, "content": verdict + (f". User note: {note}" if note else "")})
            elif name == "research":
                self.ui.doing(plain_lookup(args))
                results.append({**out, "content": knowledge.run(args)})
            elif name == "use_skill":
                self.ui.doing(f"Using my {args.get('name', '')} skill…")
                results.append({**out, "content": skills.use_skill(args)})
            elif name == "save_file":
                self.ui.doing(f"Saving {args.get('name', 'a file')}…")
                value = skills.save_file(args)
                self.ui.note(f"  💾 {value}")
                results.append({**out, "content": value})
            elif name in ("play_chess", "chess_engine"):
                results.append({**out, "content": run_chess_tool(self.ui, name, args)})
            elif name == "task_plan":
                results.append({**out, "content": run_plan_tool(self.ui, self.plan, args)})
            elif name == "blender":
                text, image = run_blender_tool(self.ui, args, self.stop_event)
                if image:
                    previews.append(image)
                    text += " (The picture is in the next message.)"
                results.append({**out, "content": text})
            elif name == "alpaca":
                results.append({**out, "content": run_alpaca_tool(self.ui, args)})
                acted = acted or args.get("action") in ("type_password", "hand_over")
            elif name == "memory" and self.memory:
                value = self.memory.run(args)
                self.ui.note(f"  🧠 {value}")
                results.append({**out, "content": value})
            else:
                results.append({**out, "content": f"Error: unknown tool {name!r}. Use computer, confirm_with_user, research or memory."})

        if any(c.function.name == "computer" for c in tool_calls):
            self.watcher.step_result(failed)
        if acted and not stopped:
            low, high = SETTLE_OPEN if opened else SETTLE
            self.computer.settle(low, high)
            try:
                images = self.computer.screenshot()
                self.watcher.screen(image_fingerprint(images), acted=True)
            except Exception as err:
                self.ui.note(f"    ✗ Could not take a screenshot: {err}")
        self.images_label = None
        if previews:
            # A 3D preview is shown as the screen would be; with a screenshot too, both go.
            self.images_label = "The rendered preview:" if not images else "The screen, then the rendered preview:"
            images = images + previews
        return results, images

    # ---- one user turn -------------------------------------------------------------------

    def _media_models(self) -> list[str]:
        if self.provider.id == "gemini":
            return [m for m in self._models() if m not in self.dead] or list(files.MEDIA_MODELS)
        return list(files.MEDIA_MODELS)

    def _describe(self, att, question: str) -> str:
        """Gemini watches or reads one file. On the Gemini service this shares the request pacing."""
        def run() -> str:
            return files.describe_with_gemini(att, question, self.media_key, self._media_models(), self.ui.doing)
        if self.provider.id != "gemini":
            return run()
        with self.request_lock:
            self.call_times.setdefault("media", []).append(time.monotonic())
            return run()

    def _attachments(self, paths: list, question: str) -> list[dict]:
        parts, problems = files.prepare(
            paths, question, pdf_native=False, media_key=self.media_key, status=self.ui.doing,
            describe=lambda att: self._describe(att, question))
        for problem in problems:
            self.ui.note(f"  ✗ {problem}")
        out = []
        for part in parts:
            if part["type"] == "image":
                part = self._image_part(part)
                self.keep_parts.add(id(part))
            out.append(part)
        return out

    def handle(self, user_text: str, attachments: list | None = None) -> None:
        fresh = not self.messages
        if fresh:
            self.messages.append(self._system())
        self.stop_event.clear()
        attached = self._attachments(attachments, user_text) if attachments else []
        if self.stop_event.is_set():
            raise Stopped()
        # Send the current screen with the request, so the model needn't spend a request asking.
        try:
            raw = self.computer.screenshot()
        except Exception as err:
            log.warning("No screenshot for the request: %r", err)
            raw = []
        shot = [self._image_part(b) for b in raw]
        self.watcher.max_steps = self.max_steps
        self.watcher.start_task(image_fingerprint(raw))
        remembered = self.memory.note() if (fresh and self.memory) else ""
        # A follow-up such as "make it more realistic" belongs to the demanding task before it.
        if is_demanding(user_text, attachments):
            self.hard, self.hard_follow_ups = True, 3
        elif self.hard_follow_ups > 0 and not fresh:
            self.hard, self.hard_follow_ups = True, self.hard_follow_ups - 1
        else:
            self.hard = False
        text = f"{user_text}\n\n{task_context(self.aside)}" + (f"\n\n{remembered}" if remembered else "")
        if self.hard:
            text += f"\n\n{DEMANDING_NOTE}"
        self.aside = None
        self.task_index = len(self.messages)
        if shot:
            label = [{"type": "text", "text": "The screen now:"}] if attached else []
            content = [{"type": "text", "text": text}, *attached, *label, *shot]
        else:
            content = [{"type": "text", "text": text}, *attached] if attached else text
        self.messages.append({"role": "user", "content": content})
        used_screen = False
        if not self.plan.unfinished:
            self.plan.reset()
        self.plan.extensions = 0
        limit, step = self.max_steps, -1
        while step + 1 < limit:
            step += 1
            limit = extend_for_plan(self.ui, self.plan, self.watcher, step, limit, self.max_steps,
                                    WRAP_UP_STEPS)
            if self.stop_event.is_set():
                raise Stopped()
            self._prune_old_screenshots()
            self._prune_old_lookups()
            self.ui.doing("Thinking…" if step == 0 else (
                self.plan.status() if self.plan.unfinished else "Checking the result…"))
            choice = self._request()
            message = choice.message
            self.messages.append(self._assistant_dict(message))
            calls = message.tool_calls or []
            reply = message.content or ""
            if (not calls and self.hard and self.self_check and not used_screen
                    and choice.finish_reason != "length" and len(reply.strip()) >= 150):
                reply = self._check_answer(user_text, reply)
                self.messages[-1]["content"] = reply
            if reply:
                self.ui.say(reply.rstrip() + "\n")

            if any(c.function.name == "computer" for c in calls):
                used_screen = True
            if not calls:
                if choice.finish_reason == "length":
                    self.ui.note("The reply hit the length limit.")
                elif choice.finish_reason == "content_filter":
                    self.ui.note("The AI service declined this request.")
                return

            results, images = self._run_tools(calls)
            self.messages.extend(results)
            self.watcher.step(step + 1)
            notes = self.watcher.take_notes()
            if images:
                label = self.images_label or ("The screen now:" if len(images) == 1 else "Images:")
                self.messages.append({"role": "user", "content": [
                    {"type": "text", "text": f"{notes}\n\n{label}" if notes else label},
                    *[self._image_part(b) for b in images],
                ]})
            elif notes:
                self.messages.append({"role": "user", "content": notes})
            if self.stop_event.is_set():
                raise Stopped()
        self.ui.note(f"Stopped after {limit} steps. Say 'continue' to keep going.")

    def interrupted(self) -> None:
        """After Stop or an error mid-turn, make the history valid again."""
        if not self.messages:
            return
        last = self.messages[-1]
        if last["role"] == "user" and len(self.messages) - 1 == self.task_index:
            self.messages.pop()  # no reply yet: drop the unanswered request
        elif last["role"] == "assistant" and last.get("tool_calls"):
            for call in last["tool_calls"]:
                self.messages.append({"role": "tool", "tool_call_id": call["id"],
                                      "content": "Not executed: the user interrupted."})
        if len(self.messages) == 1:  # only the system prompt left
            self.messages.clear()
