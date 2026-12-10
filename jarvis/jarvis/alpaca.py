"""Alpaca PAPER trading: setting up the account with the user, keeping the paper API keys in
Windows Credential Manager, and checking or trading the paper (fake-money) portfolio.

Safety, enforced here in code rather than left to the AI:
- Only Alpaca's paper API is ever called (PAPER_URL). There is no setting for the live API.
- Only paper key IDs (they start with "PK") are accepted; a live key is refused.
- The keys and the Alpaca password never go back to the AI: tools return only a masked hint.
  The password is made and typed on this computer, and the keys are read from the clipboard
  after Alpaca's own copy buttons put them there, then the clipboard is cleared.
- Each paper order or cancel is shown to the user for a yes first.
- The two steps that must be the user's own, ticking the agreement box and typing an email or
  phone code, are handed to the user (hand_over), and JARVIS waits until they say they're done.
"""

from __future__ import annotations

import json
import logging
import re
import secrets
import string
import sys
import urllib.error
import urllib.parse
import urllib.request
from typing import Callable

log = logging.getLogger("jarvis")

PAPER_URL = "https://paper-api.alpaca.markets"
SIGNUP_URL = "https://app.alpaca.markets/signup"
KEYRING_SERVICE = "JARVIS"
KEY_ID_USER = "alpaca-paper-key-id"
SECRET_USER = "alpaca-paper-secret"
PASSWORD_USER = "alpaca-login-password"
EMAIL_USER = "alpaca-email"

KEY_ID_RE = re.compile(r"PK[A-Z0-9]{10,40}")
SECRET_RE = re.compile(r"[A-Za-z0-9]{20,80}")
SYMBOL_RE = re.compile(r"[A-Z][A-Z0-9.\-/]{0,14}")
HAND_OVER_REASONS = {
    "agreement": "Please read the agreement and tick the box yourself. It's a legal agreement in your "
                 "name, so I won't tick it for you.",
    "verification_code": "Please type the verification code Alpaca sent you (email or phone) into the "
                         "page yourself.",
    "form_question": "This question is about you (identity, money or legal), so please answer it "
                     "on the page yourself.",
}

DESCRIPTION = (
    "Alpaca PAPER trading (fake money only). Load the 'alpaca' skill before using it. Actions: "
    "'status' (are paper keys saved, which email), 'hand_over' (give the user the screen for a step "
    "that must be theirs: reason 'agreement' for the terms/agreement checkbox, 'verification_code' "
    "for an email or phone code, 'form_question' for an identity, financial or legal question; "
    "waits until they're done), 'type_password' (click the password field first; types JARVIS's "
    "saved Alpaca password there without showing it to you, making a strong one the first time), "
    "'save_key' (after clicking Alpaca's copy button for the key ID or the secret: field 'key_id' "
    "or 'secret'; reads it from the clipboard, saves it in Windows Credential Manager, clears the "
    "clipboard, never shows it to you), 'check' (tests the saved keys against the paper API), "
    "'account', 'positions', 'orders' (open orders), 'place_order' (symbol, side buy/sell, qty or "
    "notional dollars, type market/limit, limit_price; the user approves each one), "
    "'cancel_order' (order_id, or 'all'; the user approves)."
)
SCHEMA = {
    "type": "object",
    "properties": {
        "action": {"type": "string", "enum": ["status", "hand_over", "type_password", "save_key", "check",
                                              "account", "positions", "orders", "place_order",
                                              "cancel_order"]},
        "reason": {"type": "string", "enum": list(HAND_OVER_REASONS),
                   "description": "hand_over: which step the user takes."},
        "instructions": {"type": "string",
                         "description": "hand_over: one short line on what the user should do on the page."},
        "field": {"type": "string", "enum": ["key_id", "secret"], "description": "save_key: which one was copied."},
        "email": {"type": "string", "description": "status/check: the email the user signed up with, to remember."},
        "symbol": {"type": "string"},
        "side": {"type": "string", "enum": ["buy", "sell"]},
        "qty": {"type": "number", "description": "Number of shares."},
        "notional": {"type": "number", "description": "Dollar amount instead of qty (market orders only)."},
        "type": {"type": "string", "enum": ["market", "limit"]},
        "limit_price": {"type": "number"},
        "order_id": {"type": "string", "description": "cancel_order: an order id, or 'all'."},
    },
    "required": ["action"],
}


class AlpacaError(Exception):
    pass


# ---- the credential store ------------------------------------------------------------------

