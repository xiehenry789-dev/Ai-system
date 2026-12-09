"""The AI services JARVIS can use, the saved choice between them, and their API keys.

- Claude (Anthropic): the most capable, and paid.
- Google Gemini: has a free tier. Get a key at aistudio.google.com/apikey, no card needed.
- Ollama: a free model running on this computer. Private, but needs a strong graphics card.
"""

from __future__ import annotations

import json
import logging
import os
from dataclasses import dataclass
from pathlib import Path

log = logging.getLogger("jarvis")

APP_NAME = "JARVIS"
KEYRING_SERVICE = "JARVIS"


@dataclass(frozen=True)
class Provider:
    id: str
    name: str  # shown in the app
    kind: str  # "anthropic" or "openai" (an OpenAI-compatible chat API)
    model: str  # default model; the user can change it
    blurb: str  # one or two sentences for the chooser
    base_url: str | None = None
    key_user: str | None = None  # name the key is saved under in Credential Manager; None = no key
    key_env: str | None = None  # environment variable that can hold the key instead
    key_help: str = ""
    # Screenshot size sent to the model. Smaller images use less of a free quota.
    max_edge: int = 2576
    image_format: str = "PNG"
    # Other models to switch to when the chosen one is busy or out of free quota. On Google's
    # free tier each model has its own limits, so switching keeps a task going.
    fallback_models: tuple[str, ...] = ()
    min_gap: float = 0.0  # shortest time between two requests to one model, in seconds
    rpm: int = 0  # most requests to one model per minute (0: no limit), to stay under free limits
    suggested_models: tuple[str, ...] = ()  # offered in the model list; any name can be typed
    fastest_first: bool = False  # try the model that has been answering quickest first
    # The most capable models, tried first for demanding tasks (writing, code, analysis, several
    # steps). Simple tasks keep the quickest model.
    strong_models: tuple[str, ...] = ()

    @property
    def model_choices(self) -> list[str]:
        return list(dict.fromkeys((self.model, *self.suggested_models, *self.strong_models,
                                   *self.fallback_models)))

    @property
    def needs_key(self) -> bool:
        return self.key_user is not None


PROVIDERS: dict[str, Provider] = {
    "claude": Provider(
        id="claude",
        name="Claude (Anthropic) – paid",
        kind="anthropic",
        model="claude-fable-5-2",
        blurb=("The most capable choice. Needs an Anthropic API key with credit on it. Fable 5.2 is "
               "the strongest; Opus 5.5 costs half as much; Sonnet 5.5 and Haiku 5.5 are cheaper "
               "still and fine for simple tasks."),
        suggested_models=("claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"),
        key_user="anthropic-api-key",
        key_env="ANTHROPIC_API_KEY",
        key_help=("Paste your Anthropic API key (from console.anthropic.com → API Keys).\n"
                  "JARVIS then uses Claude Fable 5.2."),
    ),
    "gemini": Provider(
        id="gemini",
        name="Google Gemini – free tier",
        kind="openai",
        model="gemini-3.8-flash",
        base_url="https://generativelanguage.googleapis.com/v1beta/openai/",
        blurb=("Free key from aistudio.google.com/apikey, no card needed. Daily limits apply, and on "
               "the free tier Google may use and review what you send, including screenshots."),
        key_user="gemini-api-key",
        key_env="GEMINI_API_KEY",
        key_help=("Paste your free Google Gemini API key.\n"
                  "Get one at aistudio.google.com/apikey → Create API key (no card needed).\n"
                  "Pasting an Anthropic key here instead switches JARVIS to Claude."),
        max_edge=1280,
        image_format="JPEG",
        fallback_models=("gemini-3.6-flash", "gemini-3.5-flash", "gemini-3.5-flash-lite",
                         "gemini-3.1-flash-lite"),
        min_gap=1.0,
        rpm=10,
        fastest_first=True,
        strong_models=("gemini-4-hydrogen",),
    ),
    "ollama": Provider(
        id="ollama",
        name="Ollama on this computer – free, private",
        kind="openai",
        model="qwen3-vl:8b",
        base_url="http://localhost:11434/v1/",
        blurb=("Runs a model on your own PC: nothing leaves your computer. Install Ollama from "
               "ollama.com, then run `ollama pull qwen3-vl:8b`. Needs a strong graphics card."),
        max_edge=1280,
        image_format="JPEG",
    ),
}
DEFAULT_PROVIDER = "claude"


# ---- saved settings (%APPDATA%\JARVIS\settings.json) ---------------------------------------

def app_dir() -> Path:
    base = os.environ.get("APPDATA") or os.path.join(Path.home(), ".config")
    path = Path(base) / APP_NAME
    path.mkdir(parents=True, exist_ok=True)
    return path


def settings_path() -> Path:
    return app_dir() / "settings.json"


