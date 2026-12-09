"""A small chess engine in plain Python: legal moves (castling, en passant, promotion), check,
checkmate, stalemate and draws, FEN in and out, SAN move names, and an alpha-beta search with
quiescence. It runs on the PC, so JARVIS can play whole games with no AI requests at all.

Board: a 120-square mailbox (10 columns x 12 rows) so off-board moves are easy to spot.
Squares 21..98; a8 = 21, h8 = 28, a1 = 91, h1 = 98. White pieces are upper case.
"""

from __future__ import annotations

import random
import time
from dataclasses import dataclass, field

N, E, S, W = -10, 1, 10, -1
DIRS = {
    "N": (N + N + E, N + N + W, S + S + E, S + S + W, E + E + N, E + E + S, W + W + N, W + W + S),
    "B": (N + E, N + W, S + E, S + W),
    "R": (N, E, S, W),
    "Q": (N, E, S, W, N + E, N + W, S + E, S + W),
    "K": (N, E, S, W, N + E, N + W, S + E, S + W),
}
SLIDERS = {"B", "R", "Q"}
VALUE = {"P": 100, "N": 320, "B": 330, "R": 500, "Q": 900, "K": 0}

START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

# piece-square tables from White's side, a8..h8 first (simplified, well-known values)
PST = {
    "P": [0, 0, 0, 0, 0, 0, 0, 0, 50, 50, 50, 50, 50, 50, 50, 50, 10, 10, 20, 30, 30, 20, 10, 10,
          5, 5, 10, 25, 25, 10, 5, 5, 0, 0, 0, 20, 20, 0, 0, 0, 5, -5, -10, 0, 0, -10, -5, 5,
          5, 10, 10, -20, -20, 10, 10, 5, 0, 0, 0, 0, 0, 0, 0, 0],
    "N": [-50, -40, -30, -30, -30, -30, -40, -50, -40, -20, 0, 0, 0, 0, -20, -40, -30, 0, 10, 15, 15, 10, 0, -30,
          -30, 5, 15, 20, 20, 15, 5, -30, -30, 0, 15, 20, 20, 15, 0, -30, -30, 5, 10, 15, 15, 10, 5, -30,
          -40, -20, 0, 5, 5, 0, -20, -40, -50, -40, -30, -30, -30, -30, -40, -50],
    "B": [-20, -10, -10, -10, -10, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 10, 10, 5, 0, -10,
          -10, 5, 5, 10, 10, 5, 5, -10, -10, 0, 10, 10, 10, 10, 0, -10, -10, 10, 10, 10, 10, 10, 10, -10,
          -10, 5, 0, 0, 0, 0, 5, -10, -20, -10, -10, -10, -10, -10, -10, -20],
    "R": [0, 0, 0, 0, 0, 0, 0, 0, 5, 10, 10, 10, 10, 10, 10, 5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5,
          -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, 0, 0, 0, 5, 5, 0, 0, 0],
    "Q": [-20, -10, -10, -5, -5, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 5, 5, 5, 0, -10,
          -5, 0, 5, 5, 5, 5, 0, -5, 0, 0, 5, 5, 5, 5, 0, -5, -10, 5, 5, 5, 5, 5, 0, -10,
          -10, 0, 5, 0, 0, 0, 0, -10, -20, -10, -10, -5, -5, -10, -10, -20],
    "K": [-30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30,
          -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30,
          -20, -30, -30, -40, -40, -30, -30, -20, -10, -20, -20, -20, -20, -20, -20, -10,
          20, 20, 0, 0, 0, 0, 20, 20, 20, 30, 10, 0, 0, 10, 30, 20],
    "KE": [-50, -40, -30, -20, -20, -30, -40, -50, -30, -20, -10, 0, 0, -10, -20, -30,
           -30, -10, 20, 30, 30, 20, -10, -30, -30, -10, 30, 40, 40, 30, -10, -30,
           -30, -10, 30, 40, 40, 30, -10, -30, -30, -10, 20, 30, 30, 20, -10, -30,
           -30, -30, 0, 0, 0, 0, -30, -30, -50, -30, -30, -30, -30, -30, -30, -50],
}

