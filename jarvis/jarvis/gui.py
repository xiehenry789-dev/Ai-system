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
from tkinter import messagebox, simpledialog, ttk
from tkinter.scrolledtext import ScrolledText

APP_NAME = "JARVIS"
KEYRING_SERVICE = "JARVIS"
KEYRING_USER = "anthropic-api-key"


def app_dir() -> Path:
    base = os.environ.get("APPDATA") or os.path.join(Path.home(), ".config")
    path = Path(base) / APP_NAME
    path.mkdir(parents=True, exist_ok=True)
    return path


logging.basicConfig(
    filename=app_dir() / "jarvis.log",
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
)
log = logging.getLogger("jarvis")


# ---- API key in the system credential store (Windows Credential Manager) ------------------

def load_key() -> str | None:
    if os.environ.get("ANTHROPIC_API_KEY"):
        return os.environ["ANTHROPIC_API_KEY"]
    try:
        import keyring

        return keyring.get_password(KEYRING_SERVICE, KEYRING_USER)
    except Exception:
        log.exception("Could not read the saved API key")
        return None


def save_key(key: str) -> None:
    import keyring

    keyring.set_password(KEYRING_SERVICE, KEYRING_USER, key)


def forget_key() -> None:
    try:
        import keyring

        keyring.delete_password(KEYRING_SERVICE, KEYRING_USER)
    except Exception:
        pass


# ---- the window -------------------------------------------------------------------------------

BG = "#0f172a"
PANEL = "#111827"
FG = "#e5e7eb"
DIM = "#94a3b8"
ACCENT = "#38bdf8"
WARN = "#fbbf24"


