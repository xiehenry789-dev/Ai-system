"""The desktop app's side of Live mode (live.py): the button, the shortcut, the menu, and showing
what you and JARVIS say. A mixin for gui.JarvisApp; methods run on the Tk thread unless noted."""

from __future__ import annotations

import logging
import threading
import tkinter as tk
from tkinter import messagebox

from .live import LiveSession, LiveUI
from .providers import PROVIDERS, friendly_error, load_key
from .robot import Ping, Robot
from .theme import ACCENT, WORK

log = logging.getLogger("jarvis")

LIVE_HOTKEY_TEXT = "Ctrl+Alt+L"
STATES = {"connecting": "Live · connecting…", "listening": "Live · listening", "working": "Live · working…"}

WELCOME = """In Live mode you talk with JARVIS while it watches your screen and works.

While it's on:
•  Your microphone and pictures of your whole screen (about one a second) go to Google Gemini. On \
the free tier Google may use and review them. Close anything private first.
•  JARVIS acts without asking before every step, even if "Ask before every action" is ticked. It \
still asks before it sends, buys, deletes, installs or submits something.

You're in charge:
•  Move the mouse and it lets go.
•  Press Esc twice to turn Live mode off.
•  It turns itself off after 5 quiet minutes.

Turn on Live mode?"""


