"""JARVIS at the top of the screen, a bit like Siri: a tiny glowing pill hugging the top edge
that opens into a typing bar when clicked, with living waves of light that show what it's doing.

- Small by default: a pill about 120×18 pixels at the very top, so it doesn't cover browser tabs.
  Click it (or press Ctrl+Alt+J) and it glides down to the middle of the screen, growing into the
  typing bar; after you send, press Esc, or click somewhere else it glides back up to the pill.
- While JARVIS works, the pill widens to show the current step, and clicks pass through it.

- Type straight into the bar and press Enter. JARVIS answers in a panel that drops down under it.
- Its waves show the mood: calm cyan when idle, violet while Watch mode is on, amber with fast
  waves while working, big waves while it talks. A light sweeps along its edge.
- The chip on the right shows ONLINE, WATCHING or WORKING. Click it to turn Watch mode on or off.
- Drag the waves to move the bar. Double-click them to open the full window. Right-click for the
  menu. Ctrl+Alt+J jumps to the bar from anywhere.
- While JARVIS works, clicks pass through the bar (on Windows), so JARVIS never clicks itself.

It has the same methods as the round orb (presence.Orb), so the app can use either.
"""

from __future__ import annotations

import logging
import math
import sys
import time
import tkinter as tk
from typing import Callable

from .presence import HOTKEY_TEXT, set_click_through
from .theme import ACCENT, DIM, FG, KEY, WATCH, WORK, font, mix, rounded_rect

log = logging.getLogger("jarvis")

WIDTH, HEIGHT = 600, 50  # the open bar
MINI_W, MINI_H = 120, 18  # the small pill, resting
MINI_WORK_W = 330  # the pill while working: wide enough for the current step
ANIM_MS = 340  # how long the pill takes to glide to the middle of the screen and back
OPEN_AT = 0.36  # the open bar's height on the screen, as a fraction from the top
BODY = "#050913"
WAVE_X0, WAVE_X1 = 20, 132
TEXT_X = 150
CHIP_W = 112
PLACEHOLDER = "Ask JARVIS anything…"

MOODS = {
    #           color      amplitude  speed  sweep speed
    "idle":     (ACCENT,    0.34,     1.0,   0.10),
    "watching": (WATCH,     0.40,     0.9,   0.14),
    "thinking": ("#7dd3fc", 0.70,     2.6,   0.35),
    "working":  (WORK,      0.85,     3.2,   0.45),
    "speaking": (ACCENT,    1.00,     2.2,   0.25),
}
WAVES = (  # (frequency, phase speed, color blend toward violet, width)
    (2.2, 1.0, 0.0, 2),
    (3.1, -1.4, 0.45, 1),
    (1.6, 1.9, 0.8, 1),
)
POINTS = 22


def _rgb(c: str):
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def _hex(rgb) -> str:
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(v))) for v in rgb)


