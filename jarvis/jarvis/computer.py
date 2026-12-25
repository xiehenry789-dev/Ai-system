"""Screen capture and input on the local machine, for the computer_toolset_20260801 member tools.

Coordinates Claude sends are in the pixel space of the screenshots we return. Screenshots are
resized to fit the model's image limits, so every coordinate is scaled back to the screen's
own (logical) coordinate space before the mouse moves.
"""

from __future__ import annotations

import base64
import io
import math
import sys
import time
from contextlib import nullcontext
from typing import Any, Callable

import mss
import pyautogui
from PIL import Image

# Moving the mouse into a screen corner raises pyautogui.FailSafeException: an emergency stop.
pyautogui.FAILSAFE = True
pyautogui.PAUSE = 0.05

# High-resolution image tier (Claude 4.7 and later models).
MAX_EDGE = 2576
MAX_VISUAL_TOKENS = 4784

MODIFIERS = {"shift", "ctrl", "alt", "super"}

# xdotool-style key names Claude uses -> pyautogui key names.
KEY_NAMES = {
    "return": "enter",
    "enter": "enter",
    "kp_enter": "enter",
    "escape": "esc",
    "esc": "esc",
    "backspace": "backspace",
    "delete": "delete",
    "tab": "tab",
    "space": "space",
    "up": "up",
    "down": "down",
    "left": "left",
    "right": "right",
    "home": "home",
    "end": "end",
    "page_up": "pageup",
    "prior": "pageup",
    "page_down": "pagedown",
    "next": "pagedown",
    "insert": "insert",
    "ctrl": "ctrl",
    "control": "ctrl",
    "control_l": "ctrl",
    "control_r": "ctrl",
    "shift": "shift",
    "shift_l": "shift",
    "shift_r": "shift",
    "alt": "alt",
    "alt_l": "alt",
    "alt_r": "alt",
    "option": "option",
    "super": "win",
    "super_l": "win",
    "super_r": "win",
    "win": "win",
    "meta": "win",
    "cmd": "command",
    "command": "command",
    "caps_lock": "capslock",
    "print": "printscreen",
    "minus": "-",
    "plus": "+",
    "equal": "=",
    "comma": ",",
    "period": ".",
    "slash": "/",
    "backslash": "\\",
    "semicolon": ";",
    "apostrophe": "'",
    "grave": "`",
    "bracketleft": "[",
    "bracketright": "]",
}


class ComputerError(Exception):
    """An action that could not run; reported to Claude as an is_error tool result."""


def resized_size(width: int, height: int, max_edge: int = MAX_EDGE, max_tokens: int = MAX_VISUAL_TOKENS) -> tuple[int, int]:
    """The largest aspect-preserving size that fits the model's image limits."""

    def fits(w: int, h: int) -> bool:
        return (
            math.ceil(w / 28) * 28 <= max_edge
            and math.ceil(h / 28) * 28 <= max_edge
            and math.ceil(w / 28) * math.ceil(h / 28) <= max_tokens
        )

    if fits(width, height):
        return width, height
    if height > width:
        h, w = resized_size(height, width, max_edge, max_tokens)
        return w, h
    aspect = width / height
    lo, hi = 1, width
    while lo + 1 < hi:
        mid = (lo + hi) // 2
        if fits(mid, max(round(mid / aspect), 1)):
            lo = mid
        else:
            hi = mid
    return lo, max(round(lo / aspect), 1)


def to_pyautogui_key(name: str) -> str:
    key = name.strip()
    mapped = KEY_NAMES.get(key.lower())
    if mapped:
        return mapped
    if len(key) == 1:
        return key.lower() if key.isalpha() else key
    lowered = key.lower()
    if lowered.startswith("f") and lowered[1:].isdigit():
        return lowered
    if lowered in pyautogui.KEYBOARD_KEYS:
        return lowered
    if "click" in lowered:
        raise ComputerError(f"{name!r} is a mouse action, not a key. To click while holding a key, "
                            "use the click action with the key held, e.g. left_click with text 'shift'.")
    raise ComputerError(f"Unknown key name: {name!r}")


def parse_combo(text: str) -> list[str]:
    parts = [p for p in text.split("+") if p.strip()]
    if not parts:
        raise ComputerError("Empty key name")
    return [to_pyautogui_key(p) for p in parts]