def _get(user: str) -> str | None:
    try:
        import keyring

        return keyring.get_password(KEYRING_SERVICE, user)
    except Exception:
        log.exception("Could not read %s from Credential Manager", user)
        return None


def _set(user: str, value: str) -> None:
    import keyring

    keyring.set_password(KEYRING_SERVICE, user, value)


def _delete(user: str) -> None:
    try:
        import keyring

        keyring.delete_password(KEYRING_SERVICE, user)
    except Exception:
        pass


def saved_keys() -> tuple[str, str] | None:
    key_id, secret = _get(KEY_ID_USER), _get(SECRET_USER)
    return (key_id, secret) if key_id and secret else None


def saved_password() -> str | None:
    return _get(PASSWORD_USER)


def forget_all() -> None:
    for user in (KEY_ID_USER, SECRET_USER, PASSWORD_USER, EMAIL_USER):
        _delete(user)


def mask(value: str) -> str:
    return f"…{value[-4:]}" if value and len(value) > 8 else "…"


def make_password(length: int = 20) -> str:
    """Strong, and only characters pyautogui can type on any keyboard layout's US mapping."""
    symbols = "!@#%*-_+?"
    alphabet = string.ascii_letters + string.digits + symbols
    while True:
        pw = "".join(secrets.choice(alphabet) for _ in range(length))
        if (any(c.islower() for c in pw) and any(c.isupper() for c in pw)
                and any(c.isdigit() for c in pw) and any(c in symbols for c in pw)):
            return pw


# ---- the clipboard (Windows; falls back to Tk elsewhere) -----------------------------------

def read_clipboard() -> str:
    if sys.platform == "win32":
        import ctypes
        from ctypes import wintypes

        user32, kernel32 = ctypes.windll.user32, ctypes.windll.kernel32
        user32.GetClipboardData.restype = wintypes.HANDLE
        kernel32.GlobalLock.restype = ctypes.c_void_p
        kernel32.GlobalLock.argtypes = [wintypes.HGLOBAL]
        kernel32.GlobalUnlock.argtypes = [wintypes.HGLOBAL]
        if not user32.OpenClipboard(None):
            raise AlpacaError("the clipboard is busy; try again")
        try:
            handle = user32.GetClipboardData(13)  # CF_UNICODETEXT
            if not handle:
                return ""
            ptr = kernel32.GlobalLock(handle)
            try:
                return ctypes.wstring_at(ptr) if ptr else ""
            finally:
                kernel32.GlobalUnlock(handle)
        finally:
            user32.CloseClipboard()
    import tkinter

    root = tkinter.Tk()
    root.withdraw()
    try:
        return root.clipboard_get()
    except tkinter.TclError:
        return ""
    finally:
        root.destroy()


def clear_clipboard() -> None:
    try:
        if sys.platform == "win32":
            import ctypes

            if ctypes.windll.user32.OpenClipboard(None):
                ctypes.windll.user32.EmptyClipboard()
                ctypes.windll.user32.CloseClipboard()
    except Exception:
        log.exception("Could not clear the clipboard")


# ---- the paper API -------------------------------------------------------------------------

class _NoRedirect(urllib.request.HTTPRedirectHandler):
    """Never follow a redirect: the keys must only ever go to the paper API's own address."""

    def redirect_request(self, *args, **kwargs):
        return None


_opener = urllib.request.build_opener(_NoRedirect)


def api(method: str, path: str, keys: tuple[str, str], body: dict | None = None,
        params: dict | None = None) -> object:
    if not path.startswith("/v2/"):
        raise AlpacaError("bad path")
    url = PAPER_URL + path + ("?" + urllib.parse.urlencode(params) if params else "")
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "APCA-API-KEY-ID": keys[0], "APCA-API-SECRET-KEY": keys[1],
        "Accept": "application/json", **({"Content-Type": "application/json"} if data else {}),
    })
    try:
        with _opener.open(req, timeout=20) as resp:
            text = resp.read().decode("utf-8", "replace")
            return json.loads(text) if text.strip() else {}
    except urllib.error.HTTPError as err:
        try:
            message = json.loads(err.read().decode("utf-8", "replace")).get("message", "")
        except Exception:
            message = ""
        if err.code in (401, 403):
            raise AlpacaError("Alpaca's paper API rejected the saved keys (they may have been "
                              "regenerated). Make new paper keys and save them again.") from None
        raise AlpacaError(f"Alpaca said {err.code}: {message or err.reason}") from None
    except urllib.error.URLError as err:
        raise AlpacaError(f"couldn't reach Alpaca's paper API: {err.reason}") from None


