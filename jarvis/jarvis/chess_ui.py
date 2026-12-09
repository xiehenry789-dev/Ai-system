"""The JARVIS chess board: play JARVIS, or watch JARVIS play itself, for whole games with no
prompting. JARVIS thinks with the engine on this computer, so it costs no AI requests.

Click a piece, then a square (legal squares light up). Pawns promote to a queen.
"""

from __future__ import annotations

import random
import threading
import tkinter as tk
from tkinter import ttk
from typing import Callable

from .chess_engine import START, Move, Position, best_move, outcome, sq_name
from .theme import ACCENT, BG, DIM, FG, LINE, PANEL, WARN, WATCH, font, mix

SQ = 66
LIGHT, DARK = "#33476b", "#1a253f"
GLYPH = {"K": "♚", "Q": "♛", "R": "♜", "B": "♝", "N": "♞", "P": "♟"}

LINES = {
    "start_you": ["Let's play. Your move.", "Good luck. You'll need it… just kidding. Your move."],
    "start_me": ["I'll start then.", "My move first. Let's see what you've got."],
    "check": ["Check.", "Check. Careful now.", "Check!"],
    "capture": ["I'll take that, thank you.", "That piece is mine now.", "Got one."],
    "good_for_me": ["I like my position.", "This is going my way.", "Hmm, I think I'm better here."],
    "good_for_you": ["Nice move.", "Ooh, that was strong.", "You're playing well."],
}