def type_text(text: str) -> None:
    """Type text, any alphabet and emoji included. On Windows the characters are sent directly, in
    one go for short pieces, so long text appears at once instead of key by key."""
    if sys.platform != "win32":
        pyautogui.write(text, interval=0.01)
        return
    import ctypes
    from ctypes import wintypes

    class KEYBDINPUT(ctypes.Structure):
        _fields_ = [("wVk", wintypes.WORD), ("wScan", wintypes.WORD), ("dwFlags", wintypes.DWORD),
                    ("time", wintypes.DWORD), ("dwExtraInfo", ctypes.c_size_t)]

    class MOUSEINPUT(ctypes.Structure):  # the largest member, so INPUT gets the size Windows expects
        _fields_ = [("dx", wintypes.LONG), ("dy", wintypes.LONG), ("mouseData", wintypes.DWORD),
                    ("dwFlags", wintypes.DWORD), ("time", wintypes.DWORD), ("dwExtraInfo", ctypes.c_size_t)]

    class UNION(ctypes.Union):
        _fields_ = [("ki", KEYBDINPUT), ("mi", MOUSEINPUT)]

    class INPUT(ctypes.Structure):
        _fields_ = [("type", wintypes.DWORD), ("u", UNION)]

    KEYUP, UNICODE, VK = 0x2, 0x4, {"\n": 0x0D, "\t": 0x09}
    send = ctypes.WinDLL("user32", use_last_error=True).SendInput
    send.argtypes = (wintypes.UINT, ctypes.POINTER(INPUT), ctypes.c_int)
    send.restype = wintypes.UINT

    events = []
    for ch in text.replace("\r\n", "\n").replace("\r", "\n"):
        if ch in VK:
            keys = [(VK[ch], 0, 0)]
        else:
            raw = ch.encode("utf-16-le")  # an emoji is two units
            keys = [(0, int.from_bytes(raw[i:i + 2], "little"), UNICODE) for i in range(0, len(raw), 2)]
        for up in (0, KEYUP):
            events += [INPUT(1, UNION(ki=KEYBDINPUT(vk, scan, flags | up, 0, 0))) for vk, scan, flags in keys]
    for i in range(0, len(events), 40):  # small batches: slow apps drop keys from very long ones
        batch = events[i:i + 40]
        if send(len(batch), (INPUT * len(batch))(*batch), ctypes.sizeof(INPUT)) != len(batch):
            raise ComputerError("Windows blocked the typing. The app in front may be running as administrator.")
        time.sleep(0.01)


