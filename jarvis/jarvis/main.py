"""Command-line front end for JARVIS."""

from __future__ import annotations

import argparse
import sys

BOLD, DIM, YELLOW, RESET = "\033[1m", "\033[2m", "\033[33m", "\033[0m"

BANNER = f"""{BOLD}JARVIS{RESET} — your computer assistant.
Type a request and press Enter. Commands: /new (fresh conversation), /quit.
{DIM}Emergency stop: slam the mouse into any screen corner, or press Ctrl+C.{RESET}
"""


def say(text: str) -> None:
    sys.stdout.write(text)
    sys.stdout.flush()


def note(text: str) -> None:
    print(f"{DIM}{text}{RESET}")


def confirm(action: str, details: str) -> tuple[bool, str]:
    print(f"\n{YELLOW}{BOLD}Confirmation needed{RESET}")
    print(f"{YELLOW}Action:{RESET}  {action}")
    if details:
        print(f"{YELLOW}Details:{RESET} {details}")
    while True:
        answer = input(f"{YELLOW}Approve? [y/n, or type a note]: {RESET}").strip()
        if answer.lower() in ("y", "yes"):
            return True, ""
        if answer.lower() in ("n", "no", ""):
            return False, ""
        # Free text counts as a denial with a note, never as approval.
        return False, answer


def approve_action(desc: str) -> bool:
    answer = input(f"{YELLOW}Run: {desc}? [y/n]: {RESET}").strip().lower()
    return answer in ("y", "yes")


def main() -> None:
    parser = argparse.ArgumentParser(prog="jarvis", description="A computer assistant that sees your screen.")
    parser.add_argument("--effort", default="medium", choices=["low", "medium", "high", "xhigh", "max"],
                        help="How hard JARVIS thinks (default: medium).")
    parser.add_argument("--step", action="store_true",
                        help="Ask before every click, key press and typed text, not only consequential actions.")
    parser.add_argument("--max-steps", type=int, default=60, help="Model requests per task before pausing.")
    parser.add_argument("--provider", choices=["claude", "gemini", "ollama"],
                        help="Which AI to use: claude (paid), gemini (free tier, needs GEMINI_API_KEY) "
                             "or ollama (free, local). Default: the one chosen in the app, else claude.")
    parser.add_argument("--model", help="Model name for the provider, e.g. gemini-3.8-flash or qwen3-vl:8b.")
    parser.add_argument("task", nargs="*", help="Optional first request, e.g. jarvis 'what is on my screen?'")
    args = parser.parse_args()

    # Imported late so --help works without a display.
    import pyautogui

    from .agent import UI
    from .providers import (DEFAULT_PROVIDER, PROVIDERS, friendly_error, load_key, load_settings,
                            make_agent, model_for)

    settings = load_settings()
    provider = PROVIDERS[args.provider or settings.get("provider") or DEFAULT_PROVIDER]
    key = load_key(provider)
    if provider.needs_key and not key and provider.id != "claude":
        sys.exit(f"No API key for {provider.name}. Set {provider.key_env}, or add one in the JARVIS app.\n"
                 f"{provider.key_help}")

    ui = UI(say=say, note=note, confirm=confirm, approve_action=approve_action if args.step else None)
    try:
        jarvis = make_agent(provider, key, ui, model=args.model or model_for(provider, settings),
                            effort=args.effort, max_steps=args.max_steps)
    except Exception as err:
        sys.exit(f"Could not start: {err}\nSign in with `ant auth login`, or set {provider.key_env or 'an API key'}.")
    note(f"Using {provider.name}.")

    print(BANNER)
    note(f"Screen {jarvis.computer.screen_w}x{jarvis.computer.screen_h}, "
         f"screenshots sent at {jarvis.computer.image_w}x{jarvis.computer.image_h}.")
    pending = " ".join(args.task).strip()

    while True:
        try:
            text = pending or input(f"\n{BOLD}You:{RESET} ").strip()
        except (EOFError, KeyboardInterrupt):
            print()
            return
        pending = ""
        if not text:
            continue
        if text in ("/quit", "/exit"):
            return
        if text == "/new":
            jarvis.messages.clear()
            note("Started a new conversation.")
            continue

        print(f"{BOLD}JARVIS:{RESET} ", end="")
        try:
            jarvis.handle(text)
        except KeyboardInterrupt:
            jarvis.interrupted()
            note("\nStopped. Nothing further will run until you give a new request.")
        except pyautogui.FailSafeException:
            jarvis.interrupted()
            note("\nEmergency stop (mouse in a screen corner). Nothing further will run.")
        except Exception as err:
            jarvis.interrupted()
            message = friendly_error(err, provider)
            if message is None:
                raise
            note("\n" + message)


if __name__ == "__main__":
    main()