class TopBar:
    """The bar. `actions` has: ask(text), open(), quit(), watch(on), hidden(), focus()."""

    def __init__(self, root: tk.Tk, actions: dict[str, Callable], position: tuple[int, int] | None,
                 on_moved: Callable[[int, int], None]) -> None:
        self.root, self.actions, self.on_moved = root, actions, on_moved
        self.win = tk.Toplevel(root)
        self.win.overrideredirect(True)
        self.win.attributes("-topmost", True)
        self.win.configure(bg=KEY)
        self.see_through = True
        try:
            self.win.attributes("-transparentcolor", KEY)
            self.win.attributes("-alpha", 0.95)
        except tk.TclError:  # no see-through corners on this system
            self.see_through = False
            self.win.configure(bg=BODY)
        bg = self.win.cget("bg")
        self.c = c = tk.Canvas(self.win, width=WIDTH, height=HEIGHT, bg=bg, highlightthickness=0, bd=0)
        self.full = False  # the open bar (True) or the small pill (False)
        self._anim = None  # the next frame of a glide
        self._anim_size = None  # (w, h, x, y) while gliding
        self._menu_open = False
        self._build_mini(bg)

        self.state = "idle"
        self.mood = "idle"
        self.watching = False
        self.status_text = ""
        self._speak_until = 0.0
        self.t = 0.0
        self.last = time.monotonic()
        self.color = _rgb(ACCENT)
        self.amp = 0.22
        self.speed = 1.0
        self.sweep_speed = 0.1
        self.sweep = 0.0
        self._fills: dict = {}
        self._prev_window = None  # the window that had focus before the user clicked the bar

        r = HEIGHT // 2
        self.halo = rounded_rect(c, 0, 0, WIDTH - 1, HEIGHT - 1, r, fill="", outline=BODY, width=1)
        self.body = rounded_rect(c, 2, 2, WIDTH - 3, HEIGHT - 3, r - 2, fill=BODY, outline=BODY, width=1)
        self.sweep_top = c.create_line(0, 0, 0, 0, fill=BODY, width=2, capstyle="round")
        self.sweep_bottom = c.create_line(0, 0, 0, 0, fill=BODY, width=2, capstyle="round")
        self.waves = [c.create_line(*([0, 0] * POINTS), fill=BODY, width=w, smooth=True)
                      for (_f, _s, _v, w) in WAVES]
        self.core = c.create_oval(0, 0, 0, 0, fill=BODY, outline="")
        self.divider = c.create_line(TEXT_X - 10, 14, TEXT_X - 10, HEIGHT - 14, fill=mix(BODY, ACCENT, 0.25))

        # typing field
        self.entry = tk.Entry(c, bg=BODY, fg=FG, insertbackground=ACCENT, relief="flat", bd=0,
                              highlightthickness=0, font=font(11), disabledbackground=BODY)
        self.entry_item = c.create_window(TEXT_X, HEIGHT // 2, window=self.entry, anchor="w",
                                          width=WIDTH - TEXT_X - CHIP_W - 14, height=26)
        self.showing_hint = False  # the grey "Ask JARVIS anything…" text is in the field
        self.status_item = c.create_text(TEXT_X + 2, HEIGHT // 2, text="", fill=WORK, font=font(10),
                                         anchor="w", state="hidden")
        # chip
        cx0 = WIDTH - CHIP_W - 8
        self.chip = rounded_rect(c, cx0, 12, WIDTH - 12, HEIGHT - 12, 13, fill=BODY, outline=BODY)
        self.chip_dot = c.create_oval(cx0 + 10, HEIGHT // 2 - 3, cx0 + 16, HEIGHT // 2 + 3, fill=ACCENT, outline="")
        self.chip_text = c.create_text(cx0 + 22, HEIGHT // 2, text="ONLINE", fill=ACCENT,
                                       font=font(8, "bold"), anchor="w")

        sw = root.winfo_screenwidth()
        self.center = (position[0] + WIDTH // 2) if position else sw // 2
        self.center = min(max(MINI_WORK_W // 2, self.center), sw - MINI_WORK_W // 2)
        self._layout()

        # input
        self.entry.bind("<Return>", self._submit)
        self.entry.bind("<Escape>", lambda _e: self._leave())
        self.entry.bind("<FocusIn>", lambda _e: self._placeholder())
        self.entry.bind("<FocusOut>", lambda _e: (self._placeholder(), self.win.after(250, self._maybe_collapse)))
        self.entry.bind("<KeyRelease>", lambda _e: self._placeholder())
        self.entry.bind("<Button-1>", lambda _e: self.focus_entry(), add="+")
        for item in (self.chip, self.chip_dot, self.chip_text):
            c.tag_bind(item, "<Button-1>", lambda _e: self.actions["watch"](not self.watching))
            c.tag_bind(item, "<Enter>", lambda _e: c.configure(cursor="hand2"))
            c.tag_bind(item, "<Leave>", lambda _e: c.configure(cursor=""))
        # the waves: drag to move, double-click to open the window
        self._press = None
        self._dragged = False
        c.bind("<ButtonPress-1>", self._on_press)
        c.bind("<B1-Motion>", self._on_drag)
        c.bind("<ButtonRelease-1>", self._on_release)
        c.bind("<Double-Button-1>", self._on_double)
        c.bind("<Button-3>", self._menu)
        self.entry.bind("<Button-3>", self._menu)

        self.menu = tk.Menu(self.win, tearoff=0, postcommand=lambda: setattr(self, "_menu_open", True))
        self.menu.add_command(label="Open JARVIS", command=lambda: self.actions["open"]())
        if "live" in self.actions:
            self.menu.add_command(label="Start or end Live mode  (Ctrl+Alt+L)", command=lambda: self.actions["live"]())
        self.menu.add_separator()
        self.watch_var = tk.BooleanVar(value=False)
        self.menu.add_checkbutton(label="Watch & comment", variable=self.watch_var,
                                  command=lambda: self.actions["watch"](self.watch_var.get()))
        self.menu.add_command(label="Hide the bar for an hour", command=self.snooze)
        self.menu.add_separator()
        self.menu.add_command(label="Quit JARVIS", command=lambda: self.actions["quit"]())

        set_click_through(self.win, False, no_activate=False)
        self._placeholder()
        self._tick()

    # ---- geometry, like the orb ----------------------------------------------------------------

    def box(self) -> tuple[int, int, int, int]:
        """Where the pill or bar is (or is gliding to)."""
        x, y, w, h = self._target(self.full)
        return int(x), int(y), int(w), int(h)

    def _size(self) -> tuple[int, int]:
        _x, _y, w, h = self._target(self.full)
        return int(w), int(h)

    def _target(self, full: bool) -> tuple[float, float, float, float]:
        """(x, y, w, h) of the pill or the open bar on the screen."""
        if full:
            sw, sh = self.win.winfo_screenwidth(), self.win.winfo_screenheight()
            return sw / 2 - WIDTH / 2, round(sh * OPEN_AT), WIDTH, HEIGHT
        w = MINI_WORK_W if self.state == "working" else MINI_W
        return self.center - w / 2, 0, w, MINI_H

    def _layout(self) -> None:
        """Show the pill or the bar where it belongs, without animation."""
        self._cancel_anim()
        x, y, w, h = self._target(self.full)
        if self.full:
            self.m.pack_forget()
            self.c.pack()
        else:
            self.c.pack_forget()
            self._shape_mini(w, h, 0.0)
            self.m.pack()
        self.win.geometry(f"{int(w)}x{int(h)}+{int(x)}+{int(y)}")

    def _cancel_anim(self) -> None:
        if self._anim:
            try:
                self.win.after_cancel(self._anim)
            except tk.TclError:
                pass
            self._anim = None
        self._anim_size = None

    def _glide(self, to_full: bool, done: Callable[[], None] | None = None) -> None:
        """Move and grow (or shrink) smoothly between the pill and the open bar. While gliding,
        the pill's canvas is drawn at the in-between size, rounding off as it leaves the edge."""
        start = self._target(not to_full) if self._anim_size is None else self._anim_from()
        end = self._target(to_full)
        self._cancel_anim()
        if ANIM_MS <= 0:
            self._layout()
            if done:
                done()
            return
        self.c.pack_forget()
        self.m.pack()
        t0 = time.monotonic()

        def frame() -> None:
            p = min(1.0, (time.monotonic() - t0) * 1000 / ANIM_MS)
            e = 1 - (1 - p) ** 3  # ease out: fast start, gentle landing
            x, y, w, h = (a + (b - a) * e for a, b in zip(start, end))
            # how far from the top edge: 0 = hugging the edge (flat top), 1 = floating (round)
            lift = e if to_full else 1 - e
            self._anim_size = (w, h, x, y)
            self._shape_mini(w, h, lift)
            self.win.geometry(f"{int(w)}x{int(h)}+{int(x)}+{int(y)}")
            if p < 1:
                self._anim = self.win.after(15, frame)
            else:
                self._anim = None
                self._anim_size = None
                self._layout()
                if done:
                    done()

        frame()

    def _anim_from(self) -> tuple[float, float, float, float]:
        w, h, x, y = self._anim_size
        return x, y, w, h

    def expand(self, then: Callable[[], None] | None = None) -> None:
        """Glide down to the middle of the screen and open the typing bar."""
        if self.full or self.state == "working":
            if then:
                then()
            return
        self.full = True
        self._glide(True, then)

    def collapse(self) -> None:
        """Glide back up to the small pill."""
        if not self.full:
            return
        self.full = False
        self._glide(False)

    def _maybe_collapse(self) -> None:
        """After the field loses focus: shrink unless the user is still busy with the bar."""
        try:
            focus = self.win.focus_get()
        except (tk.TclError, KeyError):
            focus = None
        if self._menu_open or focus is self.entry or self.typed().strip():
            return
        self.collapse()

    def show(self) -> None:
        self.win.deiconify()

    def snooze(self, minutes: int = 60) -> None:
        self.win.withdraw()
        self.actions["hidden"]()
        self.win.after(minutes * 60_000, self.win.deiconify)

    # ---- state ---------------------------------------------------------------------------------

    def set_state(self, state: str) -> None:
        """'idle' or 'working'. While working, clicks pass through and the field shows the status."""
        if state == self.state:
            return
        was_full = self.full
        self.state = state
        self.mood = "working" if state == "working" else "idle"
        self.full = False
        set_click_through(self.win, state == "working", no_activate=False)
        if state == "working":
            self.entry.configure(state="disabled")
            self.c.itemconfigure(self.entry_item, state="hidden")
            self.set_status("On it…")
        else:
            self.entry.configure(state="normal")
            self.c.itemconfigure(self.entry_item, state="normal")
            self.c.itemconfigure(self.status_item, state="hidden")
            self.m.itemconfigure(self.m_status, state="hidden")
            self._placeholder()
        if was_full or self._anim:
            self._glide(False)
        else:
            self._layout()

    def set_status(self, text: str) -> None:
        """One short line of what JARVIS is doing, shown in the bar while it works."""
        from tkinter import font as tkfont

        text = " ".join(text.split())
        room = WIDTH - TEXT_X - CHIP_W - 26
        f = tkfont.Font(font=self.c.itemcget(self.status_item, "font"))
        if f.measure(text) > room:
            while text and f.measure(text + "…") > room:
                text = text[:-1]
            text = text.rstrip() + "…"
        self.status_text = text
        if self.state == "working":
            self.c.itemconfigure(self.status_item, text=text, state="normal")
            short = text
            room = MINI_WORK_W - 110
            while short and f.measure(short) > room:
                short = short[:-2].rstrip() + "…"
            self.m.itemconfigure(self.m_status, text=short, state="normal")

    def set_mood(self, mood: str) -> None:
        self.mood = mood

    def speak(self, seconds: float = 4.0) -> None:
        self._speak_until = time.monotonic() + seconds

    def set_watching(self, on: bool) -> None:
        self.watching = on
        self.watch_var.set(on)

    def _current_mood(self) -> str:
        if self.state == "working":
            return self.mood if self.mood in ("thinking", "working") else "working"
        if time.monotonic() < self._speak_until:
            return "speaking"
        return "watching" if self.watching else "idle"

    # ---- typing --------------------------------------------------------------------------------

    def _placeholder(self) -> None:
        """Grey hint text in the empty field while it isn't being typed in."""
        try:
            focused = self.win.focus_get() is self.entry
        except (tk.TclError, KeyError):
            focused = False
        if self.state == "working":
            return
        if focused and self.showing_hint:
            self.entry.delete(0, "end")
            self.entry.configure(fg=FG)
            self.showing_hint = False
        elif not focused and not self.showing_hint and not self.entry.get():
            self.entry.insert(0, PLACEHOLDER)
            self.entry.configure(fg=DIM)
            self.showing_hint = True

    def typed(self) -> str:
        return "" if self.showing_hint else self.entry.get()

    def focus_entry(self) -> None:
        """Open the bar and put the cursor in it (from a click or the hotkey)."""
        if self.state == "working":
            return
        if not self.win.winfo_viewable():
            self.win.deiconify()
        self._remember_foreground()
        self.expand(then=self._take_focus)

    def _take_focus(self) -> None:
        try:
            self.win.lift()
            self.win.focus_force()
            self.entry.focus_force()
        except tk.TclError:
            pass
        self._placeholder()

    def _remember_foreground(self) -> None:
        if sys.platform != "win32":
            return
        try:
            import ctypes

            hwnd = ctypes.windll.user32.GetForegroundWindow()
            mine = ctypes.windll.user32.GetParent(self.win.winfo_id()) or self.win.winfo_id()
            if hwnd and hwnd != mine:
                self._prev_window = hwnd
        except Exception:
            pass

    def _give_focus_back(self) -> None:
        """After sending, give the keyboard back to the app the user was in, so nothing JARVIS
        types lands in the bar."""
        try:
            self.root.focus_set()
        except tk.TclError:
            pass
        if sys.platform == "win32" and self._prev_window:
            try:
                import ctypes

                ctypes.windll.user32.SetForegroundWindow(self._prev_window)
            except Exception:
                pass

    def _leave(self) -> str:
        if not self.showing_hint:
            self.entry.delete(0, "end")
        self._give_focus_back()
        self._placeholder()
        self.collapse()
        return "break"

    def _submit(self, _e=None) -> str:
        text = self.typed().strip()
        if text:
            self.entry.delete(0, "end")
            self._give_focus_back()
            self.collapse()
            self.actions["ask"](text)
        return "break"

    # ---- mouse ---------------------------------------------------------------------------------

    def _in_waves(self, x: int) -> bool:
        return x < TEXT_X - 10

    def _on_press(self, e) -> None:
        if not self._in_waves(e.x):
            return
        self._press = (e.x_root - self.win.winfo_x(), e.y_root - self.win.winfo_y())
        self._dragged = False

    def _on_drag(self, e) -> None:
        if not self._press:
            return
        x, y = e.x_root - self._press[0], e.y_root - self._press[1]
        if abs(x - self.win.winfo_x()) + abs(y - self.win.winfo_y()) > 2:
            self._dragged = True
        self.win.geometry(f"+{x}+{y}")

    def _on_release(self, e) -> None:
        if self._press and self._dragged:
            pass  # the open bar can be nudged out of the way; it opens in the middle next time
        elif self._press is None and not self._in_waves(e.x) and e.x < WIDTH - CHIP_W - 8:
            self.focus_entry()
        self._press = None

    def _on_double(self, e) -> None:
        if self._in_waves(e.x):
            self.actions["open"]()

    def _menu(self, e) -> None:
        self._menu_open = True
        try:
            self.menu.tk_popup(e.x_root, e.y_root)
        finally:
            self.menu.grab_release()
            self.win.after(300, lambda: setattr(self, "_menu_open", False))

    # ---- the small pill --------------------------------------------------------------------------

    def _build_mini(self, bg: str) -> None:
        self.m = m = tk.Canvas(self.win, width=MINI_W, height=MINI_H, bg=bg, highlightthickness=0, bd=0,
                               cursor="hand2")
        # rounded only at the bottom, like a notch hanging from the top edge
        self.m_body = None  # drawn in _shape_mini, as wide as the pill
        self.m_waves = [m.create_line(*([0, 0] * POINTS), fill=BODY, width=w, smooth=True)
                        for (_f, _s, _v, w) in WAVES]
        self.m_core = m.create_oval(0, 0, 0, 0, fill=BODY, outline="")
        self.m_dot = m.create_oval(0, 0, 0, 0, fill=BODY, outline="")
        self.m_status = m.create_text(94, MINI_H / 2, text="", fill=WORK, font=font(8), anchor="w",
                                      state="hidden")
        self._mpress = None
        m.bind("<ButtonPress-1>", lambda e: setattr(self, "_mpress", (e.x_root, self.center, False)))
        m.bind("<B1-Motion>", self._mini_drag)
        m.bind("<ButtonRelease-1>", self._mini_release)
        m.bind("<Double-Button-1>", lambda _e: self.actions["open"]())
        m.bind("<Button-3>", self._menu)

    def _shape_mini(self, w: float, h: float, lift: float) -> None:
        """The pill's body. lift 0: hanging from the top edge (only the bottom is rounded);
        lift 1: floating, rounded all round."""
        if self.m_body is not None:
            self.m.delete(self.m_body)
            for key in ("fill", "outline"):
                self._fills.pop((id(self.m), self.m_body, key), None)
        top = -h * (1 - lift)  # the top corners are drawn above the edge, out of sight
        self.m_body = rounded_rect(self.m, 0, top, w - 1, h - 1, (h - 1 - top) / 2,
                                   fill=BODY, outline=BODY)
        self.m.tag_lower(self.m_body)
        self.m.configure(width=int(w), height=int(h))

    def _mini_drag(self, e) -> None:
        if not self._mpress:
            return
        x0, c0, _ = self._mpress
        if abs(e.x_root - x0) > 3:
            self._mpress = (x0, c0, True)
            sw = self.win.winfo_screenwidth()
            self.center = min(max(MINI_WORK_W // 2, c0 + e.x_root - x0), sw - MINI_WORK_W // 2)
            w, h = self._size()
            self.win.geometry(f"+{int(self.center - w / 2)}+0")

    def _mini_release(self, _e) -> None:
        press, self._mpress = self._mpress, None
        if press and press[2]:
            self.on_moved(self.center - WIDTH // 2, 6)
        elif press:
            self.focus_entry()

    def _step_mini(self, col: str, mood: str) -> None:
        m, t = self.m, self.t
        w, h = self._anim_size[:2] if self._anim_size else self._target(False)[2:]
        working = self.state == "working"
        self._fill(self.m_body, mix(BODY, col, 0.55 + 0.2 * math.sin(t * 1.3)), "outline", m)
        x0, x1 = (14, 84) if working else (14, w - 20)
        mid = h / 2
        for item, (freq, phase_speed, violet, _w) in zip(self.m_waves, WAVES):
            pts = []
            for k in range(POINTS):
                u = k / (POINTS - 1)
                env = math.sin(math.pi * u) ** 2
                y = mid + h * 0.30 * min(1.0, self.amp * 1.3) * env * math.sin(
                    2 * math.pi * freq * u + t * phase_speed * self.speed * 2.2)
                pts += [x0 + (x1 - x0) * u, y]
            m.coords(item, *pts)
            self._fill(item, mix(BODY, mix(col, WATCH if mood != "watching" else ACCENT, violet * 0.6),
                                 0.95 - violet * 0.3), canvas=m)
        r = 1.8 + 1.4 * self.amp * (0.6 + 0.4 * math.sin(t * 3 * self.speed))
        cx = (x0 + x1) / 2
        m.coords(self.m_core, cx - r, mid - r, cx + r, mid + r)
        self._fill(self.m_core, mix(col, "#ffffff", 0.55), canvas=m)
        if working:
            m.coords(self.m_dot, 0, 0, 0, 0)
            self._fill(self.m_status, mix(FG, WORK, 0.55), canvas=m)
        else:  # a small status light: cyan online, violet watching
            dot = WATCH if self.watching else ACCENT
            m.coords(self.m_dot, w - 12, mid - 2, w - 8, mid + 2)
            self._fill(self.m_dot, mix(BODY, dot, 0.5 + 0.5 * math.sin(t * 2.2)), canvas=m)

    # ---- animation -----------------------------------------------------------------------------

    def _fill(self, item, color: str, key: str = "fill", canvas: tk.Canvas | None = None) -> None:
        canvas = canvas or self.c
        if self._fills.get((id(canvas), item, key)) != color:
            self._fills[(id(canvas), item, key)] = color
            canvas.itemconfigure(item, **{key: color})

    def step(self) -> None:
        now = time.monotonic()
        dt = min(0.1, now - self.last)
        self.last = now
        self.t += dt
        mood = self._current_mood()
        color, amp, speed, sweep = MOODS[mood]
        ease = min(1.0, dt * 3)
        self.color = tuple(a + (b - a) * ease for a, b in zip(self.color, _rgb(color)))
        self.amp += (amp - self.amp) * ease
        self.speed += (speed - self.speed) * ease
        self.sweep_speed += (sweep - self.sweep_speed) * ease
        col = _hex(self.color)
        c, t = self.c, self.t
        if not self.full or self._anim_size:
            self._step_mini(col, mood)
            return

        # the edge: a faint ring in the mood's color, with lights sweeping along it
        breathe = 0.5 + 0.5 * math.sin(t * 1.3)
        self._fill(self.halo, mix(BODY, col, 0.25 + 0.15 * breathe), "outline")
        self._fill(self.body, mix(BODY, col, 0.45 + 0.2 * breathe), "outline")
        self.sweep = (self.sweep + dt * self.sweep_speed) % 1.0
        lo, hi = HEIGHT / 2 + 4, WIDTH - HEIGHT / 2 - 4  # the straight part of the edge
        span = hi - lo + 70
        x = lo + span * self.sweep
        c.coords(self.sweep_bottom, max(lo, x - 70), HEIGHT - 2.5, min(hi, x), HEIGHT - 2.5)
        xb = hi - span * self.sweep
        c.coords(self.sweep_top, max(lo, xb), 2.5, min(hi, xb + 70), 2.5)
        self._fill(self.sweep_bottom, mix(BODY, col, 0.95))
        self._fill(self.sweep_top, mix(BODY, col, 0.6))

        # the waves, Siri-style: several sine lines under a soft envelope, pinned at both ends
        mid = HEIGHT / 2
        width = WAVE_X1 - WAVE_X0
        for item, (freq, phase_speed, violet, _w) in zip(self.waves, WAVES):
            pts = []
            wobble = 0.75 + 0.25 * math.sin(t * 0.9 * self.speed + freq)
            for k in range(POINTS):
                u = k / (POINTS - 1)
                env = math.sin(math.pi * u) ** 2
                y = mid + (HEIGHT * 0.34) * self.amp * wobble * env * math.sin(
                    2 * math.pi * freq * u + t * phase_speed * self.speed * 2.2)
                pts += [WAVE_X0 + width * u, y]
            c.coords(item, *pts)
            self._fill(item, mix(BODY, mix(col, WATCH if mood != "watching" else ACCENT, violet * 0.6),
                                 0.95 - violet * 0.3))
        # a bright core where the waves meet
        r = 2.5 + 2.0 * self.amp * (0.6 + 0.4 * math.sin(t * 3 * self.speed))
        cx = WAVE_X0 + width / 2
        c.coords(self.core, cx - r, mid - r, cx + r, mid + r)
        self._fill(self.core, mix(col, "#ffffff", 0.55))

        # the chip
        label = {"working": "WORKING", "thinking": "THINKING", "watching": "WATCHING",
                 "speaking": "SPEAKING"}.get(mood, "ONLINE")
        chip_col = WORK if self.state == "working" else (WATCH if self.watching else ACCENT)
        if c.itemcget(self.chip_text, "text") != label:
            c.itemconfigure(self.chip_text, text=label)
        self._fill(self.chip_text, chip_col)
        self._fill(self.chip, mix(BODY, chip_col, 0.10))
        self._fill(self.chip, mix(BODY, chip_col, 0.45), "outline")
        blink = 0.55 + 0.45 * math.sin(t * (6 if self.state == "working" else 2.2))
        self._fill(self.chip_dot, mix(BODY, chip_col, blink))
        if self.state == "working":
            self._fill(self.status_item, mix(FG, WORK, 0.55))

    def _tick(self) -> None:
        try:
            if self.win.winfo_viewable():
                self.step()
        except tk.TclError:
            return  # the bar was closed
        busy = self._current_mood() not in ("idle", "watching")
        self.win.after(33 if busy else 50, self._tick)
