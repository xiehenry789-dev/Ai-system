"""JARVIS as a little robot pet on the desktop.

A small robot in JARVIS's deep-space colors lives on the desktop in a see-through, always-on-top
window with no frame. It has a dome head with a dark visor and two glowing eyes, an antenna, and
an "arc reactor" core in its chest that glows in the same mood colors as the orb.

- Resting, it breathes, blinks, follows the mouse with its eyes and now and then strolls a few
  steps around its spot. Drag it to give it a new spot.
- When JARVIS clicks, drags, scrolls or points somewhere, the robot walks over first (with
  little jets when it has to climb), stands beside the spot, points at it and a ring of light
  pings where the click lands. Then the click happens. While JARVIS types or presses keys, the
  robot taps away at an invisible keyboard.
- Its chest and eyes show the mood: cyan when free, light blue with "..." over its head while
  it thinks, amber while it works, ripples from its chest while it talks, violet with a scanning
  visor while Watch mode is on.
- When the task is done it walks back to its spot, does a little dance and answers in a bubble
  beside it. If the task was stopped or went wrong it droops sadly for a moment.
- It has moods of its own: it hops when you click it, flails when you pick it up, waves when
  your mouse comes close, and pops a "!" when Watch mode has something to say. Left alone for a
  while it gets bored and sits down, and later it dozes off with "z z z" over its head. Any
  click, task or mouse nearby wakes it up. Now and then it dances by itself.
- Click it to ask something, double-click to open the full window, right-click for its menu.

On Windows 10 (version 2004) and later, the robot, its ping and its bubble are left out of
screenshots, so the AI sees the screen as if the robot weren't there. While JARVIS works,
clicks pass straight through the robot, so JARVIS can never click it by mistake.

It has the same methods as the round orb (presence.Orb), so the app can use any of the three.
Plain Tkinter: nothing new to install.
"""

from __future__ import annotations

import math
import random
import time
import tkinter as tk
from typing import Callable

from .presence import HOTKEY_TEXT, set_capture_excluded, set_click_through
from .theme import ACCENT, BG, KEY, WATCH, WORK, mix

W, H = 160, 176  # the robot's window
CX, FEET_Y = W // 2, H - 10  # where its feet touch the ground, inside the window
TOP = 150  # from its feet to the top of the antenna tip and the thinking dots
REACH = 58  # from the robot's middle to the spot it points at, sideways
HAND_Y = 64  # its hand is this far above its feet
SPEED = 1300  # pixels a second when walking to where JARVIS acts
STROLL = 70  # pixels a second when it strolls around its spot
MAX_WALK = 0.85  # seconds: the longest walk before an action, so tasks don't slow down much
POINT_MS = 180  # how long it points before the click happens
BORED_AFTER = 90  # seconds without anything happening: it sits down
SLEEP_AFTER = 240  # ... and later dozes off
NEAR = 110  # the mouse this close (pixels) gets a wave
REACTIONS = {"dance": 2.6, "hop": 0.5, "wave": 1.3, "sad": 2.2, "alert": 1.6, "surprise": 0.6}

SHELL = "#0f1c33"  # the robot's body
SHELL_HI = "#1b2c4c"  # its lit edge
VISOR = "#02060d"
DARK = "#04080f"

MOODS = {
    #           color      bob(Hz)  bob(px)
    "idle":     (ACCENT,    0.45,   1.6),
    "thinking": ("#7dd3fc", 0.9,    1.2),
    "working":  (WORK,      1.4,    1.0),
    "speaking": (ACCENT,    1.2,    2.0),
    "watching": (WATCH,     0.35,   1.4),
}
CLICKS = {"click", "drag", "move", "scroll"}  # actions it walks over to
KEYS = {"type", "key"}  # actions it types for, where it stands


def _rgb(c: str) -> tuple[float, float, float]:
    return int(c[1:3], 16), int(c[3:5], 16), int(c[5:7], 16)


def _hex(rgb) -> str:
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(v))) for v in rgb)


def _ease(p: float) -> float:
    return 3 * p * p - 2 * p * p * p  # smooth start and stop


def rounded(x0: float, y0: float, x1: float, y1: float, r: float) -> list[float]:
    r = max(0, min(r, (x1 - x0) / 2, (y1 - y0) / 2))
    return [x0 + r, y0, x1 - r, y0, x1, y0, x1, y0 + r, x1, y1 - r, x1, y1,
            x1 - r, y1, x0 + r, y1, x0, y1, x0, y1 - r, x0, y0 + r, x0, y0]


