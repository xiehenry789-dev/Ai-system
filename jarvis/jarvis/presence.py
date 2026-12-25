"""JARVIS on the desktop: a small floating orb that's always there, speech bubbles, a quick-ask
box, a global keyboard shortcut, and an optional start with Windows.

- The orb sits in a corner of the screen (drag it anywhere). Its ring shows what JARVIS is doing:
  calm blue when idle, a pulsing amber ring while working, a violet eye while Watch mode is on.
- Click the orb (or press Ctrl+Alt+J anywhere) to ask JARVIS something in a small box. Double-click
  it to open the full window. Right-click it for a menu (open, ask, watch mode, hide, quit).
- JARVIS talks back in a text bubble next to the orb, so no speakers are needed.
- While JARVIS is working, the orb and the bubble let clicks pass straight through them (on
  Windows), so JARVIS can't click its own orb, and they never take focus from the app it's using.

Everything is plain Tkinter and the Windows API through ctypes, so nothing new to install.
"""

from __future__ import annotations

import logging
import os
import subprocess
import sys
import threading
import tkinter as tk
from pathlib import Path
from typing import Callable

log = logging.getLogger("jarvis")

from .living import LivingOrb
from .theme import WATCH  # noqa: F401  (the app imports it from here)
from .theme import (ACCENT, BG, DIM, FG, KEY, LINE, PANEL, PANEL_2, font,
                    rounded_rect)

ORB = 120  # size in pixels
HOTKEY_TEXT = "Ctrl+Alt+J"

# Windows extended window styles
GWL_EXSTYLE, WS_EX_LAYERED, WS_EX_TRANSPARENT, WS_EX_TOOLWINDOW, WS_EX_NOACTIVATE = (
    -20, 0x80000, 0x20, 0x80, 0x8000000)


def _hwnd(win: tk.Misc) -> int | None:
    if sys.platform != "win32":
        return None
    import ctypes

    win.update_idletasks()
    return ctypes.windll.user32.GetParent(win.winfo_id()) or win.winfo_id()


def set_click_through(win: tk.Misc, on: bool, no_activate: bool = True) -> None:
    """Let mouse clicks pass through a window (Windows only; ignored elsewhere)."""
    hwnd = _hwnd(win)
    if not hwnd:
        return
    try:
        import ctypes

        style = ctypes.windll.user32.GetWindowLongW(hwnd, GWL_EXSTYLE)
        style |= WS_EX_LAYERED | WS_EX_TOOLWINDOW | (WS_EX_NOACTIVATE if no_activate else 0)
        style = style | WS_EX_TRANSPARENT if on else style & ~WS_EX_TRANSPARENT
        ctypes.windll.user32.SetWindowLongW(hwnd, GWL_EXSTYLE, style)
    except Exception:
        log.exception("Could not change click-through")


def set_capture_excluded(win: tk.Misc, on: bool) -> None:
    """Leave a window out of screenshots (Windows 10 version 2004 and later; ignored elsewhere),
    so the AI sees the screen as if the window weren't there. People still see it."""
    hwnd = _hwnd(win)
    if not hwnd:
        return
    try:
        import ctypes

        WDA_NONE, WDA_EXCLUDEFROMCAPTURE = 0x0, 0x11
        if not ctypes.windll.user32.SetWindowDisplayAffinity(hwnd, WDA_EXCLUDEFROMCAPTURE if on else WDA_NONE):
            log.info("This version of Windows can't leave JARVIS's window out of screenshots")
    except Exception:
        log.exception("Could not change screenshot exclusion")


