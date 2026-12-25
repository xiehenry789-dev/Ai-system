"""A second check on clicks that can't be undone, made by the app and not by the AI.

The AI is told to ask before it sends, buys or deletes. This doesn't rely on that: just before a
click, JARVIS reads the name of the button under the mouse from Windows itself (UI Automation, what
screen readers use). If it says Send, Pay, Delete and so on, you get the pop-up, unless you have
just approved that step.

It can't see everything: a button with only an icon and no name, or an app that hides its buttons
from Windows, gets no second check.
"""

from __future__ import annotations

import logging
import re
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from typing import Callable

from .computer import ComputerError

log = logging.getLogger("jarvis")

RISKY = re.compile(
    r"^\W*(send|post|publish|tweet|reply|share|forward|pay|buy|purchase|order now|place (your )?order|"
    r"checkout|check out|book|reserve|donate|transfer|subscribe|delete|remove|erase|empty|discard|"
    r"uninstall|install|submit|sign up|create (an |my )?account|register|accept|agree|i agree|"
    r"confirm|authorize|allow|grant)\b", re.I)
MESSAGE_BOX = re.compile(r"\b(message|reply|comment|chat|tweet|e-?mail|what's happening|what's on your mind)\b", re.I)
CLICKABLE = {"ButtonControl", "MenuItemControl", "HyperlinkControl", "SplitButtonControl", "ListItemControl"}
MAX_NAME = 40  # longer names are article titles and messages, not buttons
APPROVAL_LASTS = 60.0
LOOKUP_TIMEOUT = 0.6


class Declined(ComputerError):
    """The user said no in the pop-up."""


def is_risky(name: str | None, kind: str = "ButtonControl") -> bool:
    name = " ".join((name or "").split())
    return bool(name) and len(name) <= MAX_NAME and kind in CLICKABLE and bool(RISKY.match(name))


class _Lookup:
    """Reads control names on its own thread, and gives up quickly when an app doesn't answer."""

    def __init__(self) -> None:
        self.pool: ThreadPoolExecutor | None = None
        self.auto = None
        if sys.platform == "win32":
            self.pool = ThreadPoolExecutor(1, thread_name_prefix="jarvis-names", initializer=self._init)

    def _init(self) -> None:
        try:
            import uiautomation

            self._com = uiautomation.UIAutomationInitializerInThread()
            self.auto = uiautomation
        except Exception:
            log.exception("Button names can't be read on this computer")

    def _read(self, x: int | None, y: int | None) -> tuple[str, str] | None:
        if not self.auto:
            return None
        control = self.auto.GetFocusedControl() if x is None else self.auto.ControlFromPoint(x, y)
        # The mouse is often over the text or picture inside a button: look at what holds it too.
        for _ in range(3):
            if control is None:
                return None
            if x is None or control.ControlTypeName in CLICKABLE:
                return control.Name, control.ControlTypeName
            control = control.GetParentControl()
        return None

    def __call__(self, x: int | None = None, y: int | None = None) -> tuple[str, str] | None:
        if not self.pool:
            return None
        try:
            return self.pool.submit(self._read, x, y).result(timeout=LOOKUP_TIMEOUT)
        except Exception as err:
            log.info("No control name: %r", err)
            return None


class Guard:
    def __init__(self, confirm: Callable[[str, str], tuple[bool, str]], lookup=None,
                 clock: Callable[[], float] = time.monotonic) -> None:
        self.confirm = confirm
        self.lookup = lookup or _Lookup()
        self.clock = clock
        self._approved_at = -1e9
        self._batch = False  # you approved a whole group of steps

    def approved(self) -> None:
        """You approved a step in the pop-up: the next click or Enter is that step."""
        self._approved_at = self.clock()

    def _spend(self) -> bool:
        """Whether this click is already approved. One approval covers one click, whatever it hits."""
        fresh = self.clock() - self._approved_at < APPROVAL_LASTS
        self._approved_at = -1e9
        return fresh or self._batch

    def _ask(self, action: str, details: str) -> None:
        ok, note = self.confirm(action, details)
        if not ok:
            raise Declined("The user declined this. Don't try it again another way; ask them what to do."
                           + (f" Their note: {note}" if note else ""))

    @contextmanager
    def group(self, commits: bool, purpose: str, details: str):
        """Around a group of steps. When the AI itself says they can't be undone, they need your yes
        first, and that yes covers this group only."""
        if commits:
            if not self._spend():
                self._ask(purpose, details)
            self._batch = True
        try:
            yield
        finally:
            self._batch = False

    def before_click(self, x: int, y: int) -> None:
        approved = self._spend()
        found = None if approved else self.lookup(x, y)
        if found and is_risky(*found):
            self._ask(f'Click "{" ".join(found[0].split())}"', "JARVIS stopped itself before this button.")

    def before_key(self, keys: list[str]) -> None:
        """Enter sends a message in most chat boxes; Delete in a file list deletes the file."""
        if ("enter" not in keys or "shift" in keys) and "delete" not in keys:
            return
        if self._spend():
            return
        if "enter" in keys:
            found = self.lookup()
            if found and found[1] in ("EditControl", "DocumentControl") and MESSAGE_BOX.search(found[0] or ""):
                self._ask(f'Press Enter in "{found[0][:60]}"', "In a message box, Enter usually sends it.")
        else:
            found = self.lookup()
            if found and found[1] in ("ListItemControl", "TreeItemControl", "DataItemControl"):
                self._ask(f'Press Delete on "{found[0][:60]}"', "This may delete the selected item.")