def _money(value) -> str:
    try:
        return f"${float(value):,.2f}"
    except (TypeError, ValueError):
        return str(value)


def _account_text(acct: dict) -> str:
    return (f"Paper account {acct.get('account_number', '?')} ({acct.get('status', '?')}): "
            f"equity {_money(acct.get('equity'))}, cash {_money(acct.get('cash'))}, "
            f"buying power {_money(acct.get('buying_power'))}. This is fake money.")


def _positions_text(rows: list) -> str:
    if not rows:
        return "No paper positions."
    lines = [f"- {p.get('symbol')}: {p.get('qty')} shares, worth {_money(p.get('market_value'))}, "
             f"profit/loss {_money(p.get('unrealized_pl'))}" for p in rows]
    return "Paper positions:\n" + "\n".join(lines)


def _orders_text(rows: list) -> str:
    if not rows:
        return "No open paper orders."
    lines = [f"- {o.get('side')} {o.get('qty') or _money(o.get('notional'))} {o.get('symbol')} "
             f"({o.get('type')}{' @ ' + _money(o.get('limit_price')) if o.get('limit_price') else ''}), "
             f"{o.get('status')}, id {o.get('id')}" for o in rows]
    return "Open paper orders:\n" + "\n".join(lines)


# ---- the tool ------------------------------------------------------------------------------

def run(args: dict, confirm: Callable[[str, str], tuple[bool, str]],
        hand_over: Callable[[str, str], tuple[bool, str]] | None = None,
        type_text: Callable[[str], None] | None = None) -> str:
    action = str(args.get("action", "")).strip()
    try:
        if action == "status":
            return _status(args)
        if action == "hand_over":
            return _hand_over(args, confirm, hand_over)
        if action == "type_password":
            return _type_password(type_text)
        if action == "save_key":
            return _save_key(str(args.get("field", "")))
        keys = saved_keys()
        if not keys:
            return ("No paper keys are saved yet. Generate them on Alpaca's paper dashboard and save "
                    "each with save_key.")
        if action == "check":
            _remember_email(args)
            return "The saved keys work. " + _account_text(api("GET", "/v2/account", keys))
        if action == "account":
            return _account_text(api("GET", "/v2/account", keys))
        if action == "positions":
            return _positions_text(api("GET", "/v2/positions", keys))
        if action == "orders":
            return _orders_text(api("GET", "/v2/orders", keys, params={"status": "open"}))
        if action == "place_order":
            return _place_order(args, keys, confirm)
        if action == "cancel_order":
            return _cancel(args, keys, confirm)
        return f"Error: unknown action {action!r}."
    except AlpacaError as err:
        return f"Error: {err}"


def _remember_email(args: dict) -> None:
    email = str(args.get("email") or "").strip()
    if email and re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
        try:
            _set(EMAIL_USER, email)
        except Exception:
            log.exception("Could not save the Alpaca email")


def saved_email() -> str | None:
    return _get(EMAIL_USER)


def _status(args: dict) -> str:
    _remember_email(args)
    keys = saved_keys()
    email = saved_email()
    parts = [f"Paper keys saved (key ID {mask(keys[0])})." if keys else "No paper keys saved yet."]
    parts.append("A JARVIS-made Alpaca password is saved." if saved_password()
                 else "No Alpaca password saved by JARVIS.")
    if email:
        parts.append(f"Alpaca email: {email}.")
    parts.append(f"Signup page: {SIGNUP_URL}")
    return " ".join(parts)


def _hand_over(args: dict, confirm, hand_over) -> str:
    reason = str(args.get("reason", ""))
    if reason not in HAND_OVER_REASONS:
        return f"Error: reason must be one of {', '.join(HAND_OVER_REASONS)}."
    text = HAND_OVER_REASONS[reason]
    extra = str(args.get("instructions") or "").strip()[:300]
    ask = hand_over or (lambda t, d: confirm("Your turn: " + t, d + "\n\nSay yes when you're done."))
    done, note = ask(text, extra)
    if done:
        return ("The user says they've done it. Take a screenshot and check the page before going on."
                + (f" User note: {note}" if note else ""))
    return "The user stopped here. Don't carry on with the signup; ask them what they'd like to do." + (
        f" User note: {note}" if note else "")


def _type_password(type_text) -> str:
    if type_text is None:
        return "Error: typing isn't available here."
    pw = saved_password()
    made = False
    if not pw:
        pw = make_password()
        _set(PASSWORD_USER, pw)
        made = True
    type_text(pw)
    return ("Typed " + ("a new strong password, made and saved on this computer,"
                        if made else "the saved Alpaca password") +
            " into the field that had focus. You can't see it, and that's on purpose. If there's a "
            "'confirm password' field, click it and use type_password again. The user can see the "
            "password under Settings → Alpaca paper trading.")


