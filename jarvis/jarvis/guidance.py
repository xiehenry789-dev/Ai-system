"""Small, free nudges that help the model decide well, shared by every AI service.

None of these makes an extra request to the AI service: they add a line of text to messages that
are being sent anyway. That keeps the free Gemini quota intact while giving the model facts it
would otherwise have to guess or spend a request finding out:

- what time it is and which window is in front when a task starts;
- that the screen did not change after its actions (so it doesn't assume they worked);
- that it is repeating the same action, or failing again and again (so it changes approach);
- that it is close to the step limit (so it wraps up and reports instead of being cut off).
"""

from __future__ import annotations

import hashlib
import json
import re
import sys
import time
from dataclasses import dataclass, field

REPEAT_LIMIT = 3  # the same action this many times in a row gets a warning
FAILURE_LIMIT = 2  # this many failed steps in a row gets a warning
WRAP_UP_STEPS = 4  # with this many steps left, the model is asked to wrap up
MAX_OPENS = 2  # the same website or app is opened at most this many times in one task


def foreground_window_title() -> str | None:
    """The title of the window in front, on Windows. None elsewhere or if it can't be read."""
    if sys.platform != "win32":
        return None
    try:
        import ctypes

        user32 = ctypes.windll.user32  # type: ignore[attr-defined]
        hwnd = user32.GetForegroundWindow()
        if not hwnd:
            return None
        length = user32.GetWindowTextLengthW(hwnd)
        buf = ctypes.create_unicode_buffer(length + 1)
        user32.GetWindowTextW(hwnd, buf, length + 1)
        return buf.value.strip() or None
    except Exception:
        return None


def task_context(aside: str | None = None) -> str:
    """One line of facts for the start of a task. Sent with the user's message, not in the system
    prompt, so the prompt cache stays warm. `aside` is what watch mode last said to the user."""
    now = time.localtime()
    parts = [f"Local time: {time.strftime('%A %d %B %Y, %H:%M', now)}"]
    title = foreground_window_title()
    if title:
        parts.append(f"window in front: {title[:120]!r}")
    if aside:
        parts.append(f"since the last message, watch mode said to the user: {aside!r}")
    return "[JARVIS context: " + "; ".join(parts) + "]"


def image_fingerprint(blocks: list[dict] | None) -> str | None:
    """A short hash of a screenshot's image data, to tell whether the screen changed."""
    if not blocks:
        return None
    try:
        data = blocks[0]["source"]["data"]
    except (KeyError, IndexError, TypeError):
        return None
    return hashlib.sha1(data.encode() if isinstance(data, str) else data).hexdigest()


def target_key(text: str) -> str:
    """'https://www.YouTube.com/' and 'youtube.com' -> 'youtube.com'; 'Notepad ' -> 'notepad'."""
    t = (text or "").strip().lower()
    t = re.sub(r"^[a-z]+://", "", t)
    t = re.sub(r"^www\.", "", t)
    return t.rstrip("/")


def action_key(name: str, inp: dict) -> str:
    """A stable key for 'the same action', ignoring argument order."""
    try:
        return name + json.dumps(inp, sort_keys=True, default=str)
    except Exception:
        return name + repr(inp)