class Hotkey:
    """A system-wide keyboard shortcut (Ctrl+Alt+J) on Windows. Calls `on_press` from its own
    thread, so the callback should only post to the app's queue."""

    MOD_ALT, MOD_CONTROL, MOD_NOREPEAT, WM_HOTKEY = 0x1, 0x2, 0x4000, 0x0312

    def __init__(self, on_press: Callable[[], None], key: str = "J") -> None:
        self.on_press, self.key = on_press, key
        self.ok = False
        if sys.platform == "win32":
            threading.Thread(target=self._loop, daemon=True, name="jarvis-hotkey").start()

    def _loop(self) -> None:
        import ctypes
        from ctypes import wintypes

        user32 = ctypes.windll.user32
        if not user32.RegisterHotKey(None, 1, self.MOD_CONTROL | self.MOD_ALT | self.MOD_NOREPEAT,
                                     ord(self.key)):
            log.warning("Could not register the %s shortcut (another app may use it)", HOTKEY_TEXT)
            return
        self.ok = True
        msg = wintypes.MSG()
        while user32.GetMessageW(ctypes.byref(msg), None, 0, 0) > 0:
            if msg.message == self.WM_HOTKEY:
                try:
                    self.on_press()
                except Exception:
                    log.exception("Hotkey handler failed")