class Computer:
    def __init__(self, max_edge: int = MAX_EDGE, max_tokens: int = MAX_VISUAL_TOKENS,
                 image_format: str = "PNG") -> None:
        self.screen_w, self.screen_h = pyautogui.size()  # logical coordinates the mouse uses
        self.max_edge, self.max_tokens = max_edge, max_tokens
        self.image_format = image_format  # "PNG", or "JPEG" for smaller uploads
        self.image_w, self.image_h = resized_size(self.screen_w, self.screen_h, max_edge, max_tokens)
        self._sct = mss.MSS() if hasattr(mss, "MSS") else mss.mss()
        # Called just before each action with (kind, x, y): the desktop robot walks over to show
        # it. kind is click, drag, move, scroll, type or key; x and y are screen coordinates or
        # None. It may wait a moment for the robot to arrive. Any error in it is ignored.
        self.on_target: Callable[[str, int | None, int | None], None] | None = None
        self.takeover: Any = None  # takeover.Takeover: your hand on the mouse stops JARVIS's
        self.guard: Any = None  # guard.Guard: a second check on Send, Buy, Delete and the like

    def _hands(self):
        """Around the moment of an action: raises instead of acting if you have the mouse."""
        return self.takeover.acting() if self.takeover else nullcontext()

    def _show(self, kind: str, x: int | None = None, y: int | None = None) -> None:
        if self.on_target:
            try:
                self.on_target(kind, x, y)
            except Exception:
                pass  # showing the action must never stop the action

    # ---- coordinates -------------------------------------------------------------------

    def to_screen(self, coordinate: Any) -> tuple[int, int]:
        if not (isinstance(coordinate, (list, tuple)) and len(coordinate) == 2):
            raise ComputerError(f"coordinate must be [x, y], got {coordinate!r}")
        x, y = coordinate
        if not (0 <= x <= self.image_w and 0 <= y <= self.image_h):
            raise ComputerError(
                f"coordinate {coordinate} is outside the screenshot ({self.image_w}x{self.image_h})"
            )
        sx = round(x * self.screen_w / self.image_w)
        sy = round(y * self.screen_h / self.image_h)
        return min(sx, self.screen_w - 1), min(sy, self.screen_h - 1)

    def to_image(self, sx: int, sy: int) -> tuple[int, int]:
        return round(sx * self.image_w / self.screen_w), round(sy * self.image_h / self.screen_h)

    # ---- capture -----------------------------------------------------------------------

    def _grab(self) -> Image.Image:
        monitor = self._sct.monitors[1]  # primary display
        shot = self._sct.grab(monitor)
        return Image.frombytes("RGB", shot.size, shot.bgra, "raw", "BGRX")

    def _image_block(self, img: Image.Image) -> dict:
        buf = io.BytesIO()
        if self.image_format == "JPEG":
            img.convert("RGB").save(buf, format="JPEG", quality=80)
        else:
            img.save(buf, format="PNG", optimize=True)
        return {
            "type": "image",
            "source": {
                "type": "base64",
                "media_type": f"image/{self.image_format.lower()}",
                "data": base64.b64encode(buf.getvalue()).decode(),
            },
        }

    def settle(self, min_wait: float = 0.3, max_wait: float = 2.0, step: float = 0.25) -> float:
        """Wait until the screen stops changing (a page has loaded, a window has opened), at least
        min_wait and at most max_wait seconds. Much faster than a fixed long pause when the app is
        quick, and still patient when it's slow. Returns the seconds waited."""
        start = time.monotonic()
        time.sleep(min_wait)
        previous = None
        while True:
            try:
                thumb = self._grab().convert("L").resize((96, 54)).tobytes()
            except Exception:
                break
            if previous is not None:
                diff = sum(abs(a - b) for a, b in zip(thumb, previous))
                if diff / (96 * 54) < 1.5:  # practically still: a blinking cursor is fine
                    break
            previous = thumb
            if time.monotonic() - start + step > max_wait:
                break
            time.sleep(step)
        return time.monotonic() - start

    def screenshot(self) -> list[dict]:
        img = self._grab().resize((self.image_w, self.image_h), Image.LANCZOS)
        return [self._image_block(img)]

    def zoom(self, region: Any) -> list[dict]:
        if not (isinstance(region, (list, tuple)) and len(region) == 4):
            raise ComputerError(f"region must be [x0, y0, x1, y1], got {region!r}")
        x0, y0, x1, y1 = region
        if x1 <= x0 or y1 <= y0:
            raise ComputerError("region must have x1 > x0 and y1 > y0")
        full = self._grab()
        # The capture can be larger than logical coordinates (HiDPI); scale from image space to it.
        fx, fy = full.width / self.image_w, full.height / self.image_h
        crop = full.crop((round(x0 * fx), round(y0 * fy), round(x1 * fx), round(y1 * fy)))
        # Scale the region to fill the usual screenshot size, keeping its aspect ratio.
        scale = min(self.image_w / crop.width, self.image_h / crop.height)
        w, h = resized_size(max(1, round(crop.width * scale)), max(1, round(crop.height * scale)),
                            self.max_edge, self.max_tokens)
        return [self._image_block(crop.resize((w, h), Image.LANCZOS))]

    # ---- input -------------------------------------------------------------------------

    def _with_modifiers(self, modifiers: str | None, action) -> None:
        keys = parse_combo(modifiers) if modifiers else []
        for k in keys:
            pyautogui.keyDown(k)
        try:
            action()
        finally:
            for k in reversed(keys):
                pyautogui.keyUp(k)

    def _click(self, inp: dict, button: str, clicks: int) -> str:
        at = None
        if "coordinate" in inp and inp["coordinate"] is not None:
            at = self.to_screen(inp["coordinate"])
            self._show("click", *at)
        else:
            self._show("click", *pyautogui.position())
        if self.guard:
            self.guard.before_click(*(at or pyautogui.position()))

        def act() -> None:
            if at is not None:
                pyautogui.click(x=at[0], y=at[1], clicks=clicks, interval=0.08, button=button)
            else:
                pyautogui.click(clicks=clicks, interval=0.08, button=button)

        with self._hands():
            self._with_modifiers(inp.get("text"), act)
        return "OK"

    def run(self, name: str, inp: dict) -> str | list[dict]:
        """Run one member tool. Returns text or image content for the tool_result."""
        if name == "screenshot":
            return self.screenshot()
        if name == "zoom":
            return self.zoom(inp.get("region"))
        if name == "left_click":
            return self._click(inp, "left", 1)
        if name == "right_click":
            return self._click(inp, "right", 1)
        if name == "middle_click":
            return self._click(inp, "middle", 1)
        if name == "double_click":
            return self._click(inp, "left", 2)
        if name == "triple_click":
            return self._click(inp, "left", 3)
        if name == "left_click_drag":
            sx, sy = self.to_screen(inp.get("start_coordinate"))
            ex, ey = self.to_screen(inp.get("coordinate"))
            self._show("drag", sx, sy)

            def drag() -> None:
                pyautogui.moveTo(sx, sy)
                pyautogui.dragTo(ex, ey, duration=0.4, button="left")

            with self._hands():
                self._with_modifiers(inp.get("text"), drag)
            return "OK"
        if name == "mouse_move":
            x, y = self.to_screen(inp.get("coordinate"))
            self._show("move", x, y)
            with self._hands():
                pyautogui.moveTo(x, y, duration=0.1)
            return "OK"
        if name == "left_mouse_down":
            with self._hands():
                pyautogui.mouseDown(button="left")
            return "OK"
        if name == "left_mouse_up":
            pyautogui.mouseUp(button="left")
            return "OK"
        if name == "cursor_position":
            sx, sy = pyautogui.position()
            x, y = self.to_image(sx, sy)
            return f"[{x}, {y}]"
        if name == "scroll":
            direction = inp.get("scroll_direction")
            amount = int(inp.get("scroll_amount", 3))
            if direction not in ("up", "down", "left", "right"):
                raise ComputerError(f"scroll_direction must be up, down, left or right, got {direction!r}")

            at = self.to_screen(inp["coordinate"]) if inp.get("coordinate") is not None else None
            self._show("scroll", *(at or pyautogui.position()))

            def act() -> None:
                if at is not None:
                    pyautogui.moveTo(*at)
                if direction == "up":
                    pyautogui.scroll(amount)
                elif direction == "down":
                    pyautogui.scroll(-amount)
                elif direction == "left":
                    pyautogui.hscroll(-amount)
                else:
                    pyautogui.hscroll(amount)

            with self._hands():
                self._with_modifiers(inp.get("text"), act)
            return "OK"
        if name == "type":
            text = inp.get("text")
            if not isinstance(text, str):
                raise ComputerError("type needs a text string")
            self._show("type")
            with self._hands():
                type_text(text)
            return "OK"
        if name == "key":
            keys = parse_combo(str(inp.get("text", "")))
            repeat = max(1, min(int(inp.get("repeat", 1)), 100))
            self._show("key")
            if self.guard:
                self.guard.before_key(keys)
            with self._hands():
                for _ in range(repeat):
                    pyautogui.hotkey(*keys)
            return "OK"
        if name == "hold_key":
            keys = parse_combo(str(inp.get("text", "")))
            duration = max(0.0, min(float(inp.get("duration", 0.5)), 300.0))
            with self._hands():
                for k in keys:
                    pyautogui.keyDown(k)
                try:
                    time.sleep(duration)
                finally:
                    for k in reversed(keys):
                        pyautogui.keyUp(k)
            return "OK"
        if name == "wait":
            time.sleep(max(0.0, min(float(inp.get("duration", 1)), 300.0)))
            return "OK"
        raise ComputerError(f"Unsupported computer action: {name}")


def describe_action(name: str, inp: dict) -> str:
    """A one-line, human-readable description of an action, for logs and approvals."""
    if name in ("type",):
        text = inp.get("text", "")
        shown = text if len(text) <= 80 else text[:77] + "..."
        return f"type {shown!r}"
    if name in ("key", "hold_key"):
        return f"{name} {inp.get('text')}" + (f" x{inp['repeat']}" if inp.get("repeat", 1) != 1 else "")
    if name == "scroll":
        return f"scroll {inp.get('scroll_direction')} {inp.get('scroll_amount')} at {inp.get('coordinate', 'cursor')}"
    if name == "left_click_drag":
        return f"drag {inp.get('start_coordinate')} -> {inp.get('coordinate')}"
    if name == "zoom":
        return f"zoom {inp.get('region')}"
    if name == "wait":
        return f"wait {inp.get('duration')}s"
    if "coordinate" in inp:
        mods = f" with {inp['text']}" if inp.get("text") else ""
        return f"{name} at {inp['coordinate']}{mods}"
    return name
