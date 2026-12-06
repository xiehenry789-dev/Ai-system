# JARVIS — personal computer assistant

JARVIS runs on your own computer. It takes screenshots, sends them to Claude, and carries out
the clicks, typing, key presses and scrolling Claude asks for. You talk to it in a terminal.

## What keeps you in control

- **Confirmation for consequential actions.** Before it sends, posts, pays, deletes, submits, installs,
  shares personal information or changes security, privacy or account settings, JARVIS stops and shows
  you the exact action. Only `y` or `yes` approves. Anything else you type is a denial, passed on to JARVIS as a note.
- **Step-by-step mode.** `--step` asks you before *every* click, key press and typed text.
- **Emergency stop.** Push the mouse hard into any corner of the screen, or press Ctrl+C. Nothing
  more runs until you give a new request.
- **Screen content is treated as data.** Instructions on web pages, in emails or pop-ups do not
  override your request. Unexpected dialogs are reported to you, not clicked through.
- After 60 model requests on one task it pauses. Change this with `--max-steps`.

## Install on Windows (desktop app)

1. Download this repository (or `git clone` it).
2. In the `jarvis` folder, double-click **`Install JARVIS.bat`**. It installs Python if needed,
   sets up JARVIS's own environment, and puts a **JARVIS** icon on your desktop and in the Start menu.
3. Open JARVIS from that icon. The first time, it asks for your Anthropic API key
   (console.anthropic.com → API Keys) and saves it in Windows Credential Manager.
   Settings → Forget API key removes it.

In the app: type a request and press Enter (Shift+Enter for a new line). **Stop** halts JARVIS
between steps. "Ask before every action" is on by default. Untick it once you trust it.
"Hide while working" minimizes the window so it doesn't cover what JARVIS needs to see.
Logs are in `%APPDATA%\JARVIS\jarvis.log`.

## Set up by hand (any system, terminal version)

Needs Python 3.10 or later.

```bash
cd jarvis
python3 -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt
```

Sign in to the Claude API with `ant auth login`, or set `ANTHROPIC_API_KEY` (from the Claude Console). Use of the API is billed to that account.

**Permissions by system:**
- **macOS:** give your terminal app *Screen Recording* and *Accessibility* permission
  (System Settings → Privacy & Security), then restart the terminal.
- **Linux:** an X11 session is needed, plus `sudo apt-get install python3-tk python3-dev`.
  Wayland sessions block screen control. Log in with an "Xorg" session instead.
- **Windows:** nothing extra.

## Run

```bash
python -m jarvis
```

Or with a first request and options:

```bash
python -m jarvis --effort high "Find the PDF named 'lease' in Downloads and summarize it"
```

In the conversation: `/new` starts fresh, `/quit` exits.

| Option | Meaning |
|---|---|
| `--effort low\|medium\|high\|xhigh\|max` | How hard JARVIS thinks. `medium` is the default. Use `high` for long multi-app tasks. |
| `--step` | Approve every individual action. |
| `--max-steps N` | Model requests per task before pausing (default 60). |

## How it works

- `jarvis/prompt.py`: the JARVIS rules (confirmation list, unexpected screens, exactness, reporting).
- `jarvis/agent.py`: the agent loop on Claude Opus 5.5 with the computer-use toolset, plus a
  `confirm_with_user` tool that asks you in the terminal. Old screenshots are cleared server-side
  when the conversation gets long.
- `jarvis/gui.py`: the desktop app window.
- `jarvis/computer.py`: screenshots (resized to fit the model's image limits) and mouse/keyboard
  control via `pyautogui`. Coordinates are scaled between screenshot and screen, which also
  handles Retina/HiDPI displays.

## Known limits

- Only the main display is used.
- Typing uses `pyautogui`, which cannot type non-ASCII characters (accents, emoji). JARVIS will
  need to paste those in some other way, or you can type them yourself.
- Computer use runs with your account's access. Anthropic recommends a separate user account or
  virtual machine for unattended use. Don't leave JARVIS running tasks while you're away.