class Bubble:
    """A rounded speech bubble next to the orb. Clicks pass through it."""

    WIDTH = 320
    GLIDE_MS = 240

    def __init__(self, root: tk.Tk) -> None:
        self.win = tk.Toplevel(root)
        self.win.withdraw()
        self.win.overrideredirect(True)
        self.win.attributes("-topmost", True)
        self.win.configure(bg=KEY)
        self.rounded = True
        try:
            self.win.attributes("-transparentcolor", KEY)
            self.win.attributes("-alpha", 0.96)
        except tk.TclError:  # no see-through corners here: draw a plain box instead
            self.rounded = False
            self.win.configure(bg=PANEL)
        self.canvas = tk.Canvas(self.win, bg=self.win.cget("bg"), highlightthickness=0, bd=0)
        self.canvas.pack()
        self.text = ""
        self.visible = False
        self._timer: str | None = None
        self.on_speak: Callable[[float], None] | None = None  # the orb ripples while it talks
        self.below = False  # True with the top bar: drop down under it, as wide as the bar
        self.animate = False  # True with the top bar: glide out of the pill and type the words out
        self._jobs: list = []
        self._items: tuple = ()
        self._anchor: tuple | None = None
        self._color = ACCENT
        self.side_fn: Callable[[], str] | None = None  # the robot: which side the bubble goes on
        set_click_through(self.win, True)

    def _paint(self, text: str, color: str) -> tuple[int, int]:
        c = self.canvas
        c.delete("all")
        pad = 14
        item = c.create_text(pad + 2, pad + 16, text=text, fill=FG, font=font(10), anchor="nw",
                             width=self.WIDTH - 2 * pad - 4)
        c.update_idletasks()
        _x0, _y0, _x1, y1 = c.bbox(item)
        w, h = self.WIDTH, y1 + pad
        body = rounded_rect(c, 1, 1, w - 2, h - 2, 14 if self.rounded else 0, fill=PANEL,
                            outline=color, width=1)
        label = c.create_text(pad + 2, pad - 3, text="JARVIS", fill=color, font=font(8, "bold"), anchor="nw")
        c.tag_lower(body)
        c.configure(width=w, height=h)
        self._items = (body, label, item)
        self._color = color
        return w, h

    # -- animation (with the top bar): glide out of the pill, then type the words out quickly --

    def _cancel_anim(self) -> None:
        for job in self._jobs:
            try:
                self.win.after_cancel(job)
            except tk.TclError:
                pass
        self._jobs = []

    def _later(self, ms: int, fn) -> None:
        self._jobs.append(self.win.after(ms, fn))

    def _glide_in(self, start: tuple[int, int, int, int], end: tuple[int, int, int, int], then,
                  out: bool = False) -> None:
        """Grow from the pill's box to the bubble's box. Only the outline shows while it moves."""
        import time as _time

        body, label, item = self._items
        c = self.canvas
        c.itemconfigure(label, state="hidden")
        c.itemconfigure(item, state="hidden")
        t0 = _time.monotonic()

        def frame() -> None:
            p = min(1.0, (_time.monotonic() - t0) * 1000 / self.GLIDE_MS)
            e = 1 - (1 - p) ** 3
            x, y, w, h = (round(a + (b - a) * e) for a, b in zip(start, end))
            w, h = max(w, 8), max(h, 8)
            c.coords(body, *self._rounded_points(1, 1, w - 2, h - 2, min(14, h / 2 - 1)))
            c.configure(width=w, height=h)
            self.win.geometry(f"{w}x{h}+{x}+{y}")
            if p < 1:
                self._later(15, frame)
            else:
                if not out:
                    c.itemconfigure(label, state="normal")
                    c.itemconfigure(item, state="normal")
                then()

        frame()

    @staticmethod
    def _rounded_points(x0, y0, x1, y1, r) -> list[float]:
        r = max(0, min(r, (x1 - x0) / 2, (y1 - y0) / 2))
        return [x0 + r, y0, x1 - r, y0, x1, y0, x1, y0 + r, x1, y1 - r, x1, y1,
                x1 - r, y1, x0 + r, y1, x0, y1, x0, y1 - r, x0, y0 + r, x0, y0]

    def _type_out(self, text: str) -> None:
        """Reveal the reply word by word, fast, like it's being typed. Long replies speed up so
        none takes much more than a second and a half."""
        import re

        item = self._items[2]
        words = re.findall(r"\S+\s*", text)
        per_tick = max(1, len(words) // 70)  # 70 ticks of 20 ms at most
        shown = [0]

        def tick() -> None:
            shown[0] = min(len(words), shown[0] + per_tick)
            self.canvas.itemconfigure(item, text="".join(words[:shown[0]]))
            if shown[0] < len(words):
                self._later(20, tick)

        self.canvas.itemconfigure(item, text="")
        tick()

    def show(self, text: str, anchor: tuple[int, int, int, int], seconds: float | None = None,
             color: str = ACCENT) -> None:
        """Show text beside the orb's box (x, y, w, h). seconds=None keeps it up."""
        text = text.strip()
        if len(text) > 400:
            text = text[:397] + "…"
        self.text = text
        self._cancel_anim()
        w, h = self._paint(text, color)
        ox, oy, ow, oh = anchor
        self._anchor = tuple(anchor)
        sw = self.win.winfo_screenwidth()
        if self.below:
            x, y = max(0, min(ox + (ow - w) // 2, sw - w)), oy + oh + 6
        elif self.side_fn and self.side_fn() == "right" and ox + ow + 10 + w <= sw:
            x, y = ox + ow + 10, max(0, oy + oh // 2 - h // 2)
        else:
            x = ox - w - 10 if ox - w - 10 >= 0 else min(ox + ow + 10, sw - w)
            y = max(0, oy + oh // 2 - h // 2)
        # With the top bar, a spoken reply glides out of the pill and types itself out; status
        # lines (no seconds) just update in place.
        glide = self.animate and self.below and seconds and self.GLIDE_MS > 0
        if glide and not self.visible:
            self.win.geometry(f"{ow}x{oh}+{ox}+{oy}")
            self.win.deiconify()
            self.visible = True
            self.win.lift()
            self._glide_in((ox, oy, ow, oh), (x, y, w, h), lambda: self._type_out(text))
        else:
            self.win.geometry(f"{w}x{h}+{x}+{y}")
            if not self.visible:
                self.win.deiconify()
                self.visible = True
            self.win.lift()
            if glide:  # already showing: just type the new words out
                self._type_out(text)
        if self._timer:
            self.win.after_cancel(self._timer)
            self._timer = None
        if seconds:
            self._timer = self.win.after(int(seconds * 1000), self.hide)
            if self.on_speak:  # a timed bubble is JARVIS talking, not a status line
                self.on_speak(min(seconds, 3 + len(text) / 25))

    def hide(self) -> None:
        if self._timer:
            self.win.after_cancel(self._timer)
            self._timer = None
        self._cancel_anim()
        if not self.visible:
            return
        self.visible = False
        if self.animate and self.below and self._anchor and self._items and self.GLIDE_MS > 0:
            # glide back up into the pill, then go
            try:
                self.win.update_idletasks()
                start = (self.win.winfo_x(), self.win.winfo_y(), self.win.winfo_width(), self.win.winfo_height())
                self._glide_in(start, self._anchor, self.win.withdraw, out=True)
                return
            except tk.TclError:
                pass
        self.win.withdraw()


class QuickAsk:
    """A small box beside the orb to type a request. Enter sends, Esc closes."""

    def __init__(self, root: tk.Tk, on_submit: Callable[[str], None]) -> None:
        self.on_submit = on_submit
        self.win = tk.Toplevel(root)
        self.win.withdraw()
        self.win.overrideredirect(True)
        self.win.attributes("-topmost", True)
        self.win.configure(bg=PANEL, highlightthickness=1, highlightbackground=ACCENT)
        tk.Label(self.win, text="ASK JARVIS", fg=ACCENT, bg=PANEL,
                 font=font(8, "bold")).pack(anchor="w", padx=12, pady=(8, 2))
        field = tk.Frame(self.win, bg=PANEL_2, highlightthickness=1, highlightbackground=LINE)
        field.pack(padx=12, pady=(0, 4))
        self.entry = tk.Entry(field, width=40, bg=PANEL_2, fg=FG, insertbackground=ACCENT, relief="flat",
                              bd=0, font=font(12))
        self.entry.pack(padx=8, pady=6)
        tk.Label(self.win, text="Enter to send  ·  Esc to close", fg=DIM, bg=PANEL,
                 font=font(8)).pack(anchor="e", padx=12, pady=(0, 8))
        self.entry.bind("<Return>", self._submit)
        self.entry.bind("<Escape>", lambda _e: self.hide())
        self.visible = False

    def show(self, anchor: tuple[int, int, int, int]) -> None:
        self.win.update_idletasks()
        w, h = self.win.winfo_reqwidth(), self.win.winfo_reqheight()
        ox, oy, ow, oh = anchor
        x = ox - w - 8 if ox - w - 8 >= 0 else ox + ow + 8
        y = max(0, oy + oh // 2 - h // 2)
        self.win.geometry(f"+{x}+{y}")
        self.win.deiconify()
        self.win.lift()
        self.visible = True
        self.win.after(30, self._focus)

    def _focus(self) -> None:
        try:
            self.win.focus_force()
            self.entry.focus_force()
        except tk.TclError:
            pass

    def hide(self) -> None:
        if self.visible:
            self.win.withdraw()
            self.visible = False

    def _submit(self, _e=None) -> str:
        text = self.entry.get().strip()
        if text:
            self.entry.delete(0, "end")
            self.hide()
            self.on_submit(text)
        return "break"


# ---- dropping files onto a window (Windows) ------------------------------------------------

_drop_hooks: list = []  # keeps the window procedures alive


def enable_file_drop(widget: tk.Misc, on_drop: Callable[[list[str]], None]) -> bool:
    """Let files be dragged from Explorer onto this Tk window. Returns False where unsupported."""
    if sys.platform != "win32":
        return False
    try:
        import ctypes
        from ctypes import wintypes

        user32, shell32 = ctypes.windll.user32, ctypes.windll.shell32
        LRESULT = ctypes.c_ssize_t
        WNDPROC = ctypes.WINFUNCTYPE(LRESULT, wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM)
        set_proc = getattr(user32, "SetWindowLongPtrW", None) or user32.SetWindowLongW
        set_proc.restype = ctypes.c_void_p
        set_proc.argtypes = [wintypes.HWND, ctypes.c_int, ctypes.c_void_p]
        user32.CallWindowProcW.restype = LRESULT
        user32.CallWindowProcW.argtypes = [ctypes.c_void_p, wintypes.HWND, wintypes.UINT,
                                           wintypes.WPARAM, wintypes.LPARAM]
        shell32.DragQueryFileW.argtypes = [ctypes.c_void_p, wintypes.UINT, ctypes.c_wchar_p, wintypes.UINT]
        shell32.DragQueryFileW.restype = wintypes.UINT
        shell32.DragFinish.argtypes = [ctypes.c_void_p]
        shell32.DragAcceptFiles.argtypes = [wintypes.HWND, wintypes.BOOL]
        WM_DROPFILES, GWLP_WNDPROC = 0x0233, -4

        widget.update_idletasks()
        hwnd = widget.winfo_id()
        state: dict = {}

        def proc(h, msg, wparam, lparam):
            if msg == WM_DROPFILES:
                try:
                    count = shell32.DragQueryFileW(wparam, 0xFFFFFFFF, None, 0)
                    paths = []
                    for i in range(count):
                        n = shell32.DragQueryFileW(wparam, i, None, 0) + 1
                        buf = ctypes.create_unicode_buffer(n)
                        shell32.DragQueryFileW(wparam, i, buf, n)
                        paths.append(buf.value)
                    shell32.DragFinish(wparam)
                    on_drop(paths)
                except Exception:
                    log.exception("File drop failed")
                return 0
            return user32.CallWindowProcW(state["old"], h, msg, wparam, lparam)

        callback = WNDPROC(proc)
        state["old"] = set_proc(hwnd, GWLP_WNDPROC, ctypes.cast(callback, ctypes.c_void_p).value)
        shell32.DragAcceptFiles(hwnd, True)
        _drop_hooks.append(callback)
        return True
    except Exception:
        log.exception("Could not turn on file drop")
        return False


class Orb:
    """The floating orb. `actions` holds the callbacks for clicks and the menu."""

    def __init__(self, root: tk.Tk, actions: dict[str, Callable], position: tuple[int, int] | None,
                 on_moved: Callable[[int, int], None]) -> None:
        self.root, self.actions, self.on_moved = root, actions, on_moved
        self.win = tk.Toplevel(root)
        self.win.overrideredirect(True)
        self.win.attributes("-topmost", True)
        self.win.configure(bg=KEY)
        try:
            self.win.attributes("-transparentcolor", KEY)
        except tk.TclError:  # not on this system: the orb gets a dark square behind it
            self.win.configure(bg=BG)
        self.canvas = tk.Canvas(self.win, width=ORB, height=ORB, bg=self.win.cget("bg"),
                                highlightthickness=0, cursor="hand2")
        self.canvas.pack()
        self.state = "idle"
        self.watching = False
        self.mood = "idle"
        self._speak_until = 0.0
        self.life = LivingOrb(self.canvas, ORB)
        self._press: tuple[int, int] | None = None
        self._dragged = False
        sw, sh = root.winfo_screenwidth(), root.winfo_screenheight()
        x, y = position if position else (sw - ORB - 24, sh - ORB - 110)
        x, y = min(max(0, x), sw - ORB), min(max(0, y), sh - ORB)
        self.win.geometry(f"{ORB}x{ORB}+{x}+{y}")
        self.canvas.bind("<ButtonPress-1>", self._on_press)
        self.canvas.bind("<B1-Motion>", self._on_drag)
        self.canvas.bind("<ButtonRelease-1>", self._on_release)
        self.canvas.bind("<Double-Button-1>", lambda _e: self.actions["open"]())
        self.canvas.bind("<Button-3>", self._menu)
        self.menu = tk.Menu(self.win, tearoff=0)
        self.menu.add_command(label="Ask JARVIS…  (" + HOTKEY_TEXT + ")", command=lambda: self.actions["ask"]())
        self.menu.add_command(label="Open JARVIS", command=lambda: self.actions["open"]())
        if "live" in self.actions:
            self.menu.add_command(label="Start or end Live mode  (Ctrl+Alt+L)", command=lambda: self.actions["live"]())
        self.menu.add_separator()
        self.watch_var = tk.BooleanVar(value=False)
        self.menu.add_checkbutton(label="Watch & comment", variable=self.watch_var,
                                  command=lambda: self.actions["watch"](self.watch_var.get()))
        self.menu.add_command(label="Hide the orb for an hour", command=self.snooze)
        self.menu.add_separator()
        self.menu.add_command(label="Quit JARVIS", command=lambda: self.actions["quit"]())
        set_click_through(self.win, False)
        self._tick()

    # -- geometry --

    def box(self) -> tuple[int, int, int, int]:
        self.win.update_idletasks()
        return self.win.winfo_rootx(), self.win.winfo_rooty(), ORB, ORB

    # -- drawing --

    def set_state(self, state: str) -> None:
        """'idle' or 'working'. While working, clicks pass through the orb."""
        if state != self.state:
            self.state = state
            set_click_through(self.win, state == "working")
            self.mood = "working" if state == "working" else "idle"

    def set_mood(self, mood: str) -> None:
        """'thinking' or 'working' while a task runs (from what JARVIS says it's doing)."""
        self.mood = mood

    def speak(self, seconds: float = 4.0) -> None:
        """Ripple while a new bubble appears."""
        import time as _time

        self._speak_until = _time.monotonic() + seconds

    def set_watching(self, on: bool) -> None:
        self.watching = on
        self.watch_var.set(on)

    def _current_mood(self) -> str:
        import time as _time

        if self.state == "working":
            return self.mood if self.mood in ("thinking", "working") else "working"
        if _time.monotonic() < self._speak_until:
            return "speaking"
        return "watching" if self.watching else "idle"

    def _tick(self) -> None:
        try:
            if self.win.winfo_viewable():
                self.life.set_mood(self._current_mood())
                self.life.step()
        except tk.TclError:
            return  # the orb was closed
        # 30 frames a second while busy or talking, 20 when resting, to save the computer's effort.
        self.win.after(33 if self._current_mood() not in ("idle", "watching") else 50, self._tick)

    # -- mouse --

    def _on_press(self, e) -> None:
        self._press = (e.x_root - self.win.winfo_x(), e.y_root - self.win.winfo_y())
        self._dragged = False

    def _on_drag(self, e) -> None:
        if not self._press:
            return
        x, y = e.x_root - self._press[0], e.y_root - self._press[1]
        if abs(x - self.win.winfo_x()) + abs(y - self.win.winfo_y()) > 2:
            self._dragged = True
        self.win.geometry(f"+{x}+{y}")

    def _on_release(self, _e) -> None:
        if self._dragged:
            self.on_moved(self.win.winfo_x(), self.win.winfo_y())
        else:
            self.root.after(250, self._single_click)  # wait to see if it's a double-click
        self._press = None

    def _single_click(self) -> None:
        if not self._dragged:
            self.actions["ask"]()

    def _menu(self, e) -> None:
        try:
            self.menu.tk_popup(e.x_root, e.y_root)
        finally:
            self.menu.grab_release()

    def snooze(self, minutes: int = 60) -> None:
        self.win.withdraw()
        self.actions["hidden"]()
        self.win.after(minutes * 60_000, self.win.deiconify)

    def show(self) -> None:
        self.win.deiconify()


# ---- start with Windows ------------------------------------------------------------------------

def startup_shortcut() -> Path | None:
    appdata = os.environ.get("APPDATA")
    if sys.platform != "win32" or not appdata:
        return None
    return Path(appdata) / "Microsoft" / "Windows" / "Start Menu" / "Programs" / "Startup" / "JARVIS.lnk"


def starts_with_windows() -> bool:
    path = startup_shortcut()
    return bool(path and path.exists())


def set_start_with_windows(on: bool) -> None:
    """Add or remove a shortcut in the user's Startup folder that starts JARVIS as just the orb."""
    path = startup_shortcut()
    if path is None:
        raise RuntimeError("Starting with Windows is only available on Windows.")
    if not on:
        path.unlink(missing_ok=True)
        return
    exe = Path(sys.executable)
    pythonw = exe.with_name("pythonw.exe") if exe.with_name("pythonw.exe").exists() else exe
    app_folder = Path(__file__).resolve().parent.parent
    icon = Path(__file__).with_name("jarvis.ico")
    # Values go to PowerShell through environment variables, so no path is parsed as code.
    script = ("$s = (New-Object -ComObject WScript.Shell).CreateShortcut($env:J_LNK); "
              "$s.TargetPath = $env:J_EXE; $s.Arguments = '-m jarvis.gui --background'; "
              "$s.WorkingDirectory = $env:J_DIR; $s.IconLocation = $env:J_ICO; "
              "$s.Description = 'JARVIS computer assistant'; $s.Save()")
    env = {**os.environ, "J_LNK": str(path), "J_EXE": str(pythonw), "J_DIR": str(app_folder),
           "J_ICO": str(icon)}
    subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", script], env=env,
                   check=True, timeout=30, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