class LiveMixin:
    live: LiveSession | None = None
    _live_heard = _live_said = ""
    _live_speaker = ""  # whose words are being written in the chat
    _live_log: list
    _live_idle_job: str | None = None
    _ping: Ping | None = None
    _capture: list | None = None  # collects the answer of a big task

    # ---- menu and button ---------------------------------------------------------------------

    def _build_live_menu(self, bar: tk.Menu) -> None:
        menu = tk.Menu(bar, tearoff=0)
        menu.add_command(label=f"Start or end Live mode  ({LIVE_HOTKEY_TEXT})", command=self.toggle_live)
        menu.add_separator()
        self.mute_var = tk.BooleanVar(value=False)
        menu.add_checkbutton(label="Mute my microphone", variable=self.mute_var, command=self._live_options)
        self.voice_var = tk.BooleanVar(value=self.settings.get("live_voice", True))
        menu.add_checkbutton(label="JARVIS speaks out loud", variable=self.voice_var, command=self._live_options)
        self.phones_var = tk.BooleanVar(value=self.settings.get("live_headphones", False))
        menu.add_checkbutton(label="I'm wearing headphones (easier to talk over JARVIS)",
                             variable=self.phones_var, command=self._live_options)
        bar.add_cascade(label="Live", menu=menu)

    def _live_options(self) -> None:
        self.settings["live_voice"] = self.voice_var.get()
        self.settings["live_headphones"] = self.phones_var.get()
        self._save_settings()
        sound = self.live.sound if self.live_on() else None
        if sound:
            sound.muted, sound.silent = self.mute_var.get(), not self.voice_var.get()
            sound.gate.headphones = self.phones_var.get()
            if sound.silent:
                sound.hush()

    def live_on(self) -> bool:
        return bool(self.live and self.live.running)

    def toggle_live(self) -> None:
        if self.live_on():
            self.live.stop()
        else:
            self.start_live()

    # ---- starting ----------------------------------------------------------------------------

    def _live_key(self) -> str | None:
        gemini = PROVIDERS["gemini"]
        key = load_key(gemini)
        if not key:
            self._show()
            provider, key = self._ask_for_key(gemini)
            if provider is not gemini:
                key = None
                self._write("Live mode needs a Google Gemini key (free from aistudio.google.com/apikey).\n", "warn")
        return key

    def start_live(self) -> None:
        if not self.jarvis:
            self.open_window()
            return
        if self._busy() or self._side_busy():
            self._write("I'm in the middle of something. Let me finish, or press Stop, then start Live mode.\n",
                        "note")
            return
        key = self._live_key()
        if not key:
            return
        if not self.settings.get("live_ok"):
            self._show()
            if not messagebox.askyesno("JARVIS – Live mode", WELCOME, parent=self.root, icon="warning", default="no"):
                return
            self.settings["live_ok"] = True
            self._save_settings()
        self._live_log, self._live_heard, self._live_said, self._live_speaker = [], "", "", ""
        remembered = self.memory.note() if self.settings.get("memory", True) else ""

        def post(kind: str):
            return lambda *args: self.events.put(("live", kind, *args))

        self.takeover.reset()
        self.live = self.make_live_session(
            key=key, takeover=self.takeover, guard=self.guard, remembered=remembered or "",
            on_target=self._live_target, headphones=self.phones_var.get(), voice=self.voice_var.get(),
            ui=LiveUI(state=post("state"), heard=post("heard"), said=post("said"), turn_done=post("turn"),
                      step=post("step"), note=post("note"), confirm=self._confirm_from_worker,
                      point=post("point"), big_task=self._live_big_task))
        self.mute_var.set(False)
        self.live.start()
        self.live_btn.config(text="End live")
        self.send_btn.config(state="normal")
        self.new_btn.config(state="disabled")
        self._write("\nLive mode is on. Just talk, or type here. "
                    "Move the mouse to take over, Esc twice to end.\n", "name")
        self._hide()

    make_live_session = staticmethod(LiveSession)  # tests replace it

    # ---- called from the session's threads ---------------------------------------------------

    def _live_target(self, kind: str, x: int | None, y: int | None) -> None:
        """The robot goes to each action, but Live mode doesn't wait for it: speed comes first."""
        if isinstance(self.orb, Robot):
            self.events.put(("robot", kind, x, y, threading.Event()))

    def _live_big_task(self, request: str) -> str:
        """Run a typed task to its end, on the session's thread, and return the answer."""
        from .agent import Stopped

        self._capture = answer = []
        self.jarvis.effort = self.effort
        try:
            self.jarvis.handle(request)
        except Stopped:
            self.jarvis.interrupted()
            return "The user stopped the task."
        except Exception as err:
            self.jarvis.interrupted()
            message = friendly_error(err, self.provider)
            if message is None:
                log.exception("Big task failed")
            return f"The task failed: {message or err}"
        finally:
            self._capture = None
        return "".join(answer).strip()[-4000:] or "Done."

    # ---- what the session reports ------------------------------------------------------------

    def _live_say(self, speaker: str, text: str) -> None:
        if self._live_speaker != speaker:
            self._live_speaker = speaker
            self._write("\n" + ("You: " if speaker == "you" else "JARVIS: "), "you" if speaker == "you" else "name")
            text = text.lstrip()
        self._write(text, "jarvis")

    def _live_event(self, kind: str, *args) -> None:
        if kind == "state":
            self._live_state(args[0])
        elif kind == "heard":
            self._live_heard += args[0]
            self._live_say("you", args[0])
        elif kind == "said":
            self._live_said += args[0]
            self._live_say("jarvis", args[0])
        elif kind == "turn":
            self._live_turn()
        elif kind == "step":
            self._live_speaker = ""
            self._write(f"\n  {args[0]}", "note")
            self.status.config(text=f"Live · {args[0]}")
            if self.is_bar():
                self.orb.set_status(args[0])
        elif kind == "note":
            self._live_speaker = ""
            self._write(f"\n{args[0]}\n", "warn")
            if self.orb and self.root.state() != "normal":
                self.bubble.show(args[0], self.orb.box(), seconds=8)
        elif kind == "point":
            self._live_point(*args)

    def _live_turn(self) -> None:
        said, heard = self._live_said.strip(), self._live_heard.strip()
        self._live_said = self._live_heard = ""
        if said or heard:
            self._live_log.append((heard, said))
        if said and self.orb and self.root.state() != "normal":
            self.bubble.show(said, self.orb.box(), seconds=min(20, 4 + len(said) / 15))

    def _live_state(self, state: str) -> None:
        if self._live_idle_job:
            self.root.after_cancel(self._live_idle_job)
            self._live_idle_job = None
        if state == "ended":
            self._live_ended()
            return
        self.status.config(text=STATES[state])
        if not self.orb:
            return
        if state == "working":
            self.orb.set_state("working")
        elif state == "listening":  # not at once: often the next steps follow right away
            self._live_idle_job = self.root.after(1200, self._live_rest)

    def _live_rest(self) -> None:
        self._live_idle_job = None
        if self.orb:
            self.orb.set_state("idle")

    def _live_ended(self) -> None:
        if self.live and self.live.running:
            self.live.thread.join(timeout=2)
        self._live_turn()
        self.live = None
        self._live_rest()
        self.live_btn.config(text="Go live")
        self.new_btn.config(state="normal")
        self.status.config(text=getattr(self, "ready_text", "Ready"))
        self._write("\n")
        if self._live_log and self.settings.get("memory", True) and self.settings.get("remember_chats", True):
            try:
                self.memory.log_exchange("(Live) " + " / ".join(h for h, _ in self._live_log if h),
                                         " / ".join(s for _, s in self._live_log if s))
            except Exception:
                log.exception("Could not save the conversation to memory")

    def _live_point(self, x: int, y: int, label: str) -> None:
        """Mark a spot for the user: a ring that pings a few times, with a short label beside it."""
        c = self.jarvis.computer
        tx = round(x * self.root.winfo_screenwidth() / max(1, c.screen_w))
        ty = round(y * self.root.winfo_screenheight() / max(1, c.screen_h))
        if self.is_robot():
            self.orb.act("click", tx, ty)
        if self._ping is None:
            self._ping = Ping(self.root)
        for i in range(5):
            self.root.after(i * 600, lambda: self._ping.show(tx, ty, WORK))
        if label:
            self.bubble.show(label, (tx - 24, ty - 24, 48, 48), seconds=6, color=ACCENT)
