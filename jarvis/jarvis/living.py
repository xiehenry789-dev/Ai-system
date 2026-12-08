"""The living JARVIS orb: a breathing core of light with particles orbiting it in tilted rings,
like a small energy field, plus ripples when it talks and sparks when it works.

It draws on a Tk canvas. All shapes are made once and only moved or recolored each frame, so
it stays light on the computer (about 60 small shapes, 30 frames a second).

Moods:
- idle:     calm cyan, slow orbits, slow breathing
- thinking: particles speed up and pull in toward the core, the core flickers brighter
- working:  amber, fast orbits, sparks flying off the core
- speaking: ripples of light spreading out from the core
- watching: violet, slow orbits, a scanning arc
"""

from __future__ import annotations

import math
import random
import time
import tkinter as tk

from .theme import ACCENT, WATCH, WORK, mix

MOODS = {
    #           color    speed  radius  breathe(Hz) breathe(amount) sparks ripples
    "idle":     (ACCENT, 0.55,  1.00,   0.22,       0.06,           0,     0),
    "thinking": ("#7dd3fc", 1.7, 0.80,  0.9,        0.12,           0,     0),
    "working":  (WORK,   2.4,   0.95,   0.7,        0.10,           1,     0),
    "speaking": (ACCENT, 0.9,   1.05,   1.6,        0.14,           0,     1),
    "watching": (WATCH,  0.45,  1.00,   0.18,       0.06,           0,     0),
}

PARTICLES = 44
SPARKS = 10
RIPPLES = 3
PLANES = (0.0, math.pi / 3, 2 * math.pi / 3)  # three tilted orbital rings


def _rgb(c: str) -> tuple[float, float, float]:
    return int(c[1:3], 16), int(c[3:5], 16), int(c[5:7], 16)


def _hex(r: float, g: float, b: float) -> str:
    return "#%02x%02x%02x" % (max(0, min(255, round(r))), max(0, min(255, round(g))),
                              max(0, min(255, round(b))))


