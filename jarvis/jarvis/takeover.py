"""Who has the mouse: you or JARVIS.

- Move the mouse while JARVIS is acting and it lets go at once. Your hand always wins.
- Press Esc twice quickly, anywhere, to stop everything.

It only compares the mouse position with where JARVIS left it, and looks at the Esc key. No other
key is read, and nothing is recorded.
"""

from __future__ import annotations

import logging
import math
import sys
import threading
import time
from contextlib import contextmanager
from typing import Callable

import pyautogui

from .computer import ComputerError

log = logging.getLogger("jarvis")

TOLERANCE = 25  # pixels the mouse may drift (a bumped desk) before it counts as you taking over
RECENT = 3.0  # JARVIS counts as "in the middle of something" this long after its last action
STILL = 0.6  # the mouse has been let go when it hasn't moved for this long
DOUBLE_ESC = 0.6  # two Esc presses within this many seconds stop JARVIS
VK_ESCAPE = 0x1B


class TakenOver(ComputerError):
    """The user has the mouse, so the action didn't run."""

    def __init__(self) -> None:
        super().__init__("Not executed: the user moved the mouse and has taken over. The screen may "
                         "have changed.")


def _esc_down() -> bool:
    import ctypes

    return bool(ctypes.windll.user32.GetAsyncKeyState(VK_ESCAPE) & 0x8000)


class Takeover:
    def __init__(self, on_stop: Callable[[], None] | None = None,
                 position: Callable[[], tuple[int, int]] | None = None,
                 esc_down: Callable[[], bool] | None = None,
                 clock: Callable[[], float] = time.monotonic) -> None:
        self.on_stop = on_stop
        self._position = position or (lambda: tuple(pyautogui.position()))
        self._esc_down = esc_down or (_esc_down if sys.platform == "win32" else (lambda: False))
        self.clock = clock
        self.enabled = True
        self.paused = False
        self._lock = threading.RLock()
        self._acting = False
        self._acted_at = -1e9
        self._moved_at = -1e9
        self._baseline = self._position()
        self._esc_was_down = False
        self._esc_at = -1e9
        self._stop = threading.Event()

    # ---- the watching thread -----------------------------------------------------------------

    def start(self) -> "Takeover":
        threading.Thread(target=self._loop, daemon=True, name="jarvis-takeover").start()
        return self

    def close(self) -> None:
        self._stop.set()

    def _loop(self) -> None:
        while not self._stop.wait(0.02):
            try:
                self.poll()
            except Exception:
                log.exception("Takeover check failed")
                return

    def poll(self) -> None:
        now = self.clock()
        with self._lock:
            if self._acting:  # JARVIS is moving the mouse or pressing keys itself
                self._esc_was_down = False
                return
            pos = self._position()
            if math.dist(pos, self._baseline) > TOLERANCE:
                self._baseline, self._moved_at = pos, now
                if self.enabled and now - self._acted_at < RECENT:
                    self.paused = True
            down = self._esc_down()
            pressed, self._esc_was_down = down and not self._esc_was_down, down
            stop = pressed and now - self._esc_at < DOUBLE_ESC
            if pressed:
                self._esc_at = -1e9 if stop else now
        if stop and self.on_stop:
            self.on_stop()

    # ---- around JARVIS's own actions ---------------------------------------------------------

    @contextmanager
    def acting(self):
        """Wrap one mouse or keyboard action. Raises TakenOver instead if you have the mouse."""
        self.poll()
        with self._lock:
            if self.enabled and (self.paused or self.clock() - self._moved_at < STILL):
                self.paused = True
                raise TakenOver()
            self._acting = True
        try:
            yield
        finally:
            with self._lock:
                self._baseline = self._position()
                self._acting = False
                self._acted_at = self.clock()

    def reset(self) -> None:
        """You told JARVIS to go on (or answered a pop-up, which takes the mouse too)."""
        with self._lock:
            self.paused = False
            self._moved_at = -1e9
            self._baseline = self._position()

    def wait_until_free(self, stopped: Callable[[], bool], still: float = 1.5, longest: float = 60.0) -> bool:
        """For a typed task: wait until you let go of the mouse, then carry on. False if you're
        still using it after `longest` seconds or pressed Stop."""
        start = self.clock()
        while not stopped():
            self.poll()
            now = self.clock()
            if now - max(self._moved_at, start) >= still:
                self.reset()
                return True
            if now - start > longest:
                return False
            time.sleep(0.05)
        return False