def stand_spot(tx: float, ty: float, fx: float, sw: int, sh: int) -> tuple[float, float, int]:
    """Where the robot stands to point at (tx, ty): beside it, on the side it's coming from
    unless the screen edge is in the way. Returns its feet (x, y) and which way it faces."""
    if tx > sw - REACH - 40:
        facing = 1  # stand on the left, facing right
    elif tx < REACH + 40:
        facing = -1
    else:
        facing = 1 if fx <= tx else -1
    x = tx - facing * REACH
    y = ty + HAND_Y
    x = min(max(x, CX), sw - (W - CX))
    y = min(max(y, TOP + 6), sh - (H - FEET_Y))
    return x, y, facing


class Ping:
    """A ring of light that pings where JARVIS clicks. Clicks pass through it."""

    SIZE = 72

    def __init__(self, root: tk.Misc) -> None:
        self.win = tk.Toplevel(root)
        self.win.withdraw()
        self.win.overrideredirect(True)
        self.win.attributes("-topmost", True)
        self.win.configure(bg=KEY)
        try:
            self.win.attributes("-transparentcolor", KEY)
            self.ok = True
        except tk.TclError:  # no see-through windows here: skip the ping
            self.ok = False
        s = self.SIZE
        self.c = tk.Canvas(self.win, width=s, height=s, bg=KEY, highlightthickness=0, bd=0)
        self.c.pack()
        self.rings = [self.c.create_oval(0, 0, 0, 0, outline=KEY, width=2) for _ in range(2)]
        self.dot = self.c.create_oval(0, 0, 0, 0, outline="", fill=KEY)
        self._job: str | None = None
        set_click_through(self.win, True)
        set_capture_excluded(self.win, True)

    def show(self, x: float, y: float, color: str) -> None:
        if not self.ok:
            return
        s = self.SIZE
        self.win.geometry(f"{s}x{s}+{round(x - s / 2)}+{round(y - s / 2)}")
        self.win.deiconify()
        self.win.lift()
        t0 = time.monotonic()
        if self._job:
            self.win.after_cancel(self._job)

        def frame() -> None:
            p = (time.monotonic() - t0) / 0.55
            if p >= 1:
                self.win.withdraw()
                self._job = None
                return
            m = s / 2
            for i, ring in enumerate(self.rings):
                q = min(1.0, max(0.0, p * 1.3 - i * 0.3))
                r = 4 + (s / 2 - 6) * (1 - (1 - q) ** 2)
                self.c.coords(ring, m - r, m - r, m + r, m + r)
                self.c.itemconfigure(ring, outline=mix(DARK, color, 1 - q) if q < 1 else KEY)
            r = 3.5
            self.c.coords(self.dot, m - r, m - r, m + r, m + r)
            self.c.itemconfigure(self.dot, fill=mix(color, "#ffffff", 0.5) if p < 0.7 else KEY)
            self._job = self.win.after(16, frame)

        frame()


