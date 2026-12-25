"""JARVIS desktop app: a chat window, a Stop button, and pop-up confirmations.

Start it with `pythonw -m jarvis.gui` (no console window) or from the desktop shortcut the
Windows installer makes. The agent runs on a background thread; everything it wants to show
or ask goes through a queue that the Tk main loop drains.
"""

from __future__ import annotations

import logging
import os
import queue
import sys
import threading
import time
import tkinter as tk
from pathlib import Path
from tkinter import filedialog, messagebox, simpledialog, ttk
from tkinter.scrolledtext import ScrolledText

from .companion import MAX_DAILY_CAP, MIN_INTERVAL, Companion, ObservationLog
from . import files as filekit
from .guard import Guard
from .live_gui import LIVE_HOTKEY_TEXT, LiveMixin
from .memory import Memory
from .skills import output_dir as skill_folder
from .topbar import WIDTH as BAR_WIDTH, TopBar
from .robot import Robot
from .takeover import Takeover
from .presence import (HOTKEY_TEXT, WATCH, Bubble, Hotkey, Orb, QuickAsk, enable_file_drop,
                       set_capture_excluded, set_start_with_windows, starts_with_windows)
from .providers import (APP_NAME, DEFAULT_PROVIDER, PROVIDERS, Provider, app_dir, forget_key,
                        friendly_error, load_key, load_settings, make_agent, model_for,
                        provider_for_key, save_key, save_settings)

logging.basicConfig(
    filename=app_dir() / "jarvis.log",
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
)
log = logging.getLogger("jarvis")


# ---- the status bar shown while the main window is hidden ------------------------------------

class StatusBar:
    """A small always-on-top line near the bottom-right corner saying what JARVIS is doing.

    Mouse clicks go straight through it (on Windows), so JARVIS can't click it by mistake and it
    never takes the keyboard focus from the app JARVIS is working in."""

    def __init__(self, root: tk.Tk) -> None:
        self.win = tk.Toplevel(root)
        self.win.withdraw()
        self.win.overrideredirect(True)
        self.win.attributes("-topmost", True)
        try:
            self.win.attributes("-alpha", 0.9)
        except tk.TclError:
            pass
        self.win.configure(bg=PANEL, highlightthickness=1, highlightbackground=ACCENT)
        tk.Label(self.win, text="JARVIS", fg=ACCENT, bg=PANEL,
                 font=("Segoe UI", 9, "bold")).pack(side="left", padx=(10, 6), pady=6)
        self.label = tk.Label(self.win, text="", fg=FG, bg=PANEL, font=("Segoe UI", 9), anchor="w")
        self.label.pack(side="left", padx=(0, 10), pady=6)
        self.visible = False
        self._click_through()

    def _click_through(self) -> None:
        if sys.platform != "win32":
            return
        try:
            import ctypes

            self.win.update_idletasks()
            hwnd = ctypes.windll.user32.GetParent(self.win.winfo_id()) or self.win.winfo_id()
            GWL_EXSTYLE, LAYERED, TRANSPARENT, TOOLWINDOW, NOACTIVATE = -20, 0x80000, 0x20, 0x80, 0x8000000
            style = ctypes.windll.user32.GetWindowLongW(hwnd, GWL_EXSTYLE)
            ctypes.windll.user32.SetWindowLongW(hwnd, GWL_EXSTYLE,
                                                style | LAYERED | TRANSPARENT | TOOLWINDOW | NOACTIVATE)
        except Exception:
            log.exception("Could not make the status bar click-through")

    def show(self, text: str) -> None:
        text = " ".join(text.split())
        self.label.config(text=text if len(text) <= 70 else text[:67] + "…")
        self.win.update_idletasks()
        w, h = self.win.winfo_reqwidth(), self.win.winfo_reqheight()
        sw, sh = self.win.winfo_screenwidth(), self.win.winfo_screenheight()
        self.win.geometry(f"+{sw - w - 16}+{sh - h - 64}")  # above the taskbar
        if not self.visible:
            self.win.deiconify()
            self.visible = True

    def hide(self) -> None:
        if self.visible:
            self.win.withdraw()
            self.visible = False


# ---- "your turn": a step JARVIS hands to the user ------------------------------------------

class HandOver:
    """A small always-on-top box in the bottom-right corner: JARVIS stops and the user does one
    step themselves on the page (ticking an agreement, typing a code), then presses Done. It
    doesn't block the rest of the screen, so the user can work in the browser while it's up."""

    def __init__(self, root: tk.Tk, text: str, details: str, reply: queue.Queue) -> None:
        self.reply = reply
        self.win = tk.Toplevel(root)
        self.win.title("JARVIS – your turn")
        self.win.attributes("-topmost", True)
        self.win.configure(bg=PANEL, highlightthickness=2, highlightbackground=WARN)
        self.win.resizable(False, False)
        self.win.protocol("WM_DELETE_WINDOW", lambda: self.finish(False))
        tk.Label(self.win, text="Your turn", fg=WARN, bg=PANEL,
                 font=font(12, "bold")).pack(anchor="w", padx=14, pady=(12, 4))
        body = text + (f"\n\n{details}" if details else "")
        tk.Label(self.win, text=body, fg=FG, bg=PANEL, font=font(10), wraplength=320,
                 justify="left").pack(anchor="w", padx=14)
        tk.Label(self.win, text="JARVIS waits and won't touch the screen until you press Done.",
                 fg=DIM, bg=PANEL, font=font(9), wraplength=320, justify="left").pack(anchor="w", padx=14,
                                                                                   pady=(8, 0))
        row = tk.Frame(self.win, bg=PANEL)
        row.pack(fill="x", padx=14, pady=12)
        ttk.Button(row, text="Done – carry on", command=lambda: self.finish(True)).pack(side="right")
        ttk.Button(row, text="Stop the setup", command=lambda: self.finish(False)).pack(side="right", padx=8)
        self.win.update_idletasks()
        w, h = self.win.winfo_reqwidth(), self.win.winfo_reqheight()
        sw, sh = self.win.winfo_screenwidth(), self.win.winfo_screenheight()
        self.win.geometry(f"+{sw - w - 24}+{sh - h - 72}")
        self.win.bell()

    def finish(self, done: bool) -> None:
        if self.reply is None:
            return
        self.reply.put((done, ""))
        self.reply = None
        self.win.destroy()


# ---- the window -------------------------------------------------------------------------------

from .theme import (ACCENT, BG, DIM, FG, GLOW, LINE, PANEL, PANEL_2, TITLE_FONT, WARN, WORK,  # noqa: E402
                    draw_reactor, font, style_ttk)