LEVELS = {  # name -> (max depth, seconds, randomness in centipawns)
    "easy": (1, 0.3, 120),
    "medium": (3, 1.0, 25),
    "hard": (5, 2.5, 0),
}


def sq_index(name: str) -> int:
    f, r = "abcdefgh".index(name[0]), int(name[1])
    return 21 + f + (8 - r) * 10


def sq_name(i: int) -> str:
    return "abcdefgh"[(i - 21) % 10] + str(8 - (i - 21) // 10)


def on_board(i: int) -> bool:
    return 21 <= i <= 98 and 1 <= i % 10 <= 8


def _pst_index(i: int, white: bool) -> int:
    f, r = (i - 21) % 10, (i - 21) // 10  # r: 0 = rank 8
    return r * 8 + f if white else (7 - r) * 8 + f


@dataclass(frozen=True)
class Move:
    frm: int
    to: int
    promo: str = ""  # "Q", "R", "B" or "N" (upper case)

    def uci(self) -> str:
        return sq_name(self.frm) + sq_name(self.to) + self.promo.lower()


@dataclass
class Position:
    board: list = field(default_factory=list)  # 120 entries: piece letter, "." empty, " " off board
    white: bool = True  # White to move
    castling: str = "KQkq"
    ep: int | None = None  # en passant target square
    halfmove: int = 0
    fullmove: int = 1

    # ---- FEN ---------------------------------------------------------------------------------

    @classmethod
    def from_fen(cls, fen: str = START) -> "Position":
        parts = fen.split()
        if len(parts) < 4:
            raise ValueError("a FEN needs at least 4 fields")
        rows = parts[0].split("/")
        if len(rows) != 8:
            raise ValueError("a FEN board needs 8 ranks")
        board = [" "] * 120
        for r, row in enumerate(rows):
            f = 0
            for ch in row:
                if ch.isdigit():
                    for _ in range(int(ch)):
                        board[21 + r * 10 + f] = "."
                        f += 1
                elif ch.upper() in VALUE:
                    board[21 + r * 10 + f] = ch
                    f += 1
                else:
                    raise ValueError(f"bad piece {ch!r} in FEN")
            if f != 8:
                raise ValueError("each FEN rank needs 8 squares")
        castling = "" if parts[2] == "-" else "".join(c for c in parts[2] if c in "KQkq")
        ep = None if parts[3] == "-" else sq_index(parts[3])
        half = int(parts[4]) if len(parts) > 4 else 0
        full = int(parts[5]) if len(parts) > 5 else 1
        pos = cls(board, parts[1] == "w", castling, ep, half, full)
        if pos.board.count("K") != 1 or pos.board.count("k") != 1:
            raise ValueError("each side needs exactly one king")
        return pos

    def fen(self) -> str:
        rows = []
        for r in range(8):
            row, empty = "", 0
            for f in range(8):
                p = self.board[21 + r * 10 + f]
                if p == ".":
                    empty += 1
                else:
                    row += (str(empty) if empty else "") + p
                    empty = 0
            rows.append(row + (str(empty) if empty else ""))
        return " ".join(["/".join(rows), "w" if self.white else "b", self.castling or "-",
                         sq_name(self.ep) if self.ep else "-", str(self.halfmove), str(self.fullmove)])

    def key(self) -> str:
        """What counts for repetition: the board, side, castling and en passant."""
        return " ".join(self.fen().split()[:4])

    # ---- moves ---------------------------------------------------------------------------------

    def mine(self, p: str) -> bool:
        return p not in ". " and p.isupper() == self.white

    def theirs(self, p: str) -> bool:
        return p not in ". " and p.isupper() != self.white

    def attacked(self, sq: int, by_white: bool) -> bool:
        b = self.board
        pawn = "P" if by_white else "p"
        for d in ((S + E, S + W) if by_white else (N + E, N + W)):
            if b[sq + d] == pawn:
                return True
        knight = "N" if by_white else "n"
        for d in DIRS["N"]:
            if b[sq + d] == knight:
                return True
        king = "K" if by_white else "k"
        for d in DIRS["K"]:
            if b[sq + d] == king:
                return True
        rq = ("R", "Q") if by_white else ("r", "q")
        bq = ("B", "Q") if by_white else ("b", "q")
        for dirs, hit in ((DIRS["R"], rq), (DIRS["B"], bq)):
            for d in dirs:
                j = sq + d
                while b[j] == ".":
                    j += d
                if b[j] in hit:
                    return True
        return False

    def king_square(self, white: bool) -> int:
        return self.board.index("K" if white else "k")

    def in_check(self) -> bool:
        return self.attacked(self.king_square(self.white), not self.white)

    def pseudo_moves(self, captures_only: bool = False):
        b, white = self.board, self.white
        for i in range(21, 99):
            p = b[i]
            if not self.mine(p):
                continue
            kind = p.upper()
            if kind == "P":
                fwd = N if white else S
                last = (21 <= i + fwd <= 28) if white else (91 <= i + fwd <= 98)
                promos = ("Q", "N", "R", "B") if last else ("",)
                if not captures_only or last:
                    if b[i + fwd] == ".":
                        for pr in promos:
                            yield Move(i, i + fwd, pr)
                        start = 81 <= i <= 88 if white else 31 <= i <= 38
                        if start and b[i + 2 * fwd] == "." and not captures_only:
                            yield Move(i, i + 2 * fwd)
                for d in (fwd + E, fwd + W):
                    if self.theirs(b[i + d]) or i + d == self.ep:
                        for pr in promos:
                            yield Move(i, i + d, pr)
                continue
            for d in DIRS[kind]:
                j = i + d
                while True:
                    q = b[j]
                    if q == " " or self.mine(q):
                        break
                    if q == "." and not captures_only:
                        yield Move(i, j)
                    elif q != ".":
                        yield Move(i, j)
                        break
                    if kind not in SLIDERS:
                        break
                    j += d
        if captures_only:
            return
        # castling
        if white and b[95] == "K" and not self.attacked(95, False):
            if "K" in self.castling and b[96] == b[97] == "." and b[98] == "R" \
                    and not self.attacked(96, False):
                yield Move(95, 97)
            if "Q" in self.castling and b[94] == b[93] == b[92] == "." and b[91] == "R" \
                    and not self.attacked(94, False):
                yield Move(95, 93)
        if not white and b[25] == "k" and not self.attacked(25, True):
            if "k" in self.castling and b[26] == b[27] == "." and b[28] == "r" \
                    and not self.attacked(26, True):
                yield Move(25, 27)
            if "q" in self.castling and b[24] == b[23] == b[22] == "." and b[21] == "r" \
                    and not self.attacked(24, True):
                yield Move(25, 23)

    def make(self, m: Move) -> "Position":
        b = self.board[:]
        p = b[m.frm]
        kind = p.upper()
        captured = b[m.to]
        b[m.to], b[m.frm] = p, "."
        ep = None
        if kind == "P":
            if m.to == self.ep:  # en passant: remove the pawn behind
                b[m.to + (S if self.white else N)] = "."
                captured = "p" if self.white else "P"
            if abs(m.to - m.frm) == 20:
                ep = (m.to + m.frm) // 2
            if m.promo:
                b[m.to] = m.promo if self.white else m.promo.lower()
        if kind == "K" and abs(m.to - m.frm) == 2:  # castling: move the rook
            if m.to == 97:
                b[96], b[98] = "R", "."
            elif m.to == 93:
                b[94], b[91] = "R", "."
            elif m.to == 27:
                b[26], b[28] = "r", "."
            elif m.to == 23:
                b[24], b[21] = "r", "."
        castling = self.castling
        for sq, lost in ((95, "KQ"), (25, "kq"), (98, "K"), (91, "Q"), (28, "k"), (21, "q")):
            if m.frm == sq or m.to == sq:
                castling = "".join(c for c in castling if c not in lost)
        half = 0 if kind == "P" or captured != "." else self.halfmove + 1
        return Position(b, not self.white, castling, ep, half, self.fullmove + (0 if self.white else 1))

    def legal_moves(self) -> list[Move]:
        out = []
        for m in self.pseudo_moves():
            nxt = self.make(m)
            if not nxt.attacked(nxt.king_square(self.white), not self.white):
                out.append(m)
        return out

    def is_capture(self, m: Move) -> bool:
        return self.board[m.to] != "." or (self.board[m.frm].upper() == "P" and m.to == self.ep)

    # ---- names ---------------------------------------------------------------------------------

    def san(self, m: Move) -> str:
        p = self.board[m.frm].upper()
        if p == "K" and abs(m.to - m.frm) == 2:
            name = "O-O" if m.to > m.frm else "O-O-O"
        else:
            cap = self.is_capture(m)
            if p == "P":
                name = (sq_name(m.frm)[0] + "x" if cap else "") + sq_name(m.to)
                if m.promo:
                    name += "=" + m.promo
            else:
                others = [o for o in self.legal_moves() if o.to == m.to and o.frm != m.frm
                          and self.board[o.frm].upper() == p]
                dis = ""
                if others:
                    same_file = any(sq_name(o.frm)[0] == sq_name(m.frm)[0] for o in others)
                    same_rank = any(sq_name(o.frm)[1] == sq_name(m.frm)[1] for o in others)
                    dis = sq_name(m.frm)[0] if not same_file else (
                        sq_name(m.frm)[1] if not same_rank else sq_name(m.frm))
                name = p + dis + ("x" if cap else "") + sq_name(m.to)
        nxt = self.make(m)
        if nxt.in_check():
            name += "#" if not nxt.legal_moves() else "+"
        return name

    def parse(self, text: str) -> Move:
        """A move from UCI ('e2e4', 'e7e8q') or SAN ('Nf3', 'exd5', 'O-O')."""
        text = text.strip().replace("0", "O")
        legal = self.legal_moves()
        low = text.lower()
        if len(low) in (4, 5) and low[0] in "abcdefgh" and low[2] in "abcdefgh":
            for m in legal:
                if m.uci() == low or (len(low) == 4 and m.uci() == low + "q"):
                    return m
        clean = text.rstrip("+#!?")
        for m in legal:
            if self.san(m).rstrip("+#") == clean:
                return m
        raise ValueError(f"{text!r} isn't a legal move here")

    # ---- game state ----------------------------------------------------------------------------

    def insufficient_material(self) -> bool:
        pieces = [p.upper() for p in self.board if p not in ". " and p.upper() != "K"]
        return not pieces or pieces in (["N"], ["B"])


def outcome(pos: Position, history: list[str] | None = None) -> str | None:
    """None while the game goes on, otherwise a short description of how it ended."""
    if not pos.legal_moves():
        if pos.in_check():
            return "Checkmate. " + ("Black" if pos.white else "White") + " wins."
        return "Stalemate: a draw."
    if pos.insufficient_material():
        return "Draw: not enough pieces left to checkmate."
    if pos.halfmove >= 100:
        return "Draw by the 50-move rule."
    if history and history.count(pos.key()) >= 3:
        return "Draw by threefold repetition."
    return None


# ---- the search ------------------------------------------------------------------------------

def evaluate(pos: Position) -> int:
    """Score in centipawns from the side to move's point of view."""
    b = pos.board
    material = sum(VALUE[p.upper()] for p in b if p not in ". " and p.upper() not in "PK")
    endgame = material <= 2600
    score = 0
    for i in range(21, 99):
        p = b[i]
        if p in ". ":
            continue
        white = p.isupper()
        kind = p.upper()
        table = PST["KE" if kind == "K" and endgame else kind]
        v = VALUE[kind] + table[_pst_index(i, white)]
        score += v if white else -v
    return score if pos.white else -score


class Searcher:
    MATE = 100_000

    def __init__(self, seconds: float) -> None:
        self.deadline = time.monotonic() + seconds
        self.nodes = 0
        self.stopped = False

    def _order(self, pos: Position, moves: list[Move]) -> list[Move]:
        def key(m: Move) -> int:
            victim = pos.board[m.to]
            gain = VALUE[victim.upper()] * 10 - VALUE[pos.board[m.frm].upper()] if victim not in ". " else 0
            return -(gain + (800 if m.promo == "Q" else 0))
        return sorted(moves, key=key)

    def quiesce(self, pos: Position, alpha: int, beta: int, depth: int = 0) -> int:
        stand = evaluate(pos)
        if stand >= beta or depth > 6:
            return stand
        alpha = max(alpha, stand)
        for m in self._order(pos, list(pos.pseudo_moves(captures_only=True))):
            nxt = pos.make(m)
            if nxt.attacked(nxt.king_square(pos.white), not pos.white):
                continue
            score = -self.quiesce(nxt, -beta, -alpha, depth + 1)
            if score >= beta:
                return score
            alpha = max(alpha, score)
        return alpha

    def negamax(self, pos: Position, depth: int, alpha: int, beta: int, ply: int) -> int:
        self.nodes += 1
        if self.nodes % 512 == 0 and time.monotonic() > self.deadline:
            self.stopped = True
        if self.stopped:
            return 0
        if depth <= 0:
            return self.quiesce(pos, alpha, beta)
        moves = pos.legal_moves()
        if not moves:
            return -(self.MATE - ply) if pos.in_check() else 0
        if pos.halfmove >= 100:
            return 0
        best = -self.MATE * 2
        for m in self._order(pos, moves):
            score = -self.negamax(pos.make(m), depth - 1, -beta, -alpha, ply + 1)
            best = max(best, score)
            alpha = max(alpha, score)
            if alpha >= beta:
                break
        return best


def best_move(pos: Position, level: str = "medium", rng: random.Random | None = None) -> tuple[Move, int]:
    """(move, score in centipawns for the side to move). Iterative deepening within the level's
    time; easier levels add some randomness so they make human-like mistakes."""
    depth_max, seconds, noise = LEVELS.get(level, LEVELS["medium"])
    rng = rng or random.Random()
    moves = pos.legal_moves()
    if not moves:
        raise ValueError("no legal moves: the game is over")
    if len(moves) == 1:
        return moves[0], 0
    searcher = Searcher(seconds)
    scored: list[tuple[int, Move]] = [(0, m) for m in moves]
    for depth in range(1, depth_max + 1):
        results = []
        alpha = -Searcher.MATE * 2
        ordered = [m for _s, m in sorted(scored, key=lambda t: -t[0])]
        for m in ordered:
            # with randomness every move needs its exact score; otherwise a cut-off is enough
            s = -searcher.negamax(pos.make(m), depth - 1, -Searcher.MATE * 2,
                                  Searcher.MATE * 2 if noise else -alpha, 1)
            if searcher.stopped:
                break
            results.append((s, m))
            if not noise:
                alpha = max(alpha, s)
        if searcher.stopped:
            if results and depth > 1:  # keep the finished part of a deeper search if it found better
                done = {m: s for s, m in results}
                scored = [(done.get(m, s), m) for s, m in scored]
            break
        scored = results
    pick = [(s + (rng.uniform(-noise, noise) if noise else 0), s, m) for s, m in scored]
    _noisy, score, move = max(pick, key=lambda t: t[0])
    return move, score


def run(args: dict) -> str:
    """The chess_engine tool: the best move in a position given as FEN."""
    try:
        pos = Position.from_fen(str(args.get("fen", "")).strip())
    except (ValueError, IndexError) as err:
        return f"Error: that FEN isn't valid ({err}). Give all 6 fields, e.g. '{START}'."
    end = outcome(pos)
    if end:
        return f"The game is over in this position: {end}"
    level = str(args.get("level", "hard"))
    move, score = best_move(pos, level if level in LEVELS else "hard")
    nxt = pos.make(move)
    return (f"Best move: {pos.san(move)} ({move.uci()}: from {sq_name(move.frm)} to {sq_name(move.to)}"
            + (f", promote to {move.promo}" if move.promo else "") + f"). Score {score / 100:+.1f} for "
            f"{'White' if pos.white else 'Black'}. Position after it: {nxt.fen()}")


DESCRIPTION = (
    "A chess engine on this computer (no internet). Give it a position as FEN and it returns the "
    "best move (in SAN and as from/to squares) and the position after it. Use it when playing chess "
    "on screen against a site's computer bot, or to analyse a position the user asks about. Never "
    "use it to help in rated games or games against real people."
)
SCHEMA = {
    "type": "object",
    "properties": {
        "fen": {"type": "string", "description": "The position in FEN, with the side to move."},
        "level": {"type": "string", "enum": list(LEVELS), "description": "Default hard."},
    },
    "required": ["fen"],
}