class Robot:
    """The robot pet. `actions` holds the callbacks for clicks and the menu, like the orb's."""

    def __init__(self, root: tk.Tk, actions: dict[str, Callable], position: tuple[int, int] | None,
                 on_moved: Callable[[int, int], None], wander: bool = True) -> None:
        self.root, self.actions, self.on_moved = root, actions, on_moved
        self.win = tk.Toplevel(root)
        self.win.overrideredirect(True)
        self.win.attributes("-topmost", True)
        self.win.configure(bg=KEY)
        try:
            self.win.attributes("-transparentcolor", KEY)
        except tk.TclError:  # not on this system: the robot gets a dark box behind it
            self.win.configure(bg=BG)
        self.c = tk.Canvas(self.win, width=W, height=H, bg=self.win.cget("bg"), highlightthickness=0,
                           cursor="hand2", bd=0)
        self.c.pack()
        self.ping = Ping(root)
        self.sw, self.sh = root.winfo_screenwidth(), root.winfo_screenheight()

        # state
        self.state = "idle"
        self.mood = "idle"
        self.watching = False
        self._speak_until = 0.0
        self.t = 0.0
        self.last = time.monotonic()
        self.color = _rgb(ACCENT)
        self.rnd = random.Random()
        self.facing = -1
        self.gaze = (0.0, 0.0)
        self.walk_phase = 0.0
        self.moving = 0.0  # 0..1, eased: how much it's walking right now
        self.climbing = False
        self.path: tuple | None = None  # (x0, y0, x1, y1, t0, seconds)
        self.on_arrive: Callable[[], None] | None = None
        self.point_at: tuple[float, float] | None = None  # a spot on the screen
        self.point_until = 0.0
        self.type_until = 0.0
        self.blink_at = time.monotonic() + 2.5
        self.next_stroll = time.monotonic() + self.rnd.uniform(20, 40)
        self.wander = wander
        self.anim: tuple[str, float, float] | None = None  # (reaction, start, seconds)
        self.last_active = time.monotonic()
        self.wave_ok_at = time.monotonic() + 8
        self.sit = 0.0  # 0 standing .. 1 sitting

        if position:
            x, y = position
        else:
            x, y = self.sw - W - 40, self.sh - H - 56  # bottom-right, above the taskbar
        x, y = min(max(0, x), self.sw - W), min(max(0, y), self.sh - H)
        self.fx, self.fy = x + CX, y + FEET_Y  # where its feet are, on the screen
        self.home = (self.fx, self.fy)
        self._placed: tuple[int, int] | None = None
        self._build()
        self._place()

        self._press: tuple[int, int] | None = None
        self._dragged = False
        self.c.bind("<ButtonPress-1>", self._on_press)
        self.c.bind("<B1-Motion>", self._on_drag)
        self.c.bind("<ButtonRelease-1>", self._on_release)
        self.c.bind("<Double-Button-1>", lambda _e: self.actions["open"]())
        self.c.bind("<Button-3>", self._menu)
        self.menu = tk.Menu(self.win, tearoff=0)
        self.menu.add_command(label="Ask JARVIS…  (" + HOTKEY_TEXT + ")", command=lambda: self.actions["ask"]())
        self.menu.add_command(label="Open JARVIS", command=lambda: self.actions["open"]())
        if "live" in self.actions:
            self.menu.add_command(label="Start or end Live mode  (Ctrl+Alt+L)", command=lambda: self.actions["live"]())
        self.menu.add_separator()
        self.watch_var = tk.BooleanVar(value=False)
        self.menu.add_checkbutton(label="Watch & comment", variable=self.watch_var,
                                  command=lambda: self.actions["watch"](self.watch_var.get()))
        self.wander_var = tk.BooleanVar(value=wander)
        self.menu.add_checkbutton(label="Stroll around when idle", variable=self.wander_var,
                                  command=self._toggle_wander)
        self.menu.add_command(label="Dance!", command=lambda: self.react("dance"))
        self.menu.add_command(label="Come back to your spot", command=lambda: self.go_home())
        self.menu.add_command(label="Hide the robot for an hour", command=self.snooze)
        self.menu.add_separator()
        self.menu.add_command(label="Quit JARVIS", command=lambda: self.actions["quit"]())
        set_click_through(self.win, False)
        set_capture_excluded(self.win, True)
        self.win.bind("<Destroy>", self._on_destroy)
        self._tick()

    def _on_destroy(self, e) -> None:
        if e.widget is not self.win:
            return
        self.on_arrive = None  # a task waiting for it carries on after a moment by itself
        try:
            self.ping.win.destroy()
        except tk.TclError:
            pass

    # ---- shapes (made once; moved and recolored each frame) ----------------------------------

    def _build(self) -> None:
        c, d = self.c, DARK
        poly = lambda: c.create_polygon(0, 0, 0, 0, 0, 0, smooth=True, splinesteps=8, fill=d, outline=d)  # noqa: E731
        oval = lambda: c.create_oval(0, 0, 0, 0, fill=d, outline="")  # noqa: E731
        line = lambda w: c.create_line(0, 0, 0, 0, fill=d, width=w, capstyle="round")  # noqa: E731
        self.i_pad = c.create_oval(0, 0, 0, 0, outline=d, width=1)  # hover ring at its feet
        self.i_jets = [c.create_polygon(0, 0, 0, 0, 0, 0, fill=d, outline="") for _ in range(2)]
        self.i_arm_back, self.i_hand_back = line(6), oval()
        self.i_legs = [line(7) for _ in range(2)]
        self.i_feet = [oval() for _ in range(2)]
        self.i_body = poly()
        self.i_belt = line(2)
        self.i_core = [oval() for _ in range(3)]
        self.i_ripples = [c.create_oval(0, 0, 0, 0, outline=d, width=1) for _ in range(2)]
        self.i_neck = c.create_rectangle(0, 0, 0, 0, fill=d, outline="")
        self.i_bolts = [oval() for _ in range(2)]
        self.i_head = poly()
        self.i_visor = poly()
        self.i_eyes = [poly() for _ in range(2)]
        self.i_scan = line(2)
        self.i_antenna = line(2)
        self.i_tip = oval()
        self.i_arm, self.i_hand = line(6), oval()
        self.i_dots = [oval() for _ in range(3)]
        self.i_keys = [oval() for _ in range(4)]
        text = lambda t, size: c.create_text(0, 0, text=t, fill=d, font=("Segoe UI", size, "bold"),  # noqa: E731
                                             state="hidden")
        self.i_notes = [text("♪", 13), text("♫", 12)]
        self.i_zs = [text("z", 9 + 2 * i) for i in range(3)]
        self.i_bang = text("!", 15)
        self._fills: dict = {}

    def _set(self, item, **kw) -> None:
        """itemconfigure, skipping values that haven't changed (keeps Tk's work small)."""
        kw = {k: v for k, v in kw.items() if self._fills.get((item, k)) != v}
        if kw:
            for k, v in kw.items():
                self._fills[(item, k)] = v
            self.c.itemconfigure(item, **kw)

    # ---- the app's side (same as the orb) ---------------------------------------------------------

    def box(self) -> tuple[int, int, int, int]:
        """The robot's own box on the screen (without the window's see-through margins)."""
        x, y = self._win_xy()
        return x + CX - 38, y + FEET_Y - TOP + 10, 76, TOP - 10

    def bubble_side(self) -> str:
        """Put the bubble behind the robot, away from the spot it faces."""
        return "left" if self.facing > 0 else "right"

    def set_state(self, state: str) -> None:
        """'idle' or 'working'. While working, clicks pass through the robot."""
        if state != self.state:
            self.state = state
            set_click_through(self.win, state == "working")
            self.mood = "working" if state == "working" else "idle"
            self.poke()
            if state == "working":
                self.anim = None
                self.next_stroll = time.monotonic() + 60

    def set_mood(self, mood: str) -> None:
        self.mood = mood

    def speak(self, seconds: float = 4.0) -> None:
        self._speak_until = time.monotonic() + seconds
        self.poke()

    # ---- personality ----------------------------------------------------------------------------

    def poke(self) -> None:
        """Something happened: no more boredom. A dozing robot wakes up with a little hop."""
        now = time.monotonic()
        if now - self.last_active > SLEEP_AFTER and not self._playing():
            self.anim = ("hop", now, REACTIONS["hop"])
        self.last_active = now

    def react(self, name: str) -> None:
        """Play a reaction: dance, hop, wave, sad, alert or surprise."""
        if name in REACTIONS:
            self.poke()
            self.anim = (name, time.monotonic(), REACTIONS[name])

    def _playing(self, name: str | None = None) -> bool:
        if not self.anim:
            return False
        n, t0, secs = self.anim
        return time.monotonic() < t0 + secs and (name is None or n == name)

    def bored(self) -> bool:
        return (self.state == "idle" and not self.path and not self._press and not self._playing()
                and time.monotonic() - self.last_active > BORED_AFTER)

    def asleep(self) -> bool:
        return self.bored() and time.monotonic() - self.last_active > SLEEP_AFTER

    def set_watching(self, on: bool) -> None:
        self.watching = on
        self.watch_var.set(on)

    def show(self) -> None:
        self.win.deiconify()

    def snooze(self, minutes: int = 60) -> None:
        self.win.withdraw()
        self.actions["hidden"]()
        self.win.after(minutes * 60_000, self.win.deiconify)

    # ---- walking and acting ---------------------------------------------------------------------

    def walk_to(self, x: float, y: float, then: Callable[[], None] | None = None,
                speed: float = SPEED, longest: float = MAX_WALK) -> None:
        """Walk so its feet end at (x, y) on the screen, then call `then`."""
        if self.on_arrive:  # a walk was cut short: let whoever waited carry on
            done, self.on_arrive = self.on_arrive, None
            done()
        x = min(max(x, CX), self.sw - (W - CX))
        y = min(max(y, TOP + 6), self.sh - (H - FEET_Y))
        dist = math.hypot(x - self.fx, y - self.fy)
        if dist < 3:
            self.path = None
            if then:
                then()
            return
        if abs(x - self.fx) > 4:
            self.facing = 1 if x > self.fx else -1
        seconds = min(longest, max(0.22, dist / speed))
        self.path = (self.fx, self.fy, x, y, time.monotonic(), seconds)
        self.on_arrive = then

    def act(self, kind: str, x: float | None = None, y: float | None = None,
            done: Callable[[], None] | None = None) -> None:
        """Show an action of JARVIS's at (x, y), screen coordinates in Tk's space. For a click it
        walks over, points and pings, then calls `done` (when the click should happen)."""
        now = time.monotonic()
        self.poke()
        if kind in KEYS or x is None or y is None:
            self.type_until = now + (1.4 if kind == "type" else 0.6)
            if done:
                done()
            return
        sx, sy, facing = stand_spot(x, y, self.fx, self.sw, self.sh)

        def arrived() -> None:
            self.facing = facing
            self.point_at = (x, y)
            self.point_until = time.monotonic() + POINT_MS / 1000 + 0.5
            color = _hex(self.color)
            self.win.after(POINT_MS // 2, lambda: self.ping.show(x, y, color))
            if done:
                self.win.after(POINT_MS, done)

        self.walk_to(sx, sy, arrived)

    def go_home(self, then: Callable[[], None] | None = None) -> None:
        self.point_at = None
        self.walk_to(*self.home, then=then, speed=SPEED * 0.6, longest=1.2)

    # ---- one frame ------------------------------------------------------------------------------

    def _win_xy(self) -> tuple[int, int]:
        return round(self.fx - CX), round(self.fy - FEET_Y)

    def _place(self) -> None:
        xy = self._win_xy()
        if xy != self._placed:
            self._placed = xy
            self.win.geometry(f"{W}x{H}+{xy[0]}+{xy[1]}")

    def current_mood(self) -> str:
        if self.state == "working":
            return self.mood if self.mood in ("thinking", "working") else "working"
        if time.monotonic() < self._speak_until:
            return "speaking"
        return "watching" if self.watching else "idle"

    def _move(self, now: float, dt: float) -> None:
        if self.path:
            x0, y0, x1, y1, t0, secs = self.path
            p = min(1.0, (now - t0) / secs)
            e = _ease(p)
            nx, ny = x0 + (x1 - x0) * e, y0 + (y1 - y0) * e
            step = math.hypot(nx - self.fx, ny - self.fy)
            self.climbing = ny < self.fy - 0.5 or abs(y1 - y0) > 40
            self.walk_phase += step * 0.11 + dt * 2
            self.fx, self.fy = nx, ny
            self.moving = min(1.0, self.moving + dt * 8)
            if p >= 1:
                self.path = None
                self.climbing = False
                done, self.on_arrive = self.on_arrive, None
                if done:
                    done()
        else:
            self.moving = max(0.0, self.moving - dt * 6)
            if self.moving == 0:
                self.walk_phase = 0.0
        # now and then, stroll a few steps around its spot
        if (self.wander and self.state == "idle" and not self.path and not self._press
                and now > self.next_stroll and not self.bored() and not self._playing()
                and self.win.winfo_viewable()):
            self.next_stroll = now + self.rnd.uniform(25, 55)
            if self.rnd.random() < 0.2:  # now and then, a little dance just for fun
                self.anim = ("dance", now, REACTIONS["dance"])
                return
            hx, hy = self.home
            self.walk_to(hx + self.rnd.uniform(-170, 170), hy, speed=STROLL, longest=4.0)

    def step(self) -> None:
        now = time.monotonic()
        dt = min(0.1, now - self.last)
        self.last = now
        self.t += dt
        mood = self.current_mood()
        color, bob_hz, bob_px = MOODS[mood]
        anim, ap = None, 0.0  # the reaction playing now, and how far along it is (0..1)
        if self.anim:
            name, t0, secs = self.anim
            if now < t0 + secs:
                anim, ap = name, (now - t0) / secs
            elif not (name == "surprise" and self._press):
                self.anim = None
        if anim != "surprise" and self.anim and self.anim[0] == "surprise":
            self.anim = None
        bored, asleep = self.bored(), self.asleep()
        if anim == "sad":
            color = mix(color, "#64748b", 0.6)
        elif asleep:
            color = mix(color, DARK, 0.35)
        ease = min(1.0, dt * 4)
        self.color = tuple(a + (b - a) * ease for a, b in zip(self.color, _rgb(color)))
        col = _hex(self.color)
        self._move(now, dt)
        self._place()
        self.sit += ((1.0 if bored else 0.0) - self.sit) * min(1.0, dt * (2.5 if bored else 6))

        # the mouse comes close: wave (and wake up)
        if self.state == "idle" and not self.path and not self._press and now > self.wave_ok_at:
            try:
                mx, my = self.win.winfo_pointerxy()
                if math.hypot(mx - self.fx, my - (self.fy - 70)) < NEAR:
                    self.wave_ok_at = now + 25
                    self.react("hop" if asleep else "wave")
            except tk.TclError:
                pass

        c, f = self.c, self.facing
        t = self.t

        def X(x: float) -> float:  # local x (facing right) to canvas x
            return CX + x * f

        if asleep:
            bob_hz, bob_px = 0.18, 1.2
        bob = math.sin(t * 2 * math.pi * bob_hz) * bob_px
        bob -= abs(math.sin(self.walk_phase)) * 3 * self.moving
        lean = 2.5 * self.moving  # leans into the walk
        sway = 0.0  # sideways sway while dancing (canvas pixels)
        lift = 0.0  # the whole robot off the ground (hops)
        stepping = self.moving  # how much the legs step
        if anim == "dance":
            sway = 6 * math.sin(t * 7)
            lift = -abs(math.sin(t * 7)) * 5
            stepping = max(stepping, 0.7)
            self.walk_phase += dt * 7
        elif anim == "hop":
            lift = -math.sin(math.pi * ap) * 18
        elif anim == "surprise":
            stepping = max(stepping, 0.6)
            self.walk_phase += dt * 14  # legs kick while it's held
        ground = FEET_Y + lift
        droop = 3 if anim == "sad" else 2 if asleep else 0
        up = ground + bob + 16 * self.sit + droop  # upper body baseline

        # gaze: toward the spot it points at, else the mouse
        gx, gy = 0.0, 0.0
        if self.point_at and now < self.point_until + 0.6:
            gx, gy = 1.0, max(-1.0, min(1.0, (self.point_at[1] - (self.fy - 100)) / 200))
        elif self.moving > 0.3:
            gx = 1.0
        elif bored or anim == "sad":
            gx, gy = 0.2 * math.sin(t * 0.4), 0.9
        else:
            try:
                mx, my = self.win.winfo_pointerxy()
                gx = max(-1.0, min(1.0, (mx - self.fx) / 350)) * f
                gy = max(-1.0, min(1.0, (my - (self.fy - 100)) / 350))
            except tk.TclError:
                pass
        if mood == "thinking":
            gx, gy = 0.3 * math.sin(t * 1.3), -1.0
        self.gaze = tuple(a + (b - a) * min(1.0, dt * 8) for a, b in zip(self.gaze, (gx, gy)))
        gx, gy = self.gaze

        # hover ring and jets
        pad = 18 + 6 * self.moving + 8 * self.sit
        shrink = 1 + lift / 40  # the ring shrinks while it's up in the air
        c.coords(self.i_pad, CX - pad * shrink, FEET_Y - 3, CX + pad * shrink, FEET_Y + 5)
        self._set(self.i_pad, outline=mix(DARK, col, 0.25 + 0.35 * self.moving))
        for i, jet in enumerate(self.i_jets):
            if self.climbing and self.moving > 0.2:
                hx = X((-1 if i == 0 else 1) * 9)
                fl = 9 + 6 * math.sin(t * 40 + i * 2)
                c.coords(jet, hx - 3.5, FEET_Y - 2, hx + 3.5, FEET_Y - 2, hx, FEET_Y - 2 + fl)
                self._set(jet, fill=mix(col, "#ffffff", 0.45), state="normal")
            else:
                self._set(jet, state="hidden")

        # legs and feet: a walking step while it moves or dances, splayed out when it sits
        for i, (leg, foot) in enumerate(zip(self.i_legs, self.i_feet)):
            side = -1 if i == 0 else 1
            ph = self.walk_phase + (0 if i == 0 else math.pi)
            sx = math.sin(ph) * 9 * stepping
            up_foot = max(0.0, math.cos(ph)) * 6 * stepping
            hip = (X(side * 9 + lean * 0.4) + sway, up - 36)
            fx = X(side * 9 + sx) + sway * 0.4 + side * f * 13 * self.sit
            fy = ground - 5 - up_foot + 2 * self.sit
            c.coords(leg, *hip, fx, fy)
            self._set(leg, fill=SHELL_HI)
            c.coords(foot, fx - 7, fy - 3, fx + 7, fy + 4)
            self._set(foot, fill=mix(SHELL_HI, col, 0.25))

        # arms: swing while walking, point at the spot, tap while typing, wave, dance...
        typing = now < self.type_until
        pointing = self.point_at is not None and now < self.point_until
        swing = math.sin(self.walk_phase) * 0.55 * self.moving
        for front in (False, True):
            side = 1 if front else -1
            sh = (X(side * 21 + lean) + sway, up - 66)
            a = None  # arm angle in the robot's own frame: 0 = forward/outward, pi/2 = down
            if typing:
                a = 0.55 + 0.25 * math.sin(t * 22 + (0 if front else math.pi))
            elif pointing and front:
                px, py = self.point_at
                lx = px - (self.fx - CX)  # the spot in canvas coordinates
                ly = py - (self.fy - FEET_Y)
                d = math.hypot(lx - sh[0], ly - sh[1]) or 1
                vx, vy = (lx - sh[0]) / d, (ly - sh[1]) / d
            elif anim == "dance":
                a = -0.5 - 0.7 * math.sin(t * 7 + (0 if front else math.pi))
            elif anim == "wave" and front:
                a = -1.25 + 0.45 * math.sin(t * 14)
            elif anim in ("surprise", "alert"):
                a = -1.2 + 0.15 * math.sin(t * 20 + side)
            elif anim == "hop":
                a = -0.3
            elif anim == "sad":
                a = math.pi / 2 + 0.05
            elif self.sit > 0.5:
                a = math.pi / 2 - 0.75  # hands on its lap
            if a is None and not (pointing and front):
                a = math.pi / 2 - 0.18 + (swing if front else -swing)
                vx, vy = math.cos(a) * side * f + 0.25 * side * f, math.sin(a)
            elif a is not None:
                vx, vy = math.cos(a) * side * f, math.sin(a)
            length = 26 if (pointing and front) else 22
            hx, hy = sh[0] + vx * length, sh[1] + vy * length
            arm, hand = (self.i_arm, self.i_hand) if front else (self.i_arm_back, self.i_hand_back)
            c.coords(arm, *sh, hx, hy)
            self._set(arm, fill=SHELL_HI if front else mix(SHELL_HI, DARK, 0.3))
            r = 5.5 if (pointing and front) else 5
            c.coords(hand, hx - r, hy - r, hx + r, hy + r)
            self._set(hand, fill=mix(SHELL_HI, col, 0.8 if (pointing and front) else 0.3))

        # body
        bx = X(lean) + sway
        c.coords(self.i_body, *rounded(bx - 21, up - 75, bx + 21, up - 32, 13))
        self._set(self.i_body, fill=SHELL, outline=mix(SHELL, col, 0.55))
        c.coords(self.i_belt, bx - 17, up - 39, bx + 17, up - 39)
        self._set(self.i_belt, fill=mix(SHELL, col, 0.3))
        hz = 0.12 if asleep else 0.25 if mood in ("idle", "watching") else 0.9
        breathe = 1 + 0.08 * math.sin(t * 2 * math.pi * hz)
        for i, item in enumerate(self.i_core):
            r = (9.5 - i * 3) * breathe
            c.coords(item, bx - r, up - 56 - r, bx + r, up - 56 + r)
            self._set(item, fill=mix(mix(SHELL, col, 0.5 + i * 0.25), "#ffffff", i * 0.25))
        for i, item in enumerate(self.i_ripples):
            if mood == "speaking" or anim == "dance":
                age = (t * 0.9 + i * 0.5) % 1.0
                r = 10 + 22 * age
                c.coords(item, bx - r, up - 56 - r, bx + r, up - 56 + r)
                self._set(item, outline=mix(DARK, col, 0.9 * (1 - age)), state="normal")
            else:
                self._set(item, state="hidden")

        # head (tilts its "chin" down when sad or asleep, bobs to the beat when dancing)
        hx = X(lean * 1.6) + sway * 1.3
        hy = up - 101 + droop
        c.coords(self.i_neck, hx - 6, hy + 18 - droop, hx + 6, up - 74)
        self._set(self.i_neck, fill=SHELL_HI)
        for i, bolt in enumerate(self.i_bolts):
            s = -1 if i == 0 else 1
            c.coords(bolt, hx + s * 28 - 4, hy - 4, hx + s * 28 + 4, hy + 4)
            self._set(bolt, fill=mix(SHELL_HI, col, 0.45))
        c.coords(self.i_head, *rounded(hx - 27, hy - 21, hx + 27, hy + 21, 17))
        self._set(self.i_head, fill=SHELL, outline=mix(SHELL, col, 0.6))
        c.coords(self.i_visor, *rounded(hx - 21, hy - 13, hx + 21, hy + 13, 11))
        self._set(self.i_visor, fill=VISOR, outline=mix(VISOR, col, 0.45))

        # eyes: look around, blink, squint happily, go wide, droop, or close to sleep
        ew = 4.0
        if now > self.blink_at:
            if now > self.blink_at + 0.13:
                self.blink_at = now + self.rnd.uniform(2.5, 6.0)
            eye_h = 1.0
        elif asleep:
            eye_h = 1.0
        elif anim in ("dance", "hop", "wave"):
            eye_h = 2.2  # happy squint
        elif anim in ("surprise", "alert"):
            eye_h, ew = 8.0, 5.5
        elif anim == "sad":
            eye_h = 3.0
        elif bored:
            eye_h = 3.5  # heavy eyelids
        elif mood == "speaking":
            eye_h = 4.0 + 1.5 * math.sin(t * 9)
        else:
            eye_h = 7.0
        eye_col = mix(col, "#ffffff", 0.35)
        for i, eye in enumerate(self.i_eyes):
            s = -1 if i == 0 else 1
            ex, ey = hx + s * 9 + gx * 4 * f, hy + gy * 3
            if anim in ("dance", "hop", "wave"):
                ey -= 1.5
            c.coords(eye, *rounded(ex - ew, ey - eye_h, ex + ew, ey + eye_h, min(3.5, eye_h)))
            self._set(eye, fill=eye_col, outline=eye_col)
        if mood == "watching" and not asleep:
            sx = hx + 17 * math.sin(t * 2.2)
            c.coords(self.i_scan, sx, hy - 10, sx, hy + 10)
            self._set(self.i_scan, fill=mix(VISOR, col, 0.8), state="normal")
        else:
            self._set(self.i_scan, state="hidden")

        # antenna (droops when sad or asleep, springs while dancing)
        sway_a = math.sin(t * (9 if anim == "dance" else 1.7)) * (5 if anim == "dance" else 2) + lean * 1.5 * f
        bend = 5 * f if (anim == "sad" or asleep) else 0
        c.coords(self.i_antenna, hx, hy - 21, hx + 3 * f + sway_a + bend, hy - 34 + abs(bend) * 0.6)
        self._set(self.i_antenna, fill=SHELL_HI)
        pulse = 0.5 + 0.5 * math.sin(t * (8 if mood in ("thinking", "working") or anim == "dance" else 2.5))
        if asleep:
            pulse *= 0.3
        r = 3.5 + pulse
        tx, ty = hx + 3 * f + sway_a + bend, hy - 37 + abs(bend) * 0.6
        c.coords(self.i_tip, tx - r, ty - r, tx + r, ty + r)
        self._set(self.i_tip, fill=mix(mix(SHELL, col, 0.6), "#ffffff", 0.5 * pulse))

        # thinking: three dots over its head
        for i, dot in enumerate(self.i_dots):
            if mood == "thinking":
                rise = max(0.0, math.sin(t * 6 - i * 0.7)) * 4
                dx, dy = hx + 16 + i * 9, hy - 40 - rise - i * 3
                c.coords(dot, dx - 2.5, dy - 2.5, dx + 2.5, dy + 2.5)
                self._set(dot, fill=mix(col, "#ffffff", 0.3), state="normal")
            else:
                self._set(dot, state="hidden")

        # typing: little sparks where its hands tap
        for i, spark in enumerate(self.i_keys):
            if typing:
                age = (t * 3 + i / 4) % 1.0
                kx = X((-12 if i % 2 else 12) + (i - 1.5) * 3)
                ky = up - 36 - age * 14
                r = 2 * (1 - age)
                c.coords(spark, kx - r, ky - r, kx + r, ky + r)
                self._set(spark, fill=mix(DARK, mix(col, "#ffffff", 0.4), 1 - age), state="normal")
            else:
                self._set(spark, state="hidden")

        # dancing: music notes float up
        for i, note in enumerate(self.i_notes):
            if anim == "dance":
                age = (t * 0.8 + i * 0.5) % 1.0
                nx = hx + (30 if i == 0 else -30) + 4 * math.sin(t * 5 + i)
                c.coords(note, nx, hy - 10 - age * 34)
                self._set(note, fill=mix(DARK, mix(col, "#ffffff", 0.3), 1 - age * 0.8), state="normal")
            else:
                self._set(note, state="hidden")

        # dozing: z z z drift up and away
        for i, z in enumerate(self.i_zs):
            if asleep:
                age = (t * 0.35 + i / 3) % 1.0
                c.coords(z, hx + 18 + age * 22, hy - 22 - age * 34)
                self._set(z, fill=mix(DARK, mix(col, "#ffffff", 0.4), 1 - age), state="normal")
            else:
                self._set(z, state="hidden")

        # something to say (or it got picked up): "!"
        if anim in ("alert", "surprise"):
            c.coords(self.i_bang, hx + 22 * f, hy - 34 - 3 * abs(math.sin(t * 10)))
            self._set(self.i_bang, fill=mix(col, "#ffffff", 0.4), state="normal")
        else:
            self._set(self.i_bang, state="hidden")

    def _tick(self) -> None:
        try:
            if self.win.winfo_viewable():
                self.step()
        except tk.TclError:
            return  # the robot was closed
        busy = self.path or self.current_mood() not in ("idle", "watching") or self.moving > 0 \
            or time.monotonic() < max(self.type_until, self.point_until) or self._playing() \
            or 0.01 < self.sit < 0.99
        self.win.after(16 if self.path else 33 if busy else 50, self._tick)

    # ---- mouse ----------------------------------------------------------------------------------

    def _on_press(self, e) -> None:
        self._press = (e.x_root - round(self.fx), e.y_root - round(self.fy))
        self._dragged = False

    def _on_drag(self, e) -> None:
        if not self._press:
            return
        x, y = e.x_root - self._press[0], e.y_root - self._press[1]
        if abs(x - self.fx) + abs(y - self.fy) > 2:
            if not self._dragged:
                self.anim = ("surprise", time.monotonic(), 3600)  # until it's put down
                self.last_active = time.monotonic()
            self._dragged = True
            self.path = None
        self.fx = min(max(x, CX), self.sw - (W - CX))
        self.fy = min(max(y, TOP + 6), self.sh - (H - FEET_Y))
        self._place()

    def _on_release(self, _e) -> None:
        if self._dragged:
            self.home = (self.fx, self.fy)
            self.on_moved(*self._win_xy())
            self.anim = ("hop", time.monotonic(), REACTIONS["hop"])  # lands with a bounce
        else:
            self.root.after(250, self._single_click)  # wait to see if it's a double-click
        self._press = None

    def _single_click(self) -> None:
        if not self._dragged:
            self.react("hop")
            self.actions["ask"]()

    def _menu(self, e) -> None:
        try:
            self.menu.tk_popup(e.x_root, e.y_root)
        finally:
            self.menu.grab_release()

    def _toggle_wander(self) -> None:
        self.wander = self.wander_var.get()
        if "wander" in self.actions:
            self.actions["wander"](self.wander)
