"""JARVIS's look: one palette and a few drawing helpers shared by the window, the orb and the
bubbles. A dark navy background with a cyan "arc reactor" glow."""

from __future__ import annotations

import sys
import tkinter as tk
from tkinter import ttk

# Palette
BG = "#070b16"  # window background
PANEL = "#0d1424"  # chat and input panels
PANEL_2 = "#121c31"  # raised: buttons, the user's messages
LINE = "#1e2a44"  # borders
FG = "#e6edf7"  # main text
DIM = "#7f8ba3"  # secondary text
ACCENT = "#22d3ee"  # cyan
ACCENT_DEEP = "#0891b2"
GLOW = "#a5f3fc"
WORK = "#fbbf24"  # amber: working
WATCH = "#a78bfa"  # violet: watching
WARN = "#fbbf24"
DANGER = "#f87171"
KEY = "#010203"  # drawn as transparent on Windows (round orb, rounded bubbles)

UI_FONT = "Segoe UI" if sys.platform == "win32" else "DejaVu Sans"
TITLE_FONT = ("Segoe UI Semibold" if sys.platform == "win32" else "DejaVu Sans", 15)


def font(size: int = 10, weight: str = "normal", slant: str = "roman") -> tuple:
    return (UI_FONT, size, weight, slant) if slant != "roman" else (UI_FONT, size, weight)


def mix(a: str, b: str, t: float) -> str:
    """Blend two #rrggbb colors: t=0 gives a, t=1 gives b."""
    t = min(max(t, 0.0), 1.0)
    ca = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(ca, cb))


def rounded_rect(canvas: tk.Canvas, x0, y0, x1, y1, r, **kw) -> int:
    """A rounded rectangle on a canvas (a smoothed polygon)."""
    r = max(0, min(r, (x1 - x0) / 2, (y1 - y0) / 2))
    pts = [x0 + r, y0, x1 - r, y0, x1, y0, x1, y0 + r, x1, y1 - r, x1, y1,
           x1 - r, y1, x0 + r, y1, x0, y1, x0, y1 - r, x0, y0 + r, x0, y0]
    return canvas.create_polygon(pts, smooth=True, splinesteps=12, **kw)


def draw_reactor(canvas: tk.Canvas, size: int, color: str, phase: float = 0.0, active: bool = False,
                 bg: str = BG, eye: str | None = None) -> None:
    """The JARVIS 'arc reactor' emblem: a soft glow, a ring of segments that turns while JARVIS
    works, and a bright core."""
    c, s = canvas, size
    c.delete("all")
    cx = cy = s / 2
    # soft outer glow
    for i in range(6, 0, -1):
        r = s / 2 - 1 - (6 - i) * 0.6
        c.create_oval(cx - r, cy - r, cx + r, cy + r, outline="", fill=mix(bg, color, 0.05 * (7 - i)))
    # dark body
    r = s * 0.42
    c.create_oval(cx - r, cy - r, cx + r, cy + r, fill="#06101f", outline=mix("#06101f", color, 0.55), width=1)
    # segmented ring
    r = s * 0.35
    segments = 8
    for k in range(segments):
        start = phase + k * 360 / segments
        bright = 0.95 if active and k == int(phase / 45) % segments else 0.7
        c.create_arc(cx - r, cy - r, cx + r, cy + r, start=start, extent=360 / segments - 14,
                     style="arc", outline=mix("#06101f", color, bright), width=max(2, s // 22))
    # core
    for i, (rr, t) in enumerate(((0.22, 0.45), (0.17, 0.75), (0.11, 1.0))):
        r = s * rr
        c.create_oval(cx - r, cy - r, cx + r, cy + r, outline="", fill=mix(color, "#ffffff", t * 0.6))
    if eye:
        r = s * 0.05
        c.create_oval(cx - r * 2, cy + s * 0.27 - r, cx + r * 2, cy + s * 0.27 + r, fill=eye, outline="")


def style_ttk(root: tk.Tk) -> None:
    """Flat, dark ttk buttons and combo boxes that match the palette."""
    style = ttk.Style(root)
    try:
        style.theme_use("clam")
    except tk.TclError:
        pass
    style.configure("TButton", background=PANEL_2, foreground=FG, bordercolor=LINE, lightcolor=PANEL_2,
                    darkcolor=PANEL_2, focuscolor=PANEL_2, padding=(12, 6), font=font(10))
    style.map("TButton", background=[("disabled", PANEL), ("active", LINE)],
              foreground=[("disabled", DIM)])
    style.configure("Accent.TButton", background=ACCENT_DEEP, foreground="#ffffff", bordercolor=ACCENT_DEEP,
                    lightcolor=ACCENT_DEEP, darkcolor=ACCENT_DEEP, font=font(10, "bold"))
    style.map("Accent.TButton", background=[("disabled", PANEL_2), ("active", ACCENT)],
              foreground=[("disabled", DIM)])
    style.configure("Stop.TButton", foreground=DANGER)
    style.map("Stop.TButton", foreground=[("disabled", DIM)])
    style.configure("TCombobox", fieldbackground=PANEL_2, background=PANEL_2, foreground=FG,
                    arrowcolor=ACCENT, bordercolor=LINE, lightcolor=PANEL_2, darkcolor=PANEL_2)
    style.map("TCombobox", fieldbackground=[("readonly", PANEL_2)], foreground=[("readonly", FG)])
    root.option_add("*TCombobox*Listbox.background", PANEL_2)
    root.option_add("*TCombobox*Listbox.foreground", FG)
    root.option_add("*TCombobox*Listbox.selectBackground", ACCENT_DEEP)
    root.option_add("*Menu.background", PANEL)
    root.option_add("*Menu.foreground", FG)
    root.option_add("*Menu.activeBackground", ACCENT_DEEP)
    root.option_add("*Menu.activeForeground", "#ffffff")
    root.option_add("*Menu.relief", "flat")