def load_settings() -> dict:
    try:
        data = json.loads(settings_path().read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except FileNotFoundError:
        return {}
    except Exception:
        log.exception("Could not read settings.json")
        return {}


def save_settings(data: dict) -> None:
    settings_path().write_text(json.dumps(data, indent=2), encoding="utf-8")


def model_for(provider: Provider, settings: dict) -> str:
    return (settings.get("models") or {}).get(provider.id) or provider.model


def provider_for_key(key: str) -> Provider | None:
    """Which service a pasted key belongs to, from its prefix; None if it can't be told."""
    key = key.strip()
    if key.startswith("sk-ant-"):
        return PROVIDERS["claude"]
    if key.startswith("AIza"):
        return PROVIDERS["gemini"]
    return None


# ---- API keys in the system credential store (Windows Credential Manager) ------------------

def load_key(provider: Provider) -> str | None:
    if not provider.needs_key:
        return None
    if provider.key_env and os.environ.get(provider.key_env):
        return os.environ[provider.key_env]
    try:
        import keyring

        return keyring.get_password(KEYRING_SERVICE, provider.key_user)
    except Exception:
        log.exception("Could not read the saved API key")
        return None


def save_key(provider: Provider, key: str) -> None:
    import keyring

    keyring.set_password(KEYRING_SERVICE, provider.key_user, key)


def forget_key(provider: Provider) -> None:
    if not provider.needs_key:
        return
    try:
        import keyring

        keyring.delete_password(KEYRING_SERVICE, provider.key_user)
    except Exception:
        pass


# ---- building the agent --------------------------------------------------------------------

def make_client(provider: Provider, key: str | None):
    if provider.kind == "anthropic":
        import anthropic

        return anthropic.Anthropic(api_key=key)
    import openai

    # The agent retries itself and says so in the chat, so the app never looks frozen. A local
    # model can be slow to load the first time, so Ollama gets longer.
    timeout = 300.0 if provider.id == "ollama" else 60.0
    return openai.OpenAI(api_key=key or "not-needed", base_url=provider.base_url,
                         max_retries=0, timeout=timeout)


def make_agent(provider: Provider, key: str | None, ui, model: str | None = None, **kwargs):
    from .computer import Computer

    client = kwargs.pop("client", None) or make_client(provider, key)
    # Videos, audio (and PDFs on Gemini or Ollama) are watched by Gemini's own API: use the Gemini
    # key when one is saved, whichever service runs JARVIS.
    if "media_key" not in kwargs:
        kwargs["media_key"] = key if provider.id == "gemini" else load_key(PROVIDERS["gemini"])
    if provider.kind == "anthropic":
        from .agent import Jarvis

        return Jarvis(ui=ui, client=client, model=model or provider.model, **kwargs)
    from .free_agent import OpenAIJarvis

    computer = kwargs.pop("computer", None) or Computer(
        max_edge=provider.max_edge, max_tokens=10**9, image_format=provider.image_format)
    from .free_agent import ModelStats

    stats = kwargs.pop("stats", None) or ModelStats(app_dir() / f"model_stats_{provider.id}.json")
    return OpenAIJarvis(ui=ui, client=client, model=model or provider.model, provider=provider,
                        computer=computer, stats=stats, **kwargs)


def friendly_error(err: Exception, provider: Provider) -> str | None:
    """A plain-English message for an API error from either service, or None if it isn't one."""
    try:
        import anthropic
    except ImportError:  # pragma: no cover
        anthropic = None
    try:
        import openai
    except ImportError:  # pragma: no cover
        openai = None

    free = provider.id == "gemini"
    for mod in (anthropic, openai):
        if mod is None:
            continue
        if isinstance(err, mod.AuthenticationError) or (
                isinstance(err, mod.APIStatusError) and err.status_code in (400, 403)
                and "api key" in str(err).lower()):
            return "The API key was rejected. Use Settings → Change API key…"
        if isinstance(err, mod.RateLimitError):
            if free:
                return ("Every free Gemini model JARVIS can use is at its limit right now. Try again in a "
                        "few minutes. If it keeps happening, today's free limits are used up: they reset "
                        "at midnight US Pacific time.")
            return "Rate limited by the API. Wait a moment and try again."
        if isinstance(err, mod.NotFoundError) and provider.kind == "openai":
            if provider.id == "ollama":
                return (f"Ollama doesn't have that model yet. Open a terminal and run "
                        f"`ollama pull {provider.model}`, or pick another model in Settings → AI service….")
            return "That model wasn't found. Check the model name in Settings → AI service…."
        if isinstance(err, mod.APIStatusError):
            return f"API error {err.status_code}: {getattr(err, 'message', err)}"
        if isinstance(err, mod.APITimeoutError):
            return f"{provider.name.split(' –')[0]} took too long to answer. Try again in a minute."
        if isinstance(err, mod.APIConnectionError):
            if provider.id == "ollama":
                return "Could not reach Ollama. Make sure the Ollama app is installed and running."
            return "Could not reach the API. Check your internet connection."
    return None