class ChessWindow:
    """mode: 'white' (you play White), 'black' (you play Black) or 'watch' (JARVIS vs JARVIS)."""

    def __init__(self, root: tk.Misc, mode: str = "white", level: str = "medium",
                 on_say: Callable[[str], None] | None = None) -> None:
        self.root = root
        self.on_say = on_say  # also show JARVIS's lines elsewhere (the bubble)
        self.win = tk.Toplevel(root)
        self.win.title("JARVIS Chess")
        self.win.configure(bg=BG)
        self.win.resizable(False, False)
        self.rng = random.Random()
        self.thinking = False
        self.selected: int | None = None
        self.targets: dict[int, Move] = {}
        self.last_move: Move | None = None
        self.flipped = False
        self.after_job = None

        left = tk.Frame(self.win, bg=BG)
        left.pack(side="left", padx=(16, 8), pady=16)
        self.canvas = tk.Canvas(left, width=SQ * 8 + 24, height=SQ * 8 + 24, bg=BG, highlightthickness=0)
        self.canvas.pack()
        self.canvas.bind("<Button-1>", self._click)

        right = tk.Frame(self.win, bg=BG, width=250)
        right.pack(side="left", fill="y", padx=(8, 16), pady=16)
        tk.Label(right, text="JARVIS CHESS", bg=BG, fg=ACCENT, font=font(12, "bold")).pack(anchor="w")
        self.status = tk.Label(right, text="", bg=BG, fg=FG, font=font(10), wraplength=240,
                               justify="left", anchor="w")
        self.status.pack(anchor="w", fill="x", pady=(6, 2))
        self.saying = tk.Label(right, text="", bg=BG, fg=mix(FG, ACCENT, 0.5), font=font(10, slant="italic"),
                               wraplength=240, justify="left", anchor="w")
        self.saying.pack(anchor="w", fill="x", pady=(0, 8))
        self.moves = tk.Text(right, width=28, height=16, bg=PANEL, fg=FG, relief="flat", bd=0,
                             font=("Consolas", 10), state="disabled", highlightthickness=0, padx=8, pady=6)
        self.moves.pack(fill="both", expand=True)

        row = tk.Frame(right, bg=BG)
        row.pack(fill="x", pady=(10, 4))
        tk.Label(row, text="Level", bg=BG, fg=DIM, font=font(9)).pack(side="left")
        self.level = tk.StringVar(value=level)
        ttk.Combobox(row, textvariable=self.level, width=8, state="readonly",
                     values=["easy", "medium", "hard"]).pack(side="left", padx=6)
        b = tk.Frame(right, bg=BG)
        b.pack(fill="x", pady=4)
        ttk.Button(b, text="New: I'm White", command=lambda: self.new_game("white")).pack(fill="x")
        ttk.Button(b, text="New: I'm Black", command=lambda: self.new_game("black")).pack(fill="x", pady=4)
        ttk.Button(b, text="Watch JARVIS play itself", command=lambda: self.new_game("watch")).pack(fill="x")
        b2 = tk.Frame(right, bg=BG)
        b2.pack(fill="x", pady=(8, 0))
        ttk.Button(b2, text="Undo", command=self.undo).pack(side="left", expand=True, fill="x")
        ttk.Button(b2, text="Flip", command=self.flip).pack(side="left", expand=True, fill="x", padx=(6, 0))

        self.win.protocol("WM_DELETE_WINDOW", self.close)
        self.new_game(mode)

    # ---- game flow -----------------------------------------------------------------------------

    def new_game(self, mode: str) -> None:
        if self.after_job:
            try:
                self.win.after_cancel(self.after_job)
            except tk.TclError:
                pass
            self.after_job = None
        self.thinking = False
        self.mode = mode
        self.pos = Position.from_fen(START)
        self.history = [self.pos.key()]
        self.positions = [self.pos]
        self.sans: list[str] = []
        self.last_move = None
        self.selected, self.targets = None, {}
        self.flipped = mode == "black"
        self.prev_score = 0
        self._token = object()  # a JARVIS move from an old game is ignored
        self._write_moves()
        self.draw()
        if mode == "watch":
            self._say("Watch me play myself. White and Black are both me, so I can't lose.")
        else:
            self._say(self.rng.choice(LINES["start_you" if mode == "white" else "start_me"]))
        self._next()

    def jarvis_to_move(self) -> bool:
        return self.mode == "watch" or (self.mode == "white") != self.pos.white

    def _next(self) -> None:
        end = outcome(self.pos, self.history)
        if end:
            self.status.config(text=end, fg=WARN)
            self._say(self._end_line(end))
            if self.mode == "watch":  # keep the show going
                self.after_job = self.win.after(6000, lambda: self.new_game("watch")
                                                if self.win.winfo_exists() and self.mode == "watch" else None)
            return
        side = "White" if self.pos.white else "Black"
        if self.jarvis_to_move():
            self.status.config(text=f"{side} to move · JARVIS is thinking…", fg=mix(FG, ACCENT, 0.4))
            self._think()
        else:
            check = " You're in check!" if self.pos.in_check() else ""
            self.status.config(text=f"Your move ({side}).{check}", fg=FG)

    def _think(self) -> None:
        self.thinking = True
        pos, level, token = self.pos, self.level.get(), self._token
        result: dict = {}

        def work() -> None:
            try:
                result["move"], result["score"] = best_move(pos, level, self.rng)
            except Exception as err:  # never leave the board stuck
                result["error"] = err

        t = threading.Thread(target=work, daemon=True)
        t.start()
        delay = 700 if self.mode == "watch" else 250  # a beat, so moves don't flash past

        def poll() -> None:
            if not self.win.winfo_exists():
                return
            if t.is_alive():
                self.after_job = self.win.after(40, poll)
                return
            self.thinking = False
            if token is not self._token or "move" not in result:
                return
            self._play(result["move"], jarvis_score=result["score"])

        self.after_job = self.win.after(delay, poll)

    def _play(self, m: Move, jarvis_score: int | None = None) -> None:
        captured = self.pos.is_capture(m)
        san = self.pos.san(m)
        mover_white = self.pos.white
        self.pos = self.pos.make(m)
        self.positions.append(self.pos)
        self.history.append(self.pos.key())
        self.sans.append(san)
        self.last_move = m
        self.selected, self.targets = None, {}
        self._write_moves()
        self.draw()
        if self.mode != "watch":
            if jarvis_score is not None:  # JARVIS just moved
                if san.endswith("+"):
                    self._say(self.rng.choice(LINES["check"]))
                elif captured and self.rng.random() < 0.5:
                    self._say(self.rng.choice(LINES["capture"]))
                elif jarvis_score - self.prev_score > 150 and self.rng.random() < 0.6:
                    self._say(self.rng.choice(LINES["good_for_me"]))
                self.prev_score = jarvis_score
        else:
            who = "White" if mover_white else "Black"
            self.saying.config(text=f"{who}: {san}")
        self._next()

    def _end_line(self, end: str) -> str:
        if not end.startswith("Checkmate"):
            return "A draw. Well played."
        white_won = "White wins" in end
        if self.mode == "watch":
            return "Checkmate. I win. And I lose. New game in a few seconds."
        you_won = white_won == (self.mode == "white")
        return "You beat me! Good game." if you_won else "Checkmate. Good game! Want a rematch?"

    def undo(self) -> None:
        """Take back your last move (and JARVIS's reply)."""
        if self.mode == "watch" or len(self.positions) < 2:
            return
        self._token = object()
        self.thinking = False
        steps = 1 if self.jarvis_to_move() else 2  # while it's your turn, also undo JARVIS's reply
        steps = min(steps, len(self.positions) - 1)
        for _ in range(steps):
            self.positions.pop()
            self.history.pop()
            self.sans.pop()
        self.pos = self.positions[-1]
        self.last_move = None
        self.selected, self.targets = None, {}
        self._write_moves()
        self.draw()
        self._say("Taken back.")
        self._next()

    def flip(self) -> None:
        self.flipped = not self.flipped
        self.draw()

    def close(self) -> None:
        self._token = object()
        self.win.destroy()

    # ---- input ---------------------------------------------------------------------------------

    def _square_at(self, x: int, y: int) -> int | None:
        f, r = (x - 12) // SQ, (y - 12) // SQ
        if not (0 <= f < 8 and 0 <= r < 8):
            return None
        if self.flipped:
            f, r = 7 - f, 7 - r
        return 21 + f + r * 10

    def _click(self, e) -> None:
        if self.thinking or self.jarvis_to_move() or outcome(self.pos, self.history):
            return
        sq = self._square_at(e.x, e.y)
        if sq is None:
            return
        if sq in self.targets:
            self._play(self.targets[sq])
            return
        if self.pos.mine(self.pos.board[sq]):
            self.selected = sq
            self.targets = {}
            for m in self.pos.legal_moves():
                if m.frm == sq and (not m.promo or m.promo == "Q"):
                    self.targets[m.to] = m
        else:
            self.selected, self.targets = None, {}
        self.draw()

    # ---- drawing -------------------------------------------------------------------------------

    def _xy(self, sq: int) -> tuple[int, int]:
        f, r = (sq - 21) % 10, (sq - 21) // 10
        if self.flipped:
            f, r = 7 - f, 7 - r
        return 12 + f * SQ, 12 + r * SQ

    def draw(self) -> None:
        c = self.canvas
        c.delete("all")
        c.create_rectangle(4, 4, SQ * 8 + 20, SQ * 8 + 20, outline=mix(BG, ACCENT, 0.5), width=2)
        check_sq = self.pos.king_square(self.pos.white) if self.pos.in_check() else None
        for r in range(8):
            for f in range(8):
                sq = 21 + f + r * 10
                x, y = self._xy(sq)
                color = LIGHT if (f + r) % 2 == 0 else DARK
                if self.last_move and sq in (self.last_move.frm, self.last_move.to):
                    color = mix(color, ACCENT, 0.28)
                if sq == self.selected:
                    color = mix(color, ACCENT, 0.5)
                if sq == check_sq:
                    color = mix(color, "#ef4444", 0.6)
                c.create_rectangle(x, y, x + SQ, y + SQ, fill=color, outline="")
                if sq in self.targets:
                    cx, cy = x + SQ / 2, y + SQ / 2
                    if self.pos.board[sq] != ".":
                        c.create_oval(x + 4, y + 4, x + SQ - 4, y + SQ - 4, outline=ACCENT, width=3)
                    else:
                        c.create_oval(cx - 8, cy - 8, cx + 8, cy + 8, fill=mix(color, ACCENT, 0.7), outline="")
                p = self.pos.board[sq]
                if p != ".":
                    self._piece(x + SQ / 2, y + SQ / 2 + 2, p)
        files = "abcdefgh"[::-1] if self.flipped else "abcdefgh"
        ranks = "12345678" if self.flipped else "87654321"
        for i in range(8):
            c.create_text(12 + i * SQ + SQ - 6, 12 + 8 * SQ - 8, text=files[i], fill=DIM, font=font(8))
            c.create_text(18, 12 + i * SQ + 10, text=ranks[i], fill=DIM, font=font(8))

    def _piece(self, x: float, y: float, p: str) -> None:
        g = GLYPH[p.upper()]
        f = ("Segoe UI Symbol", 36) if self.win.tk.call("tk", "windowingsystem") == "win32" else ("DejaVu Sans", 34)
        if p.isupper():
            body, rim = "#f8fafc", "#0b1020"
        else:
            body, rim = "#0b1020", mix(WATCH, "#ffffff", 0.35)
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
            self.canvas.create_text(x + dx * 1.5, y + dy * 1.5, text=g, fill=rim, font=f)
        self.canvas.create_text(x, y, text=g, fill=body, font=f)

    def _write_moves(self) -> None:
        t = self.moves
        t.configure(state="normal")
        t.delete("1.0", "end")
        for i in range(0, len(self.sans), 2):
            black = self.sans[i + 1] if i + 1 < len(self.sans) else ""
            t.insert("end", f"{i // 2 + 1:>3}. {self.sans[i]:<8} {black}\n")
        t.see("end")
        t.configure(state="disabled")

    def _say(self, text: str) -> None:
        self.saying.config(text=text)
        if self.on_say:
            try:
                self.on_say(text)
            except Exception:
                pass