@dataclass
class Watcher:
    """Watches one task's actions and produces short notes for the model."""

    max_steps: int = 60
    last_action: str | None = None
    repeats: int = 0
    failures: int = 0
    last_screen: str | None = None
    notes: list[str] = field(default_factory=list)
    opened: dict = field(default_factory=dict)  # website or app -> times opened in this task

    def start_task(self, screen: str | None = None) -> None:
        self.last_action, self.repeats, self.failures = None, 0, 0
        self.last_screen = screen
        self.notes = []
        self.opened = {}

    def check_open(self, target: str) -> str | None:
        """Call before opening a website or app. Returns why it must not run, or None to go ahead.

        A model that doesn't notice its page already opened tends to open it again and again in
        different ways, which piles up windows. The second time gets a warning, the third is
        refused."""
        key = target_key(target)
        if not key:
            return None
        count = self.opened.get(key, 0)
        if count >= MAX_OPENS:
            return (f"Not executed: {target!r} was already opened {count} times in this task, so it is "
                    "almost certainly open now. Look at the screenshot. If it is showing, the task is "
                    "done: stop and tell the user. If it really isn't, stop and tell the user what you "
                    "see instead of trying again.")
        self.opened[key] = count + 1
        if count:
            self.notes.append(
                f"You opened {target!r} earlier in this task too. Check the screen before doing "
                "anything else: if it's showing, the task is done, so stop and report. Don't open it "
                "a third time.")
        return None

    # ---- recording -------------------------------------------------------------------------

    def action(self, name: str, inp: dict) -> None:
        if name in ("screenshot", "zoom", "cursor_position", "wait"):
            return
        if name == "type":  # typing an address it already opened counts as opening it again
            typed = str(inp.get("text") or "").lower()
            for key in self.opened:
                if "." in key and key in typed:
                    self.opened[key] += 1
                    self.notes.append(
                        f"You are typing {key!r}, which you already opened in this task. If it is on "
                        "the screen, the task is done: stop and tell the user.")
                    break
        key = action_key(name, inp)
        self.repeats = self.repeats + 1 if key == self.last_action else 1
        self.last_action = key
        if self.repeats >= REPEAT_LIMIT:
            self.notes.append(
                f"You have now done the same action ({name}) {self.repeats} times in a row. It is "
                "probably not working. Look carefully at the screen and try a different approach, "
                "or stop and tell the user what is wrong.")

    def step_result(self, failed: bool) -> None:
        self.failures = self.failures + 1 if failed else 0
        if self.failures >= FAILURE_LIMIT:
            self.notes.append(
                f"{self.failures} steps in a row have failed. Don't keep trying the same thing: "
                "change approach once more, or stop and explain to the user what went wrong.")

    def screen(self, fingerprint: str | None, acted: bool) -> None:
        """Call with each new screenshot taken after actions."""
        if fingerprint and acted and fingerprint == self.last_screen:
            self.notes.append(
                "The screen looks exactly the same as before your last actions. They may not have "
                "worked, or the app may still be loading. Check before you go on, and don't assume "
                "the step succeeded.")
        if fingerprint:
            self.last_screen = fingerprint

    def step(self, step: int) -> None:
        """Call before each request, with the 0-based step number."""
        left = self.max_steps - step
        if left == WRAP_UP_STEPS:
            self.notes.append(
                f"Only {left} steps are left for this request. Finish the current step if it is "
                "nearly done, then stop and report where things stand and what is left to do.")

    # ---- reading ---------------------------------------------------------------------------

    def take_notes(self) -> str | None:
        """All notes since the last call, as one text, or None."""
        if not self.notes:
            return None
        text = "[JARVIS note: " + " ".join(dict.fromkeys(self.notes)) + "]"
        self.notes = []
        return text


# ---- saying what JARVIS is doing, in plain words ---------------------------------------------

def _host(url: str) -> str:
    t = target_key(url)
    return t.split("/")[0] or url


def _keys(text: str) -> str:
    return "+".join(p.strip().capitalize() if len(p.strip()) > 1 else p.strip().upper()
                    for p in str(text or "").split("+") if p.strip())


def plain_step(name: str, inp: dict) -> str:
    """'Opening youtube.com…', 'Typing "hello"…' and so on, for the chat and the status bar."""
    inp = inp or {}
    text = str(inp.get("text") or "")
    if name == "open_url":
        where = " in a new window" if inp.get("new_window") else ""
        return f"Opening {_host(text)}{where}…"
    if name == "open_app":
        return f"Starting {text}…"
    if name == "type":
        shown = text if len(text) <= 40 else text[:37] + "…"
        return f"Typing “{shown}”…"
    if name in ("key", "hold_key"):
        return f"Pressing {_keys(text)}…"
    if name == "scroll":
        return f"Scrolling {inp.get('scroll_direction') or 'down'}…"
    if name in ("left_click", "double_click", "triple_click", "right_click", "middle_click"):
        kind = {"left_click": "Clicking", "double_click": "Double-clicking",
                "triple_click": "Selecting a line", "right_click": "Right-clicking",
                "middle_click": "Middle-clicking"}[name]
        return f"{kind}{' with ' + _keys(text) if text else ''}…"
    if name == "left_click_drag":
        return "Dragging…"
    if name == "mouse_move":
        return "Moving the mouse…"
    if name == "zoom":
        return "Taking a closer look…"
    if name == "screenshot":
        return "Looking at the screen…"
    if name == "wait":
        return "Waiting for the screen to catch up…"
    return f"{name.replace('_', ' ').capitalize()}…"


def plain_lookup(args: dict) -> str:
    args = args or {}
    action = args.get("action")
    query = str(args.get("query") or "")[:60]
    part = args.get("part")
    more = f" (part {part})" if part and part != 1 else ""
    if action == "search_web":
        return f"Searching the web for “{query}”…"
    if action == "read_page":
        return f"Reading {_host(str(args.get('url') or query))}{more}…"
    if action == "wikipedia":
        return f"Looking up “{query}” on Wikipedia{more}…"
    if action == "find_books":
        return f"Looking for books: “{query}”…"
    if action == "read_book":
        return f"Reading book #{args.get('book_id')}{more}…"
    return "Looking something up…"