def _save_key(field: str) -> str:
    if field not in ("key_id", "secret"):
        return "Error: field must be 'key_id' or 'secret'."
    value = read_clipboard().strip()
    if not value:
        return "Error: the clipboard is empty. Click Alpaca's copy button next to it first."
    if field == "key_id":
        if value.startswith("AK"):
            clear_clipboard()
            return ("Error: that's a LIVE (real-money) key, which JARVIS never uses. Switch to the "
                    "Paper account in Alpaca's dashboard and generate paper keys there.")
        if not KEY_ID_RE.fullmatch(value):
            return ("Error: the clipboard doesn't hold a paper key ID (it should start with PK). "
                    "Click the copy button next to the key ID, then try again.")
        _set(KEY_ID_USER, value)
    else:
        if not SECRET_RE.fullmatch(value) or KEY_ID_RE.fullmatch(value):
            return ("Error: the clipboard doesn't hold the secret. Click the copy button next to the "
                    "secret, then try again.")
        _set(SECRET_USER, value)
    clear_clipboard()
    name = "key ID" if field == "key_id" else "secret"
    nxt = " Now save the other one." if not saved_keys() else " Both are saved: run check next."
    return f"Saved the paper {name} ({mask(value)}) in Windows Credential Manager and cleared the clipboard.{nxt}"


def _num(value) -> float | None:
    try:
        n = float(value)
    except (TypeError, ValueError):
        return None
    return n if n > 0 else None


def _place_order(args: dict, keys: tuple[str, str], confirm) -> str:
    symbol = str(args.get("symbol", "")).strip().upper()
    side = str(args.get("side", "")).strip().lower()
    kind = str(args.get("type") or "market").strip().lower()
    qty, notional, limit = _num(args.get("qty")), _num(args.get("notional")), _num(args.get("limit_price"))
    if not SYMBOL_RE.fullmatch(symbol):
        return "Error: give a stock symbol, e.g. AAPL."
    if side not in ("buy", "sell"):
        return "Error: side must be buy or sell."
    if kind not in ("market", "limit"):
        return "Error: type must be market or limit."
    if (qty is None) == (notional is None):
        return "Error: give either qty (shares) or notional (dollars), not both."
    if notional is not None and kind != "market":
        return "Error: a dollar amount (notional) only works with a market order."
    if kind == "limit" and limit is None:
        return "Error: a limit order needs limit_price."
    body: dict = {"symbol": symbol, "side": side, "type": kind, "time_in_force": "day"}
    amount = (f"{qty:g} share{'' if qty == 1 else 's'} of") if qty is not None else f"{_money(notional)} of"
    if qty is not None:
        body["qty"] = f"{qty:g}"
    else:
        body["notional"] = f"{notional:.2f}"
    price = "at the market price" if kind == "market" else f"at {_money(limit)} or better"
    if limit is not None and kind == "limit":
        body["limit_price"] = f"{limit:g}"
    what = f"PAPER order (fake money): {side} {amount} {symbol} {price}, good for today"
    ok, note = confirm(f"Place a {what}", "Alpaca paper account. No real money is used.")
    if not ok:
        return "The user said no, so the paper order wasn't placed." + (f" User note: {note}" if note else "")
    order = api("POST", "/v2/orders", keys, body=body)
    return (f"Placed the {what}. Alpaca says it's {order.get('status', '?')} (order id {order.get('id', '?')}). "
            + ("Market orders fill only while the US market is open." if kind == "market" else ""))


def _cancel(args: dict, keys: tuple[str, str], confirm) -> str:
    order_id = str(args.get("order_id", "")).strip()
    if order_id == "all":
        ok, note = confirm("Cancel ALL open PAPER orders", "Alpaca paper account (fake money).")
        if not ok:
            return "The user said no." + (f" User note: {note}" if note else "")
        api("DELETE", "/v2/orders", keys)
        return "Asked Alpaca to cancel all open paper orders."
    if not re.fullmatch(r"[0-9a-fA-F-]{8,64}", order_id):
        return "Error: give an order id from 'orders', or 'all'."
    ok, note = confirm(f"Cancel PAPER order {order_id}", "Alpaca paper account (fake money).")
    if not ok:
        return "The user said no." + (f" User note: {note}" if note else "")
    api("DELETE", f"/v2/orders/{order_id}", keys)
    return f"Asked Alpaca to cancel paper order {order_id}."
