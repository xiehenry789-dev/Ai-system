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
import re
import threading
import time
from dataclasses import dataclass, field
from typing import Any

import pyautogui

from .agent import CONFIRM_TOOL, NOT_EXECUTED, UI, Stopped
from .computer import Computer, ComputerError, describe_action
from .prompt import SYSTEM_PROMPT

log = logging.getLogger("jarvis")

GRID = 1000
RETRIES = 3  # visible retries after a rate limit, timeout or dropped connection
KEEP_SCREENSHOTS = 2  # older screenshots are removed from the conversation to save the quota
SETTLE_SECONDS = 0.6  # wait after acting so the screenshot shows the result

ACTIONS = [
    "screenshot", "left_click", "double_click", "triple_click", "right_click", "middle_click",
    "mouse_move", "left_click_drag", "scroll", "type", "key", "hold_key", "wait", "zoom",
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
            "area from (x, y) to (x2, y2) enlarged. For clicks, text may hold modifier keys to hold "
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

TOOLS = [COMPUTER_FUNCTION, CONFIRM_FUNCTION]

PROMPT_ADDENDUM = """

# Your tools in this app
- `computer` sees and controls the screen. Point with x and y on a 0-1000 grid over the latest \
screenshot (0,0 is the top-left corner, 1000,1000 the bottom-right). Aim for the center of the \
thing you click.
- After your actions you automatically get a new screenshot. Look at it to check the result \
before the next step. Prefer one or two actions at a time.
- `confirm_with_user` asks the user before a consequential action (see the list above). Call it \
on its own, and wait for its answer before the committing click or key press.
- When the task is done, or you need the user, reply in plain text without calling a tool.
"""

# Effort in the app -> reasoning_effort for Gemini's OpenAI-compatible API.
REASONING = {"low": "low", "medium": "medium", "high": "high", "xhigh": "high", "max": "high"}

NO_IMAGE_ACTIONS = {"wait", "cursor_position"}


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

    def _prune_old_screenshots(self) -> None:
        seen = 0
        for msg in reversed(self.messages):
            if msg.get("role") != "user" or not isinstance(msg.get("content"), list):
                continue
            if not any(p.get("type") == "image_url" for p in msg["content"]):
                continue
            seen += 1
            if seen > KEEP_SCREENSHOTS:
                msg["content"] = [p if p.get("type") != "image_url"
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
    def _retry_delay(err: Exception, attempt: int) -> float | None:
        """Seconds to wait before retrying a rate-limited request, or None if retrying is pointless."""
        text = str(err)
        if "limit: 0" in text:
            return None  # this model has no free quota at all
        if re.search(r"per ?day", text, re.I):
            return None  # the daily free limit is used up
        m = re.search(r"retry(?:Delay)?\D{0,12}?(\d+(?:\.\d+)?)\s*s", text, re.I)
        delay = float(m.group(1)) + 1 if m else 15.0 * (attempt + 1)
        return min(delay, 65.0)

    def _request(self):
        import openai

        extra: dict = {}
        if self.provider.id == "gemini":
            extra["reasoning_effort"] = REASONING.get(self.effort, "medium")
        label = self.provider.name.split(" –")[0]
        for attempt in range(RETRIES + 1):
            if self.stop_event.is_set():
                raise Stopped()
            started = time.monotonic()
            log.info("Request %d to %s (%s), %d messages", attempt + 1, label, self.model, len(self.messages))
            try:
                response = self.client.chat.completions.create(
                    model=self.model,
                    messages=self.messages,
                    tools=TOOLS,
                    tool_choice="auto",
                    **extra,
                )
            except openai.RateLimitError as err:
                log.warning("Rate limited: %s", err)
                delay = self._retry_delay(err, attempt)
                if delay is None or attempt == RETRIES:
                    raise
                self.ui.note(f"  {label}'s free limit was hit. Trying again in {round(delay)} seconds…")
                self._sleep(delay)
            except (openai.APITimeoutError, openai.APIConnectionError) as err:
                log.warning("No answer from %s: %r", label, err)
                if attempt == RETRIES:
                    raise
                self.ui.note(f"  No answer from {label} yet. Trying again…")
                self._sleep(3)
            except openai.InternalServerError as err:  # 500/503: the service is busy
                log.warning("%s is busy: %s", label, err)
                if attempt == RETRIES:
                    raise
                self.ui.note(f"  {label} is busy. Trying again in 10 seconds…")
                self._sleep(10)
            else:
                log.info("Answer in %.1fs", time.monotonic() - started)
                if not response.choices:
                    raise RuntimeError("The AI service sent back an empty reply. Try again.")
                return response.choices[0]
        raise RuntimeError("unreachable")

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

    # ---- running the tool calls ----------------------------------------------------------

    def _run_tools(self, tool_calls: list[Any]) -> tuple[list[dict], list[dict]]:
        """Returns (tool messages, image blocks to show the model next)."""
        results: list[dict] = []
        images: list[dict] = []
        acted = False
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
                desc = describe_action(action, inp)
                if self.ui.approve_action and action not in ("screenshot", "zoom") \
                        and not self.ui.approve_action(desc):
                    stopped = True
                    results.append({**out, "content": "The user declined this action. Stop and ask them how to proceed."})
                    continue
                self.ui.note(f"  · {desc}")
                try:
                    value = self.computer.run(action, inp)
                except pyautogui.FailSafeException:
                    raise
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
            else:
                results.append({**out, "content": f"Error: unknown tool {name!r}. Use computer or confirm_with_user."})

        if acted and not stopped:
            time.sleep(SETTLE_SECONDS)
            try:
                images = self.computer.screenshot()
            except Exception as err:
                self.ui.note(f"    ✗ Could not take a screenshot: {err}")
        return results, images

    # ---- one user turn -------------------------------------------------------------------

    def handle(self, user_text: str) -> None:
        if not self.messages:
            self.messages.append(self._system())
        self.messages.append({"role": "user", "content": user_text})
        self.stop_event.clear()
        for _ in range(self.max_steps):
            if self.stop_event.is_set():
                raise Stopped()
            self._prune_old_screenshots()
            self.ui.note("  … thinking")
            choice = self._request()
            message = choice.message
            self.messages.append(self._assistant_dict(message))
            if message.content:
                self.ui.say(message.content.rstrip() + "\n")

            calls = message.tool_calls or []
            if not calls:
                if choice.finish_reason == "length":
                    self.ui.note("The reply hit the length limit.")
                elif choice.finish_reason == "content_filter":
                    self.ui.note("The AI service declined this request.")
                return

            results, images = self._run_tools(calls)
            self.messages.extend(results)
            if images:
                self.messages.append({"role": "user", "content": [
                    {"type": "text", "text": "The screen now:" if len(images) == 1 else "Images:"},
                    *[self._image_part(b) for b in images],
                ]})
            if self.stop_event.is_set():
                raise Stopped()
        self.ui.note(f"Stopped after {self.max_steps} steps. Say 'continue' to keep going.")

    def interrupted(self) -> None:
        """After Stop or an error mid-turn, make the history valid again."""
        if not self.messages:
            return
        last = self.messages[-1]
        if last["role"] == "user" and isinstance(last["content"], str):
            self.messages.pop()  # no reply yet: drop the unanswered request
        elif last["role"] == "assistant" and last.get("tool_calls"):
            for call in last["tool_calls"]:
                self.messages.append({"role": "tool", "tool_call_id": call["id"],
                                      "content": "Not executed: the user interrupted."})
        if len(self.messages) == 1:  # only the system prompt left
            self.messages.clear()