class LivingOrb:
    def __init__(self, canvas: tk.Canvas, size: int, dark: str = "#04080f") -> None:
        self.c, self.size, self.dark = canvas, size, dark
        self.cx = self.cy = size / 2
        self.mood = "idle"
        self.color = _rgb(ACCENT)  # current color, eased toward the mood's color
        self.speed = 0.55
        self.radius = 1.0
        self.t = 0.0
        self.last = time.monotonic()
        rnd = random.Random(7)
        c = self.c
        s = size

        # soft glow behind everything
        self.glow = [c.create_oval(0, 0, 0, 0, outline="", fill=dark) for _ in range(4)]
        # ripples (speaking)
        self.ripples = [c.create_oval(0, 0, 0, 0, outline=dark, width=2) for _ in range(RIPPLES)]
        self.ripple_age = [i / RIPPLES for i in range(RIPPLES)]
        # orbit guide rings, very faint
        self.rings = [c.create_line(0, 0, 0, 0, fill=dark, smooth=True, width=1) for _ in PLANES]
        # particles
        self.parts = []
        for i in range(PARTICLES):
            plane = PLANES[i % len(PLANES)]
            self.parts.append({
                "id": c.create_oval(0, 0, 0, 0, outline="", fill=dark),
                "plane": plane + rnd.uniform(-0.12, 0.12),
                "r": rnd.uniform(0.30, 0.46) * s,
                "a": rnd.uniform(0, 2 * math.pi),
                "w": rnd.uniform(0.7, 1.3) * (1 if i % 2 else 1.15),
                "size": rnd.uniform(1.6, 3.2) * s / 100,
            })
        # core
        self.core = [c.create_oval(0, 0, 0, 0, outline="", fill=dark) for _ in range(4)]
        self.scan = c.create_arc(0, 0, 0, 0, start=0, extent=40, style="arc", outline=dark, width=2)
        # sparks (working)
        self.sparks = [{"id": c.create_oval(0, 0, 0, 0, outline="", fill=dark),
                        "a": rnd.uniform(0, 2 * math.pi), "d": rnd.uniform(0, 1),
                        "v": rnd.uniform(0.6, 1.2)} for _ in range(SPARKS)]
        self.rnd = rnd
        self._fills: dict = {}  # item -> last color, so unchanged colors aren't sent to Tk again

    def _fill(self, item, color: str, key: str = "fill") -> None:
        if self._fills.get((item, key)) != color:
            self._fills[(item, key)] = color
            self.c.itemconfigure(item, **{key: color})

    # ---- control -------------------------------------------------------------------------------

    def set_mood(self, mood: str) -> None:
        if mood in MOODS:
            self.mood = mood

    # ---- one frame -----------------------------------------------------------------------------

    def step(self) -> None:
        now = time.monotonic()
        dt = min(0.1, now - self.last)
        self.last = now
        self.t += dt
        color, speed, radius, freq, amount, sparks, ripples = MOODS[self.mood]
        ease = min(1.0, dt * 3)
        target = _rgb(color)
        self.color = tuple(a + (b - a) * ease for a, b in zip(self.color, target))
        self.speed += (speed - self.speed) * ease
        self.radius += (radius - self.radius) * ease
        col = _hex(*self.color)
        dark = self.dark
        c, cx, cy, s = self.c, self.cx, self.cy, self.size
        breathe = 1 + amount * math.sin(self.t * 2 * math.pi * freq)
        if self.mood == "thinking":
            breathe += 0.05 * math.sin(self.t * 23) * math.sin(self.t * 7)  # flicker

        # glow
        for i, item in enumerate(self.glow):
            r = s * (0.48 - i * 0.05) * (0.97 + 0.03 * breathe)
            c.coords(item, cx - r, cy - r, cx + r, cy + r)
            self._fill(item, mix(dark, col, 0.06 + i * 0.045))

        # orbit guides
        for item, plane in zip(self.rings, PLANES):
            pts = []
            r = s * 0.38 * self.radius
            for k in range(0, 25):
                a = k / 24 * 2 * math.pi
                x, y = r * math.cos(a), r * math.sin(a) * 0.32
                pts += [cx + x * math.cos(plane) - y * math.sin(plane),
                        cy + x * math.sin(plane) + y * math.cos(plane)]
            c.coords(item, *pts)
            self._fill(item, mix(dark, col, 0.22))

        # particles
        for p in self.parts:
            p["a"] += dt * self.speed * p["w"]
            a, r, plane = p["a"], p["r"] * self.radius, p["plane"]
            if self.mood == "thinking":
                r *= 0.9 + 0.1 * math.sin(self.t * 3 + p["w"] * 5)
            x, y = r * math.cos(a), r * math.sin(a) * 0.32
            px = cx + x * math.cos(plane) - y * math.sin(plane)
            py = cy + x * math.sin(plane) + y * math.cos(plane)
            depth = round((math.sin(a) + 1) * 3) / 6  # 0 = behind, 1 = in front, in 7 steps
            size = p["size"] * (0.6 + 0.8 * depth)
            c.coords(p["id"], px - size, py - size, px + size, py + size)
            self._fill(p["id"], mix(dark, mix(col, "#ffffff", 0.35 * depth), 0.35 + 0.65 * depth))

        # core: layers of light that breathe
        for i, item in enumerate(self.core):
            r = s * (0.16 - i * 0.032) * breathe
            c.coords(item, cx - r, cy - r, cx + r, cy + r)
            self._fill(item, mix(mix(dark, col, 0.55 + i * 0.15), "#ffffff", i * 0.22))

        # watching: a slow scanning arc
        if self.mood == "watching":
            r = s * 0.27
            c.coords(self.scan, cx - r, cy - r, cx + r, cy + r)
            c.itemconfigure(self.scan, start=(self.t * 90) % 360, outline=mix(dark, col, 0.9))
            c.itemconfigure(self.scan, state="normal")
        else:
            c.itemconfigure(self.scan, state="hidden")

        # speaking: ripples spreading out from the core
        for i, item in enumerate(self.ripples):
            if ripples:
                self.ripple_age[i] = (self.ripple_age[i] + dt * 0.8) % 1.0
                age = self.ripple_age[i]
                r = s * (0.16 + 0.32 * age)
                c.coords(item, cx - r, cy - r, cx + r, cy + r)
                c.itemconfigure(item, outline=mix(dark, col, 0.9 * (1 - age)), state="normal")
            else:
                c.itemconfigure(item, state="hidden")

        # working: sparks thrown off the core
        for sp in self.sparks:
            if sparks:
                sp["d"] += dt * sp["v"]
                if sp["d"] > 1:
                    sp["d"], sp["a"] = 0.0, self.rnd.uniform(0, 2 * math.pi)
                d = s * (0.12 + 0.36 * sp["d"])
                x, y = cx + d * math.cos(sp["a"]), cy + d * math.sin(sp["a"])
                z = s / 70 * (1 - sp["d"] * 0.6)
                c.coords(sp["id"], x - z, y - z, x + z, y + z)
                c.itemconfigure(sp["id"], fill=mix(dark, mix(col, "#ffffff", 0.4), 1 - sp["d"]),
                                state="normal")
            else:
                c.itemconfigure(sp["id"], state="hidden")