class JarvisApp(LiveMixin):
    def __init__(self, root: tk.Tk, client=None, background: bool = False) -> None:
        self.root = root
        self.reply: list[str] = []  # what JARVIS says during the current task
        self.quick_task = False  # the task came from the orb's quick-ask box
        self.hinted_close = False
        self.events: queue.Queue = queue.Queue()
        self.worker: threading.Thread | None = None
        self.jarvis = None
        self._client = client  # tests inject a client; normally built from the saved key
        self.settings = load_settings()
        self.provider: Provider | None = PROVIDERS.get(self.settings.get("provider", ""))
        self.memory = Memory(app_dir())
        self.pending: list = []  # files attached to the next message (files.Attachment)
        self.last_request = ""
        self.companion = Companion(ObservationLog(app_dir() / "observations.jsonl"), self.settings)
        self.side_worker: threading.Thread | None = None  # watch-mode looks and daily reports
        if self.companion.enabled:  # first look a few minutes after start, not during start-up
            self.companion.last_look = self.companion.clock() - max(0, self.companion.interval * 60 - 180)

        root.title(APP_NAME)
        root.geometry("560x680")
        root.minsize(420, 420)
        root.configure(bg=BG)
        icon = Path(__file__).with_name("jarvis.ico")
        if icon.exists() and sys.platform == "win32":
            try:
                root.iconbitmap(default=str(icon))
            except tk.TclError:
                pass

        self.takeover = Takeover(on_stop=lambda: self.events.put(("esc_stop",))).start()
        self.guard = Guard(self._confirm_from_worker)
        self._build_menu()
        self._build_widgets()
        self.status_bar = StatusBar(root)
        self.orb: Orb | None = None
        self.bubble = Bubble(root)
        self.quick = QuickAsk(root, self.ask_quick)
        if self.settings.get("orb", True):
            self._make_orb()
        self.hotkey = Hotkey(lambda: self.events.put(("hotkey",)))
        self.live_hotkey = Hotkey(lambda: self.events.put(("live_hotkey",)), "L")
        if background and self.orb:
            root.withdraw()  # started with Windows: just the orb
        enable_file_drop(root, lambda paths: self.events.put(("files", paths)))
        root.protocol("WM_DELETE_WINDOW", self.on_close)
        root.after(50, self._drain)
        root.after(100, self._start)
        root.after(30_000, self._watch_tick)
        root.bind("<FocusIn>", lambda _e: root.title(APP_NAME))

    # -- layout --

    def _build_menu(self) -> None:
        bar = tk.Menu(self.root)
        settings = tk.Menu(bar, tearoff=0)
        settings.add_command(label="AI service (free or paid)…", command=self.choose_provider)
        settings.add_command(label="Change API key…", command=self.change_key)
        settings.add_command(label="Use Claude Fable 5.2 (Anthropic key)…", command=self.use_claude)
        settings.add_command(label="Forget API key", command=self.remove_key)
        settings.add_separator()
        self.bar_var = tk.BooleanVar(value=self.settings.get("status_bar", True))
        settings.add_checkbutton(label="Show what JARVIS is doing while its window is hidden",
                                 variable=self.bar_var, command=self._toggle_bar)
        self.orb_var = tk.BooleanVar(value=self.settings.get("orb", True))
        settings.add_checkbutton(label="Show JARVIS on the desktop", variable=self.orb_var,
                                 command=self._toggle_orb)
        self.style_var = tk.StringVar(value=self.desktop_style())
        settings.add_radiobutton(label="    as a bar at the top of the screen", value="bar",
                                 variable=self.style_var, command=self._change_style)
        settings.add_radiobutton(label="    as a floating orb", value="orb",
                                 variable=self.style_var, command=self._change_style)
        settings.add_radiobutton(label="    as a robot pet that walks to what it's doing", value="robot",
                                 variable=self.style_var, command=self._change_style)
        self.startup_var = tk.BooleanVar(value=starts_with_windows())
        settings.add_checkbutton(label="Start JARVIS with Windows", variable=self.startup_var,
                                 command=self._toggle_startup)
        settings.add_separator()
        trading = tk.Menu(settings, tearoff=0)
        trading.add_command(label="Show Alpaca setup…", command=self.alpaca_status)
        trading.add_command(label="Show my Alpaca login password…", command=self.alpaca_password)
        trading.add_command(label="Forget Alpaca keys and password", command=self.alpaca_forget)
        settings.add_cascade(label="Alpaca paper trading", menu=trading)
        settings.add_separator()
        settings.add_command(label="Open log folder", command=lambda: self._open(app_dir()))
        bar.add_cascade(label="Settings", menu=settings)
        self._build_live_menu(bar)
        watch = tk.Menu(bar, tearoff=0)
        watch.add_command(label="What did you notice today?", command=self.daily_report)
        watch.add_command(label="How often to look…", command=self.watch_settings)
        watch.add_command(label="Forget everything noticed", command=self.forget_observations)
        bar.add_cascade(label="Watch mode", menu=watch)
        mem = tk.Menu(bar, tearoff=0)
        mem.add_command(label="What JARVIS remembers…", command=self.show_memory)
        self.memory_var = tk.BooleanVar(value=self.settings.get("memory", True))
        mem.add_checkbutton(label="Remember things between sessions", variable=self.memory_var,
                            command=self._toggle_memory)
        self.history_var = tk.BooleanVar(value=self.settings.get("remember_chats", True))
        mem.add_checkbutton(label="Remember our recent conversations", variable=self.history_var,
                            command=self._toggle_history)
        mem.add_separator()
        mem.add_command(label="Forget past conversations", command=self.forget_history)
        mem.add_command(label="Forget everything", command=self.forget_everything)
        bar.add_cascade(label="Memory", menu=mem)
        sk = tk.Menu(bar, tearoff=0)
        for label, starter in (("Writing: an email, essay or story…", "Help me write "),
                               ("Writing: fix up my text…", "Proofread and improve this, keeping my voice: "),
                               ("Design: a color palette…", "Make me a color palette for "),
                               ("Design: a logo…", "Design a simple logo for "),
                               ("Design: critique what's on my screen", "Give me design feedback on what's on my screen."),
                               ("Study: explain something…", "Explain step by step: "),
                               ("Study: quiz me…", "Quiz me on "),
                               ("Coding: Roblox or Python help…", "Help me code "),
                               ("Trading: set up Alpaca paper trading", "Set up an Alpaca paper trading account for me. "),
                               ("Trading: my paper portfolio", "How's my Alpaca paper portfolio doing?")):
            sk.add_command(label=label, command=lambda t=starter: self._start_with(t))
        sk.add_separator()
        sk.add_command(label="Chess: watch JARVIS play a full game", command=lambda: self.open_chess("watch"))
        sk.add_command(label="Chess: play against JARVIS", command=lambda: self.open_chess("white"))
        sk.add_separator()
        sk.add_command(label="Open my JARVIS Creations folder (things JARVIS made)",
                       command=lambda: self._open(skill_folder()))
        bar.add_cascade(label="Skills", menu=sk)
        self.root.config(menu=bar)

    def _build_widgets(self) -> None:
        style_ttk(self.root)
        top = tk.Frame(self.root, bg=BG)
        top.pack(fill="x", padx=16, pady=(14, 8))
        self.emblem = tk.Canvas(top, width=38, height=38, bg=BG, highlightthickness=0)
        self.emblem.pack(side="left")
        self._emblem_phase = 0.0
        draw_reactor(self.emblem, 38, ACCENT, bg=BG)
        titles = tk.Frame(top, bg=BG)
        titles.pack(side="left", padx=(10, 0))
        tk.Label(titles, text="J.A.R.V.I.S.", fg=FG, bg=BG, font=TITLE_FONT).pack(anchor="w")
        self.status = tk.Label(titles, text="Starting…", fg=DIM, bg=BG, font=font(9))
        self.status.pack(anchor="w")
        self.new_btn = ttk.Button(top, text="New chat", width=9, command=self.new_chat)
        self.new_btn.pack(side="right")
        self.live_btn = ttk.Button(top, text="Go live", width=8, command=self.toggle_live, style="Accent.TButton")
        self.live_btn.pack(side="right", padx=(0, 8))
        tk.Frame(self.root, bg=LINE, height=1).pack(fill="x", padx=16)

        self.log = ScrolledText(
            self.root, wrap="word", bg=PANEL, fg=FG, insertbackground=FG, relief="flat", bd=0,
            font=font(10), padx=14, pady=12, state="disabled", highlightthickness=0,
            spacing1=2, spacing3=2,
        )
        try:
            self.log.vbar.configure(bg=PANEL, troughcolor=PANEL, activebackground=LINE, bd=0,
                                    highlightthickness=0, width=10, relief="flat")
        except tk.TclError:
            pass
        self._log_pack = dict(fill="both", expand=True, padx=16, pady=10)
        self.log.tag_config("you", foreground=ACCENT, font=font(10, "bold"), spacing1=12)
        self.log.tag_config("jarvis", foreground=FG, lmargin2=4)
        self.log.tag_config("name", foreground=GLOW, font=font(10, "bold"), spacing1=12)
        self.log.tag_config("note", foreground=DIM, font=font(9), lmargin1=14, lmargin2=14)
        self.log.tag_config("warn", foreground=WARN)
        self.log.tag_config("aside", foreground="#c4b5fd", font=font(10, slant="italic"))

        opts = tk.Frame(self.root, bg=BG)
        opts.pack(fill="x", padx=16)
        self.step_var = tk.BooleanVar(value=True)
        self.hide_var = tk.BooleanVar(value=True)
        self.effort_var = tk.StringVar(value="medium")
        self.effort = "medium"  # a copy that other threads may read
        self.effort_var.trace_add("write", lambda *_: setattr(self, "effort", self.effort_var.get()))
        self.watch_var = tk.BooleanVar(value=self.companion.enabled)
        for text, var, cmd in (("Ask before every action", self.step_var, None),
                               ("Hide while working", self.hide_var, None),
                               ("Watch & comment", self.watch_var, self._toggle_watch)):
            tk.Checkbutton(opts, text=text, variable=var, bg=BG, fg=DIM, selectcolor=PANEL_2,
                           activebackground=BG, activeforeground=FG, highlightthickness=0,
                           bd=0, font=font(9), command=cmd).pack(side="left", padx=(0, 12))
        ttk.Combobox(top, textvariable=self.effort_var, width=7, state="readonly",
                     values=["low", "medium", "high", "xhigh", "max"]).pack(side="right", padx=(0, 10))
        tk.Label(top, text="Effort", bg=BG, fg=DIM, font=font(9)).pack(side="right", padx=4)

        bottom = tk.Frame(self.root, bg=BG)
        btns = tk.Frame(bottom, bg=BG)
        btns.pack(side="right", fill="y", padx=(10, 0))
        self.send_btn = ttk.Button(btns, text="Send", command=self.send, style="Accent.TButton")
        self.send_btn.pack(fill="x")
        self.stop_btn = ttk.Button(btns, text="Stop", command=self.stop, state="disabled",
                                   style="Stop.TButton")
        self.stop_btn.pack(fill="x", pady=(6, 0))
        self.attach_btn = ttk.Button(btns, text="Attach…", command=self.attach_files)
        self.attach_btn.pack(fill="x", pady=(6, 0))
        self.chips = tk.Frame(self.root, bg=BG)
        self.chips_label = tk.Label(self.chips, text="", bg=BG, fg=ACCENT, font=font(9), anchor="w",
                                    justify="left", wraplength=440)
        self.chips_label.pack(side="left", fill="x", expand=True)
        ttk.Button(self.chips, text="Remove", command=self.clear_attachments).pack(side="right")
        box = tk.Frame(bottom, bg=PANEL, highlightthickness=1, highlightbackground=LINE,
                       highlightcolor=ACCENT)
        box.pack(side="left", fill="both", expand=True)
        self.entry = tk.Text(box, height=3, wrap="word", bg=PANEL, fg=FG, insertbackground=ACCENT,
                             relief="flat", bd=0, font=font(11), padx=10, pady=8, highlightthickness=0)
        self.entry.pack(fill="both", expand=True)
        self.entry.bind("<Return>", self._on_enter)
        self.entry.bind("<FocusIn>", lambda _e: box.configure(highlightbackground=ACCENT))
        self.entry.bind("<FocusOut>", lambda _e: box.configure(highlightbackground=LINE))

        # Pack the log last so it, not the controls, gives up space in a small window.
        opts.pack_forget()
        bottom.pack(side="bottom", fill="x", padx=16, pady=(8, 16))
        self._bottom = bottom
        opts.pack(side="bottom", fill="x", padx=16)
        self.log.pack(**self._log_pack)
        self._animate_emblem()

    def _animate_emblem(self) -> None:
        """The header emblem turns while JARVIS works and rests otherwise."""
        busy = bool(getattr(self, "worker", None) and self.worker.is_alive())
        if busy or self._emblem_phase % 360:
            self._emblem_phase = (self._emblem_phase + 9) % 360 if busy else 0.0
            draw_reactor(self.emblem, 38, WORK if busy else ACCENT, self._emblem_phase, busy, bg=BG)
        self.root.after(70, self._animate_emblem)

    # -- writing to the log (main thread only) --

    def _write(self, text: str, tag: str = "jarvis") -> None:
        self.log.configure(state="normal")
        self.log.insert("end", text, tag)
        self.log.see("end")
        self.log.configure(state="disabled")

    # -- start-up --

    def _start(self) -> None:
        try:
            from .agent import UI
        except Exception as err:  # missing package, no display access
            log.exception("Start-up failed")
            messagebox.showerror(APP_NAME, f"JARVIS could not start:\n{err}")
            self.root.destroy()
            return

        if self.provider is None:
            # Upgrading from a version that only had Claude: keep using Claude if a key is saved.
            if self._client is not None or load_key(PROVIDERS[DEFAULT_PROVIDER]):
                self._set_provider(PROVIDERS[DEFAULT_PROVIDER])
            else:
                chosen = self._ask_provider()
                if chosen is None:
                    self._write("Choose an AI service with Settings → AI service (free or paid)….\n", "warn")
                    self.status.config(text="Needs an AI service")
                    return
                self._set_provider(*chosen)
        provider = self.provider

        key = None
        if self._client is None and provider.needs_key:
            key = load_key(provider)
            if not key:
                provider, key = self._ask_for_key(provider)
                if key and provider is not self.provider:
                    self._set_provider(provider)  # they pasted another service's key
            if not key:
                self._write("No API key yet. Use Settings → Change API key… to add one.\n", "warn")
                self.status.config(text="Needs an API key")
                return

        ui = UI(say=self._say_from_worker,
                note=lambda t: self.events.put(("note", t)),
                status=lambda t: self.events.put(("status", t)),
                confirm=self._confirm_tool_from_worker,
                approve_action=self._approve_from_worker,
                app_action=self._app_action_from_worker,
                hand_over=self._hand_over_from_worker)
        try:
            self.jarvis = make_agent(provider, key, ui, model=model_for(provider, self.settings),
                                     client=self._client,
                                     memory=self.memory if self.settings.get("memory", True) else None)
        except Exception as err:
            log.exception("Could not create the agent")
            messagebox.showerror(APP_NAME, f"JARVIS could not start:\n{err}")
            return
        c = self.jarvis.computer
        c.on_target = self._robot_from_worker  # the robot pet walks to each action
        c.takeover, c.guard = self.takeover, self.guard
        self._write("JARVIS is ready. Tell me what you'd like done on your computer.\n", "name")
        self._write(f"Using {provider.name} ({model_for(provider, self.settings)}).\n", "note")
        if provider.id == "gemini":
            self._write("Free tier: Google may review what you send, including screenshots. "
                        "Close anything private before giving JARVIS a task.\n", "warn")
        self._write(f"Talk instead of typing: press Go live, or {LIVE_HOTKEY_TEXT} anywhere.\n"
                    "Move the mouse to take over from JARVIS. Emergency stop: Esc twice, the mouse "
                    "in any screen corner, or the Stop button.\n"
                    f"Screen {c.screen_w}×{c.screen_h}.\n\n", "note")
        self.ready_text = f"Ready · {provider.name.split(' –')[0]}"
        self.status.config(text=self.ready_text)
        self.entry.focus_set()

    def _set_provider(self, provider: Provider, model: str | None = None) -> None:
        self.provider = provider
        self.settings["provider"] = provider.id
        models = self.settings.setdefault("models", {})
        if model and model != provider.model:
            models[provider.id] = model
        else:
            models.pop(provider.id, None)
        try:
            save_settings(self.settings)
        except Exception:
            log.exception("Could not save settings")

    def _ask_provider(self) -> tuple[Provider, str] | None:
        """A small window to pick the AI service and model. Returns None if cancelled."""
        win = tk.Toplevel(self.root)
        win.title(f"{APP_NAME} – AI service")
        win.configure(bg=BG)
        win.transient(self.root)
        win.resizable(False, False)
        current = self.provider or PROVIDERS["gemini"]
        choice = tk.StringVar(value=current.id)
        model = tk.StringVar(value=model_for(current, self.settings))
        result: list = []

        tk.Label(win, text="Which AI should JARVIS use?", bg=BG, fg=FG,
                 font=("Segoe UI", 11, "bold")).pack(anchor="w", padx=14, pady=(12, 6))

        def picked() -> None:
            model.set(model_for(PROVIDERS[choice.get()], self.settings))
            model_box.config(values=PROVIDERS[choice.get()].model_choices)

        for p in PROVIDERS.values():
            tk.Radiobutton(win, text=p.name, value=p.id, variable=choice, command=picked, bg=BG, fg=FG,
                           selectcolor=PANEL, activebackground=BG, activeforeground=FG,
                           font=("Segoe UI", 10, "bold"), anchor="w").pack(fill="x", padx=14)
            tk.Label(win, text=p.blurb, bg=BG, fg=DIM, wraplength=420, justify="left",
                     font=("Segoe UI", 9)).pack(anchor="w", padx=38, pady=(0, 8))

        row = tk.Frame(win, bg=BG)
        row.pack(fill="x", padx=14, pady=(2, 8))
        tk.Label(row, text="Model", bg=BG, fg=DIM).pack(side="left")
        model_box = ttk.Combobox(row, textvariable=model, width=30,
                                 values=PROVIDERS[choice.get()].model_choices)
        model_box.pack(side="left", padx=6)

        def ok() -> None:
            result.append((PROVIDERS[choice.get()], model.get().strip() or PROVIDERS[choice.get()].model))
            win.destroy()

        btns = tk.Frame(win, bg=BG)
        btns.pack(fill="x", padx=14, pady=(0, 12))
        ttk.Button(btns, text="Cancel", command=win.destroy).pack(side="right")
        ttk.Button(btns, text="OK", command=ok).pack(side="right", padx=6)
        win.grab_set()
        self.root.wait_window(win)
        return result[0] if result else None

    def _ask_for_key(self, provider: Provider) -> tuple[Provider, str | None]:
        """Asks for a key and saves it. A key from another service (an Anthropic key pasted while
        on Gemini) is saved for that service, which is returned so JARVIS can switch to it."""
        key = simpledialog.askstring(
            APP_NAME,
            f"{provider.key_help}\nIt is saved in Windows Credential Manager, not in a file.",
            show="•", parent=self.root,
        )
        if key and key.strip():
            key = key.strip()
            provider = provider_for_key(key) or provider
            try:
                save_key(provider, key)
            except Exception:
                log.exception("Could not save the API key")
                messagebox.showwarning(APP_NAME, "The key works for now but could not be saved; "
                                                 "you'll be asked again next time.")
            return provider, key
        return provider, None

    # -- talking to the worker thread --

    def _say_from_worker(self, text: str) -> None:
        if self._capture is not None:  # a big task in Live mode: JARVIS tells you the answer itself
            self._capture.append(text)
        self.events.put(("say", text))

    def _confirm_tool_from_worker(self, action: str, details: str) -> tuple[bool, str]:
        """The AI asked first: your yes also covers the click that follows, so guard.py doesn't
        ask the same thing again."""
        answer = self._confirm_from_worker(action, details)
        if answer[0]:
            self.guard.approved()
        return answer

    def _confirm_from_worker(self, action: str, details: str) -> tuple[bool, str]:
        reply: queue.Queue = queue.Queue()
        self.events.put(("confirm", (action, details), reply))
        answer = reply.get()
        time.sleep(0.5)  # let this window get out of the way before the next action
        self.takeover.reset()  # you moved the mouse to answer, not to take over
        return answer

    def _hand_over_from_worker(self, text: str, details: str) -> tuple[bool, str]:
        reply: queue.Queue = queue.Queue()
        self.events.put(("hand_over", (text, details), reply))
        answer = reply.get()
        time.sleep(0.5)
        self.takeover.reset()
        return answer

    def _approve_from_worker(self, desc: str) -> bool:
        if not self.step_var.get() or self.live_on():
            return True
        reply: queue.Queue = queue.Queue()
        self.events.put(("approve", desc, reply))
        answer = reply.get()
        time.sleep(0.5)
        self.takeover.reset()
        return answer

    def _app_action_from_worker(self, name: str, args: dict) -> str:
        """The agent asks the app to do something on screen (runs on the Tk thread)."""
        reply: queue.Queue = queue.Queue()
        self.events.put(("app_action", name, args, reply))
        try:
            return reply.get(timeout=20)
        except queue.Empty:
            return "Error: the app didn't respond."

    def open_chess(self, mode: str = "watch", level: str = "medium") -> str:
        from .chess_ui import ChessWindow

        mode = mode if mode in ("watch", "white", "black") else "watch"
        level = level if level in ("easy", "medium", "hard") else "medium"
        if getattr(self, "chess", None) and self.chess.win.winfo_exists():
            self.chess.level.set(level)
            self.chess.new_game(mode)
            self.chess.win.deiconify()
            self.chess.win.lift()
        else:
            self.chess = ChessWindow(self.root, mode, level)
        what = {"watch": "JARVIS is playing itself", "white": "the user plays White",
                "black": "the user plays Black"}[mode]
        return f"The JARVIS chess board is open ({what}, level {level}). It plays the whole game by itself."

    def _drain(self) -> None:
        try:
            while True:
                item = self.events.get_nowait()
                kind = item[0]
                if kind == "say":
                    self._write(item[1], "jarvis")
                    self.reply.append(item[1])
                elif kind == "hotkey":
                    self.open_quick_ask()
                elif kind == "live":
                    self._live_event(*item[1:])
                elif kind == "live_hotkey":
                    self.toggle_live()
                elif kind == "esc_stop":
                    self.stop()
                elif kind == "note":
                    self._write(item[1].rstrip("\n") + "\n", "note")
                elif kind == "confirm":
                    (action, details), reply = item[1], item[2]
                    reply.put(self._ask_confirm(action, details))
                elif kind == "hand_over":
                    (text, details), reply = item[1], item[2]
                    self._write(f"\nYour turn: {text}\n", "warn")
                    self.status_bar.hide()
                    self.bubble.hide()
                    HandOver(self.root, text, details, reply)
                elif kind == "approve":
                    reply = item[2]
                    self._show()
                    ok = messagebox.askyesno(APP_NAME, f"Run this action?\n\n{item[1]}", parent=self.root)
                    self._write(f"  {'✓' if ok else '✗'} {item[1]}\n", "note")
                    if ok:
                        self._hide()
                    reply.put(ok)
                elif kind == "done":
                    self._finish(item[1])
                elif kind == "status":  # what JARVIS is doing right now
                    if self.is_bar() and self._busy():
                        self.orb.set_status(item[1])
                    if self.orb and self._busy():
                        self.orb.set_mood("thinking" if item[1].startswith(("Thinking", "Checking"))
                                          else "working")
                    if self._busy():
                        self.status.config(text=item[1])
                        if self.bar_var.get() and self.root.state() in ("iconic", "withdrawn"):
                            if (self.is_bar() or self.is_robot()) and self.orb.win.winfo_viewable():
                                pass  # the bar shows it; the robot shows it by walking there
                            elif self.orb and self.orb.win.winfo_viewable():
                                self.bubble.show(item[1], self.orb.box(), color="#fbbf24")
                            else:
                                self.status_bar.show(item[1])
                elif kind == "aside":  # watch mode has something to say
                    if self.jarvis:
                        self.jarvis.aside = item[1]
                    self._write("JARVIS (watching): ", "name")
                    self._write(item[1] + "\n\n", "aside")
                    if self.root.focus_displayof() is None:
                        self.root.title(f"{APP_NAME} • new comment")
                    if self.orb and not self._busy():
                        if self.is_robot():
                            self.orb.react("alert")
                        self.bubble.show(item[1], self.orb.box(), seconds=20, color=WATCH)
                elif kind == "report":
                    self._write("JARVIS: ", "name")
                    self._write(item[1] + "\n\n", "jarvis")
                    if self.orb and self.root.state() == "withdrawn":
                        self.bubble.show(item[1], self.orb.box(), seconds=40)
                elif kind == "app_action":
                    _k, name, args, reply = item
                    try:
                        if name == "play_chess":
                            reply.put(self.open_chess(str(args.get("mode", "watch")),
                                                      str(args.get("level", "medium"))))
                        else:
                            reply.put(f"Error: unknown app action {name!r}")
                    except Exception as err:
                        log.exception("App action failed")
                        reply.put(f"Error: {err}")
                elif kind == "robot":  # an action is about to happen: the robot shows it
                    self._robot_act(*item[1:])
                elif kind == "files":
                    if self.is_robot():
                        self.orb.react("hop")
                    self.add_attachments(item[1])
                elif kind == "side_note":
                    self._write(item[1] + "\n", "note")
        except queue.Empty:
            pass
        self.root.after(50, self._drain)

    def _ask_confirm(self, action: str, details: str) -> tuple[bool, str]:
        self._show()
        self._write(f"\nConfirmation needed: {action}\n", "warn")
        ok = messagebox.askyesno(
            f"{APP_NAME} – confirm",
            f"JARVIS wants to:\n\n{action}\n\n{details}\n\nAllow this?",
            icon="warning", parent=self.root, default="no",
        )
        self._write(f"  You {'approved' if ok else 'declined'}.\n", "note")
        if ok:
            self._hide()
        return ok, ""

    # -- window visibility while JARVIS works --

    def _hide(self) -> None:
        if self.hide_var.get() and self.root.state() != "withdrawn":
            self.root.iconify()

    def _show(self) -> None:
        self.status_bar.hide()
        self.bubble.hide()
        self.root.deiconify()
        self.root.lift()

    # -- actions --

    def _on_enter(self, event) -> str | None:
        if event.state & 0x0001:  # Shift+Enter: new line
            return None
        self.send()
        return "break"

    def send(self) -> None:
        if self.live_on() and self.pending:
            self._write("Files don't work in Live mode yet. End it first, then send them.\n", "warn")
            return
        if not self.jarvis or (self._busy() and not self.live_on()):
            return
        text = self.entry.get("1.0", "end").strip()
        if not text and not self.pending:
            return
        if not text:
            text = "Take a look at the attached file" + ("s." if len(self.pending) > 1 else ".")
        self.entry.delete("1.0", "end")
        attached = self.pending
        self.clear_attachments()
        self.submit(text, files=attached)

    def submit(self, text: str, quick: bool = False, files: list | None = None) -> None:
        """Start a task. quick=True when it came from the orb: the window stays out of the way
        and the answer appears in a bubble."""
        if self.live_on():
            self._live_event("heard", text)
            self.live.send_text(text)
            return
        if not self.jarvis or self._busy():
            return
        self.quick_task = quick
        self.reply = []
        if self.orb:
            self.orb.set_state("working")
            if quick and not self.is_bar() and not self.is_robot():
                self.bubble.show("On it…", self.orb.box(), color="#fbbf24")
            elif quick:
                self.bubble.hide()
        self._write("You: ", "you")
        self._write(text + "\n", "jarvis")
        if files:
            self._write("📎 " + ", ".join(a.label() for a in files) + "\n", "note")
        self.last_request = text
        self._write("JARVIS: ", "name")
        self.jarvis.effort = self.effort_var.get()
        self.takeover.reset()
        self.send_btn.config(state="disabled")
        self.new_btn.config(state="disabled")
        self.stop_btn.config(state="normal")
        self.status.config(text="Working…")
        self._hide()
        self.worker = threading.Thread(target=self._work, args=(text, files), daemon=True)
        # Give the window time to minimize before the first screenshot.
        self.root.after(600, self.worker.start)

    def _work(self, text: str, files: list | None = None) -> None:
        import pyautogui

        from .agent import Stopped

        outcome = None
        try:
            self.jarvis.handle(text, attachments=files) if files else self.jarvis.handle(text)
        except Stopped:
            self.jarvis.interrupted()
            outcome = "Stopped. Nothing further will run until you send a new request."
        except pyautogui.FailSafeException:
            self.jarvis.interrupted()
            outcome = "Emergency stop (mouse in a screen corner). Nothing further will run."
        except Exception as err:
            self.jarvis.interrupted()
            outcome = friendly_error(err, self.provider)
            if outcome is None:
                log.exception("Task failed")
                outcome = f"Something went wrong: {err}"
            else:
                log.warning("Task failed: %s", err)
        self.events.put(("done", outcome))

    def _finish(self, outcome: str | None) -> None:
        reply = "".join(self.reply).strip()
        if self.last_request and reply and self.settings.get("memory", True) \
                and self.settings.get("remember_chats", True):
            try:
                self.memory.log_exchange(self.last_request, reply)
            except Exception:
                log.exception("Could not save the conversation to memory")
        self.last_request = ""
        self.status_bar.hide()
        if self.orb:
            self.orb.set_state("idle")
        if self.quick_task and self.orb:
            # Answer in a bubble by the orb; the full window stays closed.
            if self.root.state() != "withdrawn":
                self.root.withdraw()
            answer = (outcome or "".join(self.reply).strip() or "Done.")
            seconds = min(60, 8 + len(answer) / 15)
            orb = self.orb

            def tell() -> None:
                if self.orb is orb:
                    self.bubble.show(answer + "\n\n(Open JARVIS to see everything.)"
                                     if len(answer) > 380 else answer, orb.box(), seconds=seconds)

            if self.is_robot():  # the robot walks back to its spot first, then answers
                self.bubble.hide()
                orb.go_home(lambda: (self._robot_feel(orb, outcome), tell()))
            else:
                tell()
        else:
            if self.is_robot():
                robot = self.orb
                robot.go_home(lambda: self._robot_feel(robot, outcome))
            self.bubble.hide()
            self._show()
        if outcome:
            self._write("\n" + outcome + "\n", "warn")
        self._write("\n")
        self.send_btn.config(state="normal")
        self.new_btn.config(state="normal")
        self.stop_btn.config(state="disabled")
        self.status.config(text=getattr(self, "ready_text", "Ready"))
        self.entry.focus_set()

    def stop(self) -> None:
        if self.live_on():
            self.jarvis.stop_event.set()  # a big task may be running
            self.live.stop()
            return
        if self.jarvis and self._busy():
            self.jarvis.stop_event.set()
            self.status.config(text="Stopping…")

    def new_chat(self) -> None:
        if self.jarvis and not (self.worker and self.worker.is_alive()):
            self.jarvis.messages.clear()
            self.log.configure(state="normal")
            self.log.delete("1.0", "end")
            self.log.configure(state="disabled")
            self._write("New conversation.\n\n", "note")

    def _busy(self) -> bool:
        return bool(self.worker and self.worker.is_alive()) or self.live_on()

    def _toggle_bar(self) -> None:
        self.settings["status_bar"] = self.bar_var.get()
        self._save_settings()
        if not self.bar_var.get():
            self.status_bar.hide()

    # -- watch mode --

    def _save_settings(self) -> None:
        try:
            save_settings(self.settings)
        except Exception:
            log.exception("Could not save settings")

    def _toggle_watch(self) -> None:
        on = self.watch_var.get()
        if on and self.provider and self.provider.id == "gemini":
            ok = messagebox.askyesno(
                APP_NAME,
                "Watch mode sends a screenshot of your screen to Google Gemini every "
                f"{self.companion.interval} minutes or so (only when the screen has changed). On the "
                "free tier Google may use and review what you send.\n\nJARVIS stays quiet on private "
                "screens, but the screenshot is still sent. Turn on Watch mode?",
                parent=self.root if self.root.state() == "normal" else (self.orb.win if self.orb else None),
                icon="warning", default="no")
            if not ok:
                self.watch_var.set(False)
                if self.orb:
                    self.orb.set_watching(False)
                return
        self.companion.conf["enabled"] = on
        self._save_settings()
        if self.orb:
            self.orb.set_watching(on)
            if self.root.state() == "withdrawn":
                self.bubble.show("Watching now. I'll only speak up when it's worth it." if on
                                 else "Okay, I've stopped watching.", self.orb.box(), seconds=6)
        if on:
            self.companion.last_look = None  # first look on the next check
            self._write(f"Watch mode on. I'll glance at your screen about every "
                        f"{self.companion.interval} minutes (at most {self.companion.daily_cap} times a "
                        f"day) and only speak up when it's worth it. I won't do anything unless you "
                        f"ask. Untick \"Watch & comment\" to stop.\n\n", "note")
        else:
            self._write("Watch mode off. I've stopped looking.\n\n", "note")

    def _side_busy(self) -> bool:
        return bool(self.side_worker and self.side_worker.is_alive())

    def _watch_tick(self) -> None:
        try:
            if self.jarvis and not self._busy() and not self._side_busy() and self.companion.due():
                self.side_worker = threading.Thread(target=self._watch_look, daemon=True)
                self.side_worker.start()
        finally:
            self.root.after(30_000, self._watch_tick)

    def _watch_look(self) -> None:
        try:
            say = self.companion.look(self.jarvis)
        except Exception as err:
            log.warning("Watch mode look failed: %r", err)
            message = friendly_error(err, self.provider) if self.provider else None
            if message:
                self.events.put(("side_note", f"Watch mode skipped a look: {message}"))
            return
        finally:
            self._save_settings()
        if say and self.companion.enabled and not self._busy():
            self.events.put(("aside", say))

    def daily_report(self) -> None:
        if not self.jarvis or self._busy() or self._side_busy():
            return
        self._write("Putting together what I noticed today…\n", "note")

        def work() -> None:
            try:
                text = self.companion.report(self.jarvis)
            except Exception as err:
                log.warning("Daily report failed: %r", err)
                text = friendly_error(err, self.provider) or f"I couldn't put the report together: {err}"
            self.events.put(("report", text))

        self.side_worker = threading.Thread(target=work, daemon=True)
        self.side_worker.start()

    def watch_settings(self) -> None:
        minutes = simpledialog.askinteger(
            APP_NAME, f"Look at the screen every how many minutes? ({MIN_INTERVAL} or more)",
            initialvalue=self.companion.interval, minvalue=MIN_INTERVAL, maxvalue=240, parent=self.root)
        if minutes is None:
            return
        cap = simpledialog.askinteger(
            APP_NAME, "At most how many looks a day? Each look uses one request from your AI "
                      f"quota. (1 to {MAX_DAILY_CAP})",
            initialvalue=self.companion.daily_cap, minvalue=1, maxvalue=MAX_DAILY_CAP, parent=self.root)
        if cap is None:
            return
        self.companion.conf["interval"], self.companion.conf["daily_cap"] = minutes, cap
        self._save_settings()
        self._write(f"Watch mode: every {minutes} minutes, at most {cap} looks a day.\n", "note")

    def forget_observations(self) -> None:
        if messagebox.askyesno(APP_NAME, "Delete everything JARVIS noticed in Watch mode? This can't be "
                                         "undone.", parent=self.root, default="no"):
            self.companion.log.clear()
            self._write("Deleted everything I noticed in Watch mode.\n", "note")

    def choose_provider(self) -> None:
        if self._busy():
            return
        chosen = self._ask_provider()
        if not chosen:
            return
        self._set_provider(*chosen)
        self._client = None
        self.jarvis = None
        self._write(f"\nSwitched to {chosen[0].name}. Starting a new conversation.\n", "note")
        self._start()

    def change_key(self) -> None:
        if self._busy():
            return
        if self.provider is None:
            self.choose_provider()
            return
        if not self.provider.needs_key:
            messagebox.showinfo(APP_NAME, f"{self.provider.name} doesn't need an API key.", parent=self.root)
            return
        provider, key = self._ask_for_key(self.provider)
        if key and provider is not self.provider:
            self._switch_to(provider)
        elif key:
            from .providers import make_client

            if self.jarvis:
                self.jarvis.client = make_client(self.provider, key)
                self._write("API key updated.\n", "note")
            else:
                self._start()

    def use_claude(self) -> None:
        """Paste an Anthropic key and switch to Claude Fable 5.2 in one step."""
        if self._busy():
            return
        claude = PROVIDERS["claude"]
        key = load_key(claude)
        if not key:
            provider, key = self._ask_for_key(claude)
            if not key:
                return
            claude = provider
        self._switch_to(claude)

    def _switch_to(self, provider: Provider) -> None:
        self._set_provider(provider)
        self._client = None
        self.jarvis = None
        self._write(f"\nSwitched to {provider.name} ({model_for(provider, self.settings)}). "
                    f"Starting a new conversation.\n", "note")
        self._start()

    # -- Alpaca paper trading --

    def alpaca_status(self) -> None:
        from . import alpaca

        keys = alpaca.saved_keys()
        email = alpaca.saved_email()
        lines = [f"Paper API keys: {'saved, key ID ' + alpaca.mask(keys[0]) if keys else 'not set up yet'}",
                 f"Login email: {email or 'not saved'}",
                 f"Login password made by JARVIS: {'saved' if alpaca.saved_password() else 'none'}",
                 "", "Everything is kept in Windows Credential Manager on this PC. JARVIS only ever "
                     "uses Alpaca's paper (fake-money) API.",
                 "", 'To set it up, ask JARVIS: "Set up an Alpaca paper trading account."']
        messagebox.showinfo(f"{APP_NAME} – Alpaca paper trading", "\n".join(lines), parent=self.root)

    def alpaca_password(self) -> None:
        from . import alpaca

        pw = alpaca.saved_password()
        if not pw:
            messagebox.showinfo(APP_NAME, "JARVIS hasn't made an Alpaca password.", parent=self.root)
            return
        if not messagebox.askyesno(APP_NAME, "Show your Alpaca login password on screen? Make sure no "
                                             "one is looking, and that Watch mode isn't on.", parent=self.root):
            return
        win = tk.Toplevel(self.root)
        win.title("Alpaca login password")
        win.configure(bg=PANEL)
        entry = tk.Entry(win, font=("Consolas", 12), width=28, justify="center")
        entry.insert(0, pw)
        entry.configure(state="readonly")
        entry.pack(padx=16, pady=(16, 8))
        tk.Label(win, text="Save it in your password manager. This window closes in 60 seconds.",
                 fg=DIM, bg=PANEL, font=font(9)).pack(padx=16, pady=(0, 12))
        win.after(60_000, win.destroy)

    def alpaca_forget(self) -> None:
        from . import alpaca

        if messagebox.askyesno(APP_NAME, "Remove the Alpaca paper keys, login email and password from "
                                         "this PC? Your Alpaca account itself isn't touched. Save the "
                                         "password first if you still need it.", parent=self.root):
            alpaca.forget_all()
            self._write("Alpaca paper keys and password removed from this PC.\n", "note")

    def remove_key(self) -> None:
        if self.provider is None or not self.provider.needs_key:
            return
        if messagebox.askyesno(APP_NAME, f"Remove the saved {self.provider.name.split(' –')[0]} API key "
                                         f"from this computer?", parent=self.root):
            forget_key(self.provider)
            self._write("Saved API key removed. It is still used until you close JARVIS.\n", "note")

    @staticmethod
    def _open(path: Path) -> None:
        if sys.platform == "win32":
            os.startfile(path)  # type: ignore[attr-defined]

    def on_close(self) -> None:
        """The window's X: with the orb on, JARVIS keeps living on the desktop."""
        if self.orb and self.orb.win.winfo_exists():
            self.root.withdraw()
            if not self.hinted_close:
                self.hinted_close = True
                self.bubble.show(
                    f"I'm still here. Type to me in the bar, or press {HOTKEY_TEXT} from anywhere. "
                    "Right-click the bar to quit." if self.is_bar() else
                    f"I'm still here. Click me or press {HOTKEY_TEXT} to ask me anything. "
                    "Right-click me to quit.", self.orb.box(), seconds=10)
            return
        self.quit()

    # -- living on the desktop --

    # -- files --

    def attach_files(self) -> None:
        paths = filedialog.askopenfilenames(parent=self.root, title="Give JARVIS files", filetypes=[
            ("Pictures, videos, documents", " ".join(f"*{e}" for e in sorted(
                filekit.IMAGE_EXT | filekit.VIDEO_EXT | filekit.AUDIO_EXT | filekit.TEXT_EXT | {".pdf", ".docx"}))),
            ("All files", "*.*")])
        if paths:
            self.add_attachments(list(paths))

    def add_attachments(self, paths: list) -> None:
        self._show()
        for path in paths:
            try:
                att = filekit.classify(path)
            except filekit.FileError as err:
                self._write(f"Can't attach {err}\n", "warn")
                continue
            if any(a.path == att.path for a in self.pending):
                continue
            if att.kind in ("video", "audio") and not self.jarvis_media_ok():
                self._write(f"{att.name}: videos and audio need a free Gemini key. "
                            "Add one under Settings → AI service.\n", "warn")
                continue
            self.pending.append(att)
        del self.pending[filekit.FILES_PER_MESSAGE:]
        self._show_chips()
        self.entry.focus_set()

    def jarvis_media_ok(self) -> bool:
        return bool(getattr(self.jarvis, "media_key", None)) or self.jarvis is None

    def clear_attachments(self) -> None:
        self.pending = []
        self._show_chips()

    def _show_chips(self) -> None:
        if self.pending:
            self.chips_label.config(text="📎 " + "   ".join(a.label() for a in self.pending)
                                    + "\nSay what you want done with " + ("them" if len(self.pending) > 1 else "it") + ", then Send.")
            if not self.chips.winfo_ismapped():
                self.chips.pack(side="bottom", fill="x", padx=16, pady=(4, 0), after=self._bottom)
        else:
            self.chips.pack_forget()

    def _start_with(self, text: str) -> None:
        """Put the start of a request in the box, ready to finish and send."""
        self._show()
        self.entry.delete("1.0", "end")
        self.entry.insert("1.0", text)
        self.entry.focus_set()
        self.entry.mark_set("insert", "end-1c")

    # -- memory --

    def _toggle_memory(self) -> None:
        on = self.memory_var.get()
        self.settings["memory"] = on
        self._save_settings()
        if self.jarvis:
            self.jarvis.memory = self.memory if on else None
        self._write("JARVIS will remember things between sessions.\n" if on else
                    "Memory is off: JARVIS won't save or use what it remembers. Your saved notes are kept "
                    "until you choose Memory → Forget everything.\n", "note")

    def _toggle_history(self) -> None:
        self.settings["remember_chats"] = self.history_var.get()
        self._save_settings()

    def forget_history(self) -> None:
        if messagebox.askyesno(APP_NAME, "Forget all past conversations? This can't be undone.", parent=self.root):
            self.memory.clear_history()
            self._write("Past conversations forgotten.\n", "note")

    def forget_everything(self) -> None:
        if messagebox.askyesno(APP_NAME, "Forget everything JARVIS remembers (notes and past "
                               "conversations)? This can't be undone.", parent=self.root):
            self.memory.clear_facts()
            self.memory.clear_history()
            self._write("JARVIS's memory is now empty.\n", "note")

    def show_memory(self) -> None:
        win = tk.Toplevel(self.root)
        win.title("What JARVIS remembers")
        win.configure(bg=BG)
        win.geometry("520x460")
        win.transient(self.root)
        tk.Label(win, text="Notes JARVIS saved about you", bg=BG, fg=FG, font=font(11, "bold")).pack(
            anchor="w", padx=14, pady=(12, 2))
        tk.Label(win, text="Kept only on this computer. JARVIS reads them at the start of each conversation.",
                 bg=BG, fg=DIM, font=font(9), wraplength=480, justify="left").pack(anchor="w", padx=14)
        box = tk.Listbox(win, bg=PANEL, fg=FG, selectbackground=ACCENT, selectforeground=BG, relief="flat",
                         highlightthickness=0, font=font(10), activestyle="none")
        box.pack(fill="both", expand=True, padx=14, pady=8)

        def refresh() -> None:
            box.delete(0, "end")
            for f in self.memory.facts:
                box.insert("end", f"{f['text']}   ({f.get('added', '')})")
            if not self.memory.facts:
                box.insert("end", "Nothing yet. Tell JARVIS something like \"remember that I like Edge\".")
            count = len(self.memory.history())
            hist.config(text=f"Past conversations saved: {count}")

        def add() -> None:
            text = simpledialog.askstring(APP_NAME, "What should JARVIS remember?", parent=win)
            if text:
                self.memory.remember(text)
                refresh()

        def delete() -> None:
            for index in sorted(box.curselection(), reverse=True):
                self.memory.remove_index(index)
            refresh()

        hist = tk.Label(win, text="", bg=BG, fg=DIM, font=font(9))
        hist.pack(anchor="w", padx=14)
        row = tk.Frame(win, bg=BG)
        row.pack(fill="x", padx=14, pady=(4, 12))
        ttk.Button(row, text="Close", command=win.destroy).pack(side="right")
        ttk.Button(row, text="Delete selected", command=delete).pack(side="right", padx=6)
        ttk.Button(row, text="Add…", command=add).pack(side="right")
        refresh()

    def desktop_style(self) -> str:
        style = self.settings.get("desktop_style")
        return style if style in ("orb", "robot") else "bar"

    def is_bar(self) -> bool:
        return isinstance(self.orb, TopBar)

    def is_robot(self) -> bool:
        return isinstance(self.orb, Robot)

    def _robot_from_worker(self, kind: str, x: int | None, y: int | None) -> None:
        """From the task's thread, just before an action: let the robot walk over and point, and
        wait (a second or two at most) until it's there, so you see where JARVIS acts."""
        if not isinstance(self.orb, Robot):
            return
        arrived = threading.Event()
        self.events.put(("robot", kind, x, y, arrived))
        if kind in ("click", "drag", "move", "scroll"):
            arrived.wait(2.5)

    def _robot_feel(self, robot, outcome: str | None) -> None:
        """At the end of a task: a happy dance when it went well, a sad droop when it didn't."""
        if self.orb is robot:
            robot.react("sad" if outcome else "dance")

    def _robot_act(self, kind: str, x: int | None, y: int | None, arrived: threading.Event) -> None:
        robot = self.orb
        if not isinstance(robot, Robot) or not robot.win.winfo_viewable() or not self._busy():
            arrived.set()
            return
        if x is not None and y is not None and self.jarvis:
            # pyautogui's screen coordinates to Tk's (the same unless Windows scales one of them)
            c = self.jarvis.computer
            x = x * self.root.winfo_screenwidth() / max(1, c.screen_w)
            y = y * self.root.winfo_screenheight() / max(1, c.screen_h)

        line = self.bubble.text if self.bubble.visible else ""
        if line and kind in ("click", "drag", "move", "scroll"):
            self.bubble.hide()  # it walks over first; the step's line comes along

        def there() -> None:
            arrived.set()
            if line and self.orb is robot and self._busy() and not self.bubble.visible:
                self.bubble.show(line, robot.box(), color=WORK)

        robot.act(kind, x, y, there)

    def _make_orb(self) -> None:
        """JARVIS on the desktop: the bar at the top of the screen (default) or the orb."""
        bar = self.desktop_style() == "bar"
        pos = self.settings.get(self._pos_key())
        pos = tuple(pos) if isinstance(pos, list) and len(pos) == 2 else None
        if bar:
            self.orb = TopBar(self.root, {
                "ask": self.ask_quick, "open": self.open_window, "quit": self.quit,
                "watch": self._watch_from_orb, "hidden": self.bubble.hide, "live": self.toggle_live,
            }, pos, self._orb_moved)
            self.bubble.below, self.bubble.WIDTH, self.bubble.animate = True, BAR_WIDTH - 140, True
        elif self.desktop_style() == "robot":
            self.orb = Robot(self.root, {
                "ask": self.open_quick_ask, "open": self.open_window, "quit": self.quit,
                "watch": self._watch_from_orb, "hidden": self.bubble.hide, "live": self.toggle_live,
                "wander": self._robot_wander,
            }, pos, self._orb_moved, wander=self.settings.get("robot_wander", True))
            self.bubble.below, self.bubble.WIDTH, self.bubble.animate = False, Bubble.WIDTH, False
        else:
            self.orb = Orb(self.root, {
                "ask": self.open_quick_ask, "open": self.open_window, "quit": self.quit,
                "watch": self._watch_from_orb, "hidden": self.bubble.hide, "live": self.toggle_live,
            }, pos, self._orb_moved)
            self.bubble.below, self.bubble.WIDTH, self.bubble.animate = False, Bubble.WIDTH, False
        self.orb.set_watching(self.companion.enabled)
        enable_file_drop(self.orb.win, lambda paths: self.events.put(("files", paths)))
        self.bubble.on_speak = self.orb.speak
        robot = self.is_robot()
        self.bubble.side_fn = self.orb.bubble_side if robot else None
        set_capture_excluded(self.bubble.win, robot)  # with the robot, bubbles stay out of screenshots

    def _pos_key(self) -> str:
        return {"bar": "bar_pos", "orb": "orb_pos", "robot": "robot_pos"}[self.desktop_style()]

    def _robot_wander(self, on: bool) -> None:
        self.settings["robot_wander"] = on
        self._save_settings()

    def _orb_moved(self, x: int, y: int) -> None:
        self.settings[self._pos_key()] = [x, y]
        self._save_settings()

    def _change_style(self) -> None:
        self.settings["desktop_style"] = self.style_var.get()
        self._save_settings()
        if self.orb:
            self.orb.win.destroy()
            self.orb = None
            self.bubble.hide()
        if self.settings.get("orb", True):
            self._make_orb()
            if self._busy():
                self.orb.set_state("working")

    def open_window(self) -> None:
        self.quick.hide()
        self._show()
        self.root.focus_force()

    def open_quick_ask(self) -> None:
        if self._busy() and not self.live_on():
            if self.orb:
                self.bubble.show("I'm busy with something. Press Stop in my window to cancel it.",
                                 self.orb.box(), seconds=5)
            return
        if not self.orb:
            self.open_window()
            return
        if self.orb and not self.orb.win.winfo_viewable():
            self.orb.show()
        self.bubble.hide()
        if self.is_bar():
            self.orb.focus_entry()
            return
        self.quick.show(self.orb.box())

    def ask_quick(self, text: str) -> None:
        if not self.jarvis:
            self.open_window()
            return
        self.submit(text, quick=True)

    def _watch_from_orb(self, on: bool) -> None:
        self.watch_var.set(on)
        self._toggle_watch()

    def _toggle_orb(self) -> None:
        on = self.orb_var.get()
        self.settings["orb"] = on
        self._save_settings()
        if on and not self.orb:
            self._make_orb()
        elif on and self.orb:
            self.orb.show()
        elif self.orb:
            self.orb.win.destroy()
            self.orb = None
            self.bubble.on_speak = None
            self.bubble.hide()

    def _toggle_startup(self) -> None:
        on = self.startup_var.get()
        try:
            set_start_with_windows(on)
        except Exception as err:
            log.exception("Could not change start with Windows")
            self.startup_var.set(starts_with_windows())
            messagebox.showerror(APP_NAME, f"Couldn't change that setting:\n{err}", parent=self.root)
            return
        self._write("JARVIS will now start with Windows, on the desktop only.\n" if on else
                    "JARVIS won't start with Windows any more.\n", "note")

    def quit(self) -> None:
        if self.live_on():
            self.jarvis.stop_event.set()
            self.live.stop()
            self.live.thread.join(timeout=2)  # lets go of the microphone
        if self.worker and self.worker.is_alive():
            if not messagebox.askyesno(APP_NAME, "JARVIS is working. Stop and close?", parent=self.root):
                return
            self.stop()
        self.root.destroy()


def main() -> None:
    root = tk.Tk()
    try:
        JarvisApp(root, background="--background" in sys.argv)
        root.mainloop()
    except Exception:
        log.exception("JARVIS crashed")
        raise


if __name__ == "__main__":
    main()