class JarvisApp:
    def __init__(self, root: tk.Tk, client=None) -> None:
        self.root = root
        self.events: queue.Queue = queue.Queue()
        self.worker: threading.Thread | None = None
        self.jarvis = None
        self._client = client  # tests inject a client; normally built from the saved key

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

        self._build_menu()
        self._build_widgets()
        root.protocol("WM_DELETE_WINDOW", self.on_close)
        root.after(50, self._drain)
        root.after(100, self._start)

    # -- layout --

    def _build_menu(self) -> None:
        bar = tk.Menu(self.root)
        settings = tk.Menu(bar, tearoff=0)
        settings.add_command(label="Change API key…", command=self.change_key)
        settings.add_command(label="Forget API key", command=self.remove_key)
        settings.add_separator()
        settings.add_command(label="Open log folder", command=lambda: self._open(app_dir()))
        bar.add_cascade(label="Settings", menu=settings)
        self.root.config(menu=bar)

    def _build_widgets(self) -> None:
        top = tk.Frame(self.root, bg=BG)
        top.pack(fill="x", padx=12, pady=(10, 4))
        tk.Label(top, text="JARVIS", fg=ACCENT, bg=BG, font=("Segoe UI", 16, "bold")).pack(side="left")
        self.status = tk.Label(top, text="Starting…", fg=DIM, bg=BG, font=("Segoe UI", 9))
        self.status.pack(side="left", padx=10)
        self.new_btn = ttk.Button(top, text="New chat", command=self.new_chat)
        self.new_btn.pack(side="right")

        self.log = ScrolledText(
            self.root, wrap="word", bg=PANEL, fg=FG, insertbackground=FG, relief="flat",
            font=("Segoe UI", 10), padx=10, pady=8, state="disabled",
        )
        self._log_pack = dict(fill="both", expand=True, padx=12, pady=4)
        self.log.tag_config("you", foreground=ACCENT, font=("Segoe UI", 10, "bold"))
        self.log.tag_config("jarvis", foreground=FG)
        self.log.tag_config("name", foreground=ACCENT, font=("Segoe UI", 10, "bold"))
        self.log.tag_config("note", foreground=DIM, font=("Segoe UI", 9))
        self.log.tag_config("warn", foreground=WARN)

        opts = tk.Frame(self.root, bg=BG)
        opts.pack(fill="x", padx=12)
        self.step_var = tk.BooleanVar(value=True)
        self.hide_var = tk.BooleanVar(value=True)
        self.effort_var = tk.StringVar(value="medium")
        for text, var in (("Ask before every action", self.step_var), ("Hide while working", self.hide_var)):
            tk.Checkbutton(opts, text=text, variable=var, bg=BG, fg=DIM, selectcolor=PANEL,
                           activebackground=BG, activeforeground=FG, highlightthickness=0,
                           bd=0).pack(side="left", padx=(0, 10))
        ttk.Combobox(opts, textvariable=self.effort_var, width=7, state="readonly",
                     values=["low", "medium", "high", "xhigh", "max"]).pack(side="right")
        tk.Label(opts, text="Effort", bg=BG, fg=DIM).pack(side="right", padx=4)

        bottom = tk.Frame(self.root, bg=BG)
        bottom.pack(fill="x", padx=12, pady=(6, 12))
        btns = tk.Frame(bottom, bg=BG)
        btns.pack(side="right", fill="y", padx=(8, 0))
        self.send_btn = ttk.Button(btns, text="Send", command=self.send)
        self.send_btn.pack(fill="x")
        self.stop_btn = ttk.Button(btns, text="Stop", command=self.stop, state="disabled")
        self.stop_btn.pack(fill="x", pady=(6, 0))
        self.entry = tk.Text(bottom, height=3, wrap="word", bg=PANEL, fg=FG, insertbackground=FG,
                             relief="flat", font=("Segoe UI", 10), padx=8, pady=6)
        self.entry.pack(side="left", fill="both", expand=True)
        self.entry.bind("<Return>", self._on_enter)

        # Pack the log last so it, not the controls, gives up space in a small window.
        bottom.pack_forget(); opts.pack_forget()
        bottom.pack(side="bottom", fill="x", padx=12, pady=(6, 12))
        opts.pack(side="bottom", fill="x", padx=12)
        self.log.pack(**self._log_pack)

    # -- writing to the log (main thread only) --

    def _write(self, text: str, tag: str = "jarvis") -> None:
        self.log.configure(state="normal")
        self.log.insert("end", text, tag)
        self.log.see("end")
        self.log.configure(state="disabled")

    # -- start-up --

    def _start(self) -> None:
        try:
            import anthropic

            from .agent import UI, Jarvis
        except Exception as err:  # missing package, no display access
            log.exception("Start-up failed")
            messagebox.showerror(APP_NAME, f"JARVIS could not start:\n{err}")
            self.root.destroy()
            return

        client = self._client
        if client is None:
            key = load_key() or self._ask_for_key()
            if not key:
                self._write("No API key yet. Use Settings → Change API key… to add one.\n", "warn")
                self.status.config(text="Needs an API key")
                return
            client = anthropic.Anthropic(api_key=key)

        ui = UI(say=lambda t: self.events.put(("say", t)),
                note=lambda t: self.events.put(("note", t)),
                confirm=self._confirm_from_worker,
                approve_action=self._approve_from_worker)
        self.jarvis = Jarvis(ui=ui, client=client)
        c = self.jarvis.computer
        self._write("JARVIS is ready. Tell me what you'd like done on your computer.\n", "name")
        self._write(f"Emergency stop: push the mouse into any screen corner, or press Stop.\n"
                    f"Screen {c.screen_w}×{c.screen_h}.\n\n", "note")
        self.status.config(text="Ready")
        self.entry.focus_set()

    def _ask_for_key(self) -> str | None:
        key = simpledialog.askstring(
            APP_NAME,
            "Paste your Anthropic API key (from console.anthropic.com → API Keys).\n"
            "It is saved in Windows Credential Manager, not in a file.",
            show="•", parent=self.root,
        )
        if key and key.strip():
            key = key.strip()
            try:
                save_key(key)
            except Exception:
                log.exception("Could not save the API key")
                messagebox.showwarning(APP_NAME, "The key works for now but could not be saved; "
                                                 "you'll be asked again next time.")
            return key
        return None

    # -- talking to the worker thread --

    def _confirm_from_worker(self, action: str, details: str) -> tuple[bool, str]:
        reply: queue.Queue = queue.Queue()
        self.events.put(("confirm", (action, details), reply))
        answer = reply.get()
        time.sleep(0.5)  # let this window get out of the way before the next action
        return answer

    def _approve_from_worker(self, desc: str) -> bool:
        if not self.step_var.get():
            return True
        reply: queue.Queue = queue.Queue()
        self.events.put(("approve", desc, reply))
        answer = reply.get()
        time.sleep(0.5)
        return answer

    def _drain(self) -> None:
        try:
            while True:
                item = self.events.get_nowait()
                kind = item[0]
                if kind == "say":
                    self._write(item[1], "jarvis")
                elif kind == "note":
                    self._write(item[1].rstrip("\n") + "\n", "note")
                elif kind == "confirm":
                    (action, details), reply = item[1], item[2]
                    reply.put(self._ask_confirm(action, details))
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
        if self.hide_var.get():
            self.root.iconify()

    def _show(self) -> None:
        self.root.deiconify()
        self.root.lift()

    # -- actions --

    def _on_enter(self, event) -> str | None:
        if event.state & 0x0001:  # Shift+Enter: new line
            return None
        self.send()
        return "break"

    def send(self) -> None:
        if not self.jarvis or (self.worker and self.worker.is_alive()):
            return
        text = self.entry.get("1.0", "end").strip()
        if not text:
            return
        self.entry.delete("1.0", "end")
        self._write("You: ", "you")
        self._write(text + "\n", "jarvis")
        self._write("JARVIS: ", "name")
        self.jarvis.effort = self.effort_var.get()
        self.send_btn.config(state="disabled")
        self.new_btn.config(state="disabled")
        self.stop_btn.config(state="normal")
        self.status.config(text="Working…")
        self._hide()
        self.worker = threading.Thread(target=self._work, args=(text,), daemon=True)
        # Give the window time to minimize before the first screenshot.
        self.root.after(600, self.worker.start)

    def _work(self, text: str) -> None:
        import anthropic
        import pyautogui

        from .agent import Stopped

        outcome = None
        try:
            self.jarvis.handle(text)
        except Stopped:
            self.jarvis.interrupted()
            outcome = "Stopped. Nothing further will run until you send a new request."
        except pyautogui.FailSafeException:
            self.jarvis.interrupted()
            outcome = "Emergency stop (mouse in a screen corner). Nothing further will run."
        except anthropic.AuthenticationError:
            self.jarvis.interrupted()
            outcome = "The API key was rejected. Use Settings → Change API key…"
        except anthropic.RateLimitError:
            self.jarvis.interrupted()
            outcome = "Rate limited by the API. Wait a moment and try again."
        except anthropic.APIStatusError as err:
            self.jarvis.interrupted()
            outcome = f"API error {err.status_code}: {err.message}"
        except anthropic.APIConnectionError:
            self.jarvis.interrupted()
            outcome = "Could not reach the API. Check your internet connection."
        except Exception as err:
            log.exception("Task failed")
            self.jarvis.interrupted()
            outcome = f"Something went wrong: {err}"
        self.events.put(("done", outcome))

    def _finish(self, outcome: str | None) -> None:
        self._show()
        if outcome:
            self._write("\n" + outcome + "\n", "warn")
        self._write("\n")
        self.send_btn.config(state="normal")
        self.new_btn.config(state="normal")
        self.stop_btn.config(state="disabled")
        self.status.config(text="Ready")
        self.entry.focus_set()

    def stop(self) -> None:
        if self.jarvis:
            self.jarvis.stop_event.set()
            self.status.config(text="Stopping…")

    def new_chat(self) -> None:
        if self.jarvis and not (self.worker and self.worker.is_alive()):
            self.jarvis.messages.clear()
            self.log.configure(state="normal")
            self.log.delete("1.0", "end")
            self.log.configure(state="disabled")
            self._write("New conversation.\n\n", "note")

    def change_key(self) -> None:
        if self.worker and self.worker.is_alive():
            return
        key = self._ask_for_key()
        if key:
            import anthropic

            if self.jarvis:
                self.jarvis.client = anthropic.Anthropic(api_key=key)
                self._write("API key updated.\n", "note")
            else:
                self._start()

    def remove_key(self) -> None:
        if messagebox.askyesno(APP_NAME, "Remove the saved API key from this computer?", parent=self.root):
            forget_key()
            self._write("Saved API key removed. It is still used until you close JARVIS.\n", "note")

    @staticmethod
    def _open(path: Path) -> None:
        if sys.platform == "win32":
            os.startfile(path)  # type: ignore[attr-defined]

    def on_close(self) -> None:
        if self.worker and self.worker.is_alive():
            if not messagebox.askyesno(APP_NAME, "JARVIS is working. Stop and close?", parent=self.root):
                return
            self.stop()
        self.root.destroy()


def main() -> None:
    root = tk.Tk()
    try:
        JarvisApp(root)
        root.mainloop()
    except Exception:
        log.exception("JARVIS crashed")
        raise


if __name__ == "__main__":
    main()
