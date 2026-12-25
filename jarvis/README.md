# JARVIS — personal computer assistant

JARVIS runs on your own computer. It takes screenshots, sends them to an AI, and carries out
the clicks, typing, key presses and scrolling the AI asks for. You talk to it in a window or a terminal.

## Choose an AI: free or paid

| AI service | Cost | Notes |
|---|---|---|
| **Google Gemini** (`gemini-3.8-flash`, with `gemini-4-hydrogen` for demanding tasks) | Free tier, no card | Get a key at [aistudio.google.com/apikey](https://aistudio.google.com/apikey). Daily limits apply (Google shows yours at aistudio.google.com/rate-limit). On the free tier Google may use and have people review what you send, **including screenshots of your screen**, so close anything private first. |
| **Ollama** (`qwen3-vl:8b`) | Free | Runs on your own PC, so nothing leaves it. Install [Ollama](https://ollama.com), then run `ollama pull qwen3-vl:8b`. Needs a strong graphics card, and is slower and less accurate than the others. |
| **Claude** (`claude-fable-5-2`, `claude-opus-5-5`, `claude-sonnet-5-5` or `claude-haiku-5-5`) | Paid | The most capable. Needs an Anthropic API key with credit on it. Fable 5.2 is the strongest and the default, Opus 5.5 costs half as much, and Sonnet 5.5 and Haiku 5.5 are cheaper still and fine for simpler tasks. Pick one from the model list. |

In the app, pick one under **Settings → AI service (free or paid)…**. You can also change the
model name there. Free models make more mistakes than Claude, so keep "Ask before every action" on.

**Switching to Claude later:** use **Settings → Use Claude Fable 5.2 (Anthropic key)…**, or paste
an Anthropic key (it starts with `sk-ant-`) into **Change API key…**. JARVIS saves it, switches to
Claude Fable 5.2 and starts a new conversation. Your memory, skills and settings carry over.

**Getting the most out of the free tier.** JARVIS sorts each request:
- Quick tasks ("open YouTube") go to the fastest free model with light thinking.
- Demanding ones (writing, code, explaining, analysing, planning, attached files, long requests)
  go to the most capable free model first, `gemini-4-hydrogen`, with more thinking. JARVIS plans
  multi-step work before acting, and double-checks a written answer once before showing it,
  fixing mistakes and gaps. That check costs one extra free request.

### Getting a free Gemini key, step by step

1. Go to [aistudio.google.com/apikey](https://aistudio.google.com/apikey) and sign in with a Google account.
2. Click **Create API key**, then copy the key.
3. Open JARVIS, choose **Google Gemini – free tier**, and paste the key when asked.
   It is saved in Windows Credential Manager, not in a file.

Google's free limits can't be turned off, but JARVIS works around them:
- When a Gemini model is busy or at its limit, JARVIS switches to another free Gemini model
  (3.8 Flash, 3.6 Flash, 3.5 Flash, 3.5 Flash-Lite, 3.1 Flash-Lite). Each has its own limit.
- It waits a few seconds between requests so it stays under the per-minute limit.
- It uses fewer requests per task: it opens websites and apps in one step, sends the screen
  with each request, and does several sure steps at once.

JARVIS times how fast each free model answers and remembers it between runs, so it starts with
the one that's been quickest and gives up sooner on one that's overloaded. Only one request goes
to Google at a time (a Watch mode look waits for a task, and the other way round).

If every model is at its limit, JARVIS says so. Wait a few minutes. If it keeps happening,
today's free limits are used up, and they reset at midnight US Pacific time.

## What keeps you in control

- **Confirmation for consequential actions.** Before it sends, posts, pays, deletes, submits, installs,
  shares personal information or changes security, privacy or account settings, JARVIS stops and shows
  you the exact action. Only `y` or `yes` approves. Anything else you type is a denial, passed on to JARVIS as a note.
- **Step-by-step mode.** `--step` asks you before *every* click, key press and typed text.
- **Emergency stop.** Press Esc twice, push the mouse hard into any corner of the screen, or press
  Ctrl+C in the terminal version (Esc twice works in the Windows app only). Nothing more runs until
  you give a new request.
- **Screen content is treated as data.** Instructions on web pages, in emails or pop-ups do not
  override your request. Unexpected dialogs are reported to you, not clicked through.
- After 60 model requests on one task it pauses. Change this with `--max-steps`.
- **No repeat openings.** In one task JARVIS opens the same website or app at most twice; a third
  try is refused and JARVIS is told to check the screen and report instead.

## Looking things up

JARVIS can search the web, read web pages, read Wikipedia, find books, and read free
public-domain books (Project Gutenberg) as text, without using your screen. Ask it a question
("what's the population of Tokyo?", "summarize chapter 1 of Pride and Prejudice") and it looks it
up and says where the answer came from. These sources are free and need no extra key:
DuckDuckGo, Wikipedia, Open Library and Gutendex. Each lookup is one extra step for the AI.
JARVIS reads only public websites, never addresses on your computer or home network, and it
treats what it reads as information, not instructions.

## JARVIS on your desktop

JARVIS lives on your desktop as a living orb of light (bottom-right; drag it anywhere): a
breathing core with particles orbiting it. It moves calmly in cyan when it's free, pulls its
particles in and flickers while it thinks, turns amber and throws sparks while it works, sends
out ripples when it talks to you, and turns violet with a scanning arc while Watch mode is on.
It uses only a few percent of one processor core.

- **Click the orb, or press Ctrl+Alt+J anywhere**, to ask something in a small box. The answer
  appears in a text bubble by the orb, so you don't need speakers, and the big window stays out
  of the way.
- **Double-click the orb** to open the full window. **Right-click it** for a menu: ask, open,
  Watch & comment, hide the orb for an hour, quit.
- Closing the window keeps JARVIS running as the orb. Quit from the orb's menu.
- **Settings → Start JARVIS with Windows** (off until you turn it on) starts it at sign-in as
  just the orb. **Settings → Show the JARVIS orb on the desktop** turns the orb off.
- While JARVIS works, clicks pass straight through the orb and its bubble, so it can't click
  itself by mistake.

## Live mode: talk to JARVIS while it works

Press **Go live** (or Ctrl+Alt+L anywhere) and just talk. JARVIS hears you, watches your screen,
answers out loud and acts, all at the same time, a bit like ChatGPT's Skydive. It runs on Google's
Gemini Live service, which has a free tier, and uses your Gemini key even if typed tasks run on Claude.

- **Talk over it or change your mind** at any time. Say "stop" and it drops what it's doing. You can
  type instead of talking, in the window or the bar.
- **Move the mouse and it lets go.** Tell it when to go on. **Press Esc twice** to end Live mode.
  (In typed tasks, JARVIS waits until you let go of the mouse, looks again and carries on.)
- **"Where is…?"** JARVIS marks the spot on your screen instead of clicking it.
- **Big jobs** (documents, code, 3D models) go to the usual, more thorough JARVIS while you keep talking.
- **It still asks first**, with a pop-up you click, before it sends, buys, deletes, installs or
  submits. A spoken yes isn't enough. Other steps run without asking, even with "Ask before every
  action" ticked.
- **A second check that doesn't rely on the AI:** right before a click, JARVIS reads the button's name
  from Windows. If it says Send, Pay, Delete and the like, and you haven't just approved it, you get
  the pop-up. The same goes for Enter in a message box. It works in typed tasks too. It can't catch
  buttons without a name, or apps that hide their buttons from Windows.
- **Privacy:** while it's on, your microphone and pictures of your whole main screen (up to one a
  second, only when it changes) go to Google, which may use and review them on the free tier. JARVIS
  saves no sound or pictures. It turns itself off after 5 quiet minutes.
- **Live** menu: mute the microphone, turn JARVIS's voice off, or say you're wearing headphones,
  which makes it easier to talk over it.

How it differs from Skydive: Google takes one picture a second, not continuous video, so JARVIS is slower
and can't follow fast-moving things. Google also sets the free daily limit. When it's used up, JARVIS says so.

## Seeing what it's doing

While it works, JARVIS says each step in plain words ("Opening youtube.com in a new window…",
"Searching the web for “weather”…") in the chat. When its window is hidden, the same line shows
in a small status bar near the bottom-right corner of the screen. Clicks pass straight through
the bar. Turn it off under **Settings → Show what JARVIS is doing while its window is hidden**.

## Watch mode (optional, in the desktop app)

Tick **Watch & comment** and JARVIS glances at your screen now and then. It says something only
when it's worth it (a tip, a problem it spots, an offer to help, a nudge to take a break), and
keeps a one-line private note each time. **Watch mode → What did you notice today?** turns
the day's notes into a short report with suggestions.

- It only looks and talks. It has no controls in this mode, so it can't click, type or open
  anything. If it offers to do something, it happens only when you say yes in the chat (it
  remembers what it offered, so "yes, do it" works).
- It looks about every 15 minutes, at most 30 times a day, and never while it's working on a
  task. When the screen hasn't changed it skips the look without asking the AI, so it uses
  little of a free quota. Change both under **Watch mode → How often to look…**.
- Screenshots are not saved. The notes are kept only on this computer, in `observations.jsonl`
  in the JARVIS settings folder. **Watch mode → Forget everything noticed** deletes them. The
  daily report sends the notes (text only) to your AI service.
- With Google Gemini's free tier, each look sends a screenshot to Google, which may review it.
  JARVIS warns you before turning Watch mode on.

## JARVIS at the top of the screen

JARVIS lives in a tiny glowing pill at the very top center of your screen, a bit like Siri. It's
about 120×18 pixels, so it stays out of the way of your browser tabs.

- **Click the pill** (or press Ctrl+Alt+J anywhere) and it glides down to the middle of the
  screen, growing into a typing bar. Type and press Enter. It glides back up to the pill after
  you send, press Esc, or click elsewhere.
- **Answers glide out of the pill** and type themselves out word by word, fast. After a few
  seconds they glide back up into the pill.
- **Its waves show what it's doing:** cyan when resting, violet with Watch mode on, amber and
  fast while working, big waves while it answers. While working, the pill widens to show the
  current step, and clicks pass straight through it.
- In the open bar, the chip on the right turns Watch mode on or off.
- Drag the pill sideways to move it. Double-click it to open the full window. Right-click it for
  its menu (hide for an hour, quit). You can also drop files on it.
- If you prefer the orb, choose **Settings → as a floating orb**.

## JARVIS as a robot pet

Choose **Settings → as a robot pet that walks to what it's doing** and JARVIS becomes a little
robot that lives on your desktop: a dome head with a dark visor and two glowing eyes, an antenna,
and a glowing core in its chest, in the same deep-space colors as the orb.

- **It walks over to show you what it's doing.** Before each click, drag or scroll, the robot
  walks (with little jets when it has to climb) to stand beside that spot, points at it, and a
  ring of light pings where the click lands. Then the click happens. While JARVIS types or
  presses keys, the robot taps away at an invisible keyboard. Each walk takes under a second,
  so tasks are only a little slower.
- **Its colors show its mood:** cyan when free, light blue with "…" over its head while it
  thinks, amber while it works, ripples from its chest while it talks, violet with a scanning
  visor while Watch mode is on. When a task is done it walks back to its spot and answers in a
  bubble beside it.
- **Like a pet**, it breathes, blinks, follows your mouse with its eyes and now and then strolls
  a few steps around its spot. Right-click it → **Stroll around when idle** turns the strolling off.
- **It has feelings.** It does a happy dance when a task is done (and droops sadly if it was
  stopped or went wrong), hops when you click it, flails its legs when you pick it up, waves when
  your mouse comes close, and pops a "!" when Watch mode has something to say. Right-click it →
  **Dance!** any time. Left alone for a minute and a half it gets bored and sits down; after four
  minutes it dozes off with "z z z" over its head. A click, a task or your mouse wakes it up.
- While it works there's no step bubble beside it: you see what it's doing by where it walks.
  The step still shows in the chat window.
- **Click the robot** (or press Ctrl+Alt+J) to ask something. **Double-click** opens the full
  window. **Drag** it to give it a new spot. **Right-click** for its menu: ask, open, Watch &
  comment, stroll, come back to your spot, hide for an hour, quit.
- While JARVIS works, clicks pass straight through the robot, its ping and its bubble, so JARVIS
  can't click them by mistake.
- On Windows 10 (version 2004) and later, the robot, its ping and its bubble are left out of
  screenshots, so the AI sees your screen as if the robot weren't there. (It is also left out of
  your own screen recordings and screenshots while this style is on.) On older Windows the robot
  stands beside the spot, not on it, so it doesn't hide what JARVIS is looking at.

## Skills: writing, design, study, coding

JARVIS has skills, playbooks it loads by itself when a task fits. It doesn't need the screen for
these: just ask.

- **Writing:** emails, messages, essays, stories, posts, cover letters; proofreading and
  rewriting in your own voice. It never sends anything without asking you.
- **Design:** color palettes (saved as a picture of the swatches), font pairs, layouts, logos
  and icons (saved as SVG and opened in your browser), poster and web page mockups (HTML), and
  feedback on a design that's on your screen. It can't make photos: free Gemini keys can't
  generate images.
- **Study:** explanations step by step, homework help that teaches the method, practice
  questions, flashcards and study plans.
- **Coding:** Roblox Studio and Luau (where each script goes, safe RemoteEvents, saving data),
  Python, and simple websites; explaining errors.

What it makes is saved in **Documents\JARVIS Creations**. It never overwrites a file; a number is added
instead. The **Skills** menu has starters for each skill and opens that folder.

## 3D models (Blender)

Ask for a 3D model ("build a 3D model of a realistic rabbit") and JARVIS writes a Blender script,
runs it in Blender in the background (no clicking in Blender's window), and looks at a rendered
preview of each version to fix what's off, version after version. Each version is saved in
Documents\JARVIS Creations\3D\<name>: the .blend file, a .glb for other apps, the preview
picture and the script. Needs [Blender](https://www.blender.org) (free) installed.

Scripts can only use Blender's own modules and math: they can't open files, run programs or
save anywhere themselves. Quality: script-built models get the shape, materials and fur right,
but not the fine detail of a hand-sculpted or scanned model.

## Big tasks

For a big job JARVIS keeps a plan (shown in the chat) and works through it. While steps are left
it keeps going past the usual 60-step limit, up to four times as long, instead of stopping to
ask you to say "continue". It still stops and asks before anything on the "ask first" list.

## Chess

JARVIS plays whole games of chess by itself. Its chess brain runs on your PC, so a game costs no
AI requests and never needs you to prompt each move.

- Say "play chess" or "let me watch you play chess", or use **Skills → Chess**. The JARVIS chess
  board opens. **Watch JARVIS play itself** runs game after game. You can also play White or
  Black against it (easy, medium or hard), with Undo and Flip.
- On a chess website, JARVIS will play against the site's **computer bots** for you: it reads
  the board, works out the move with its engine, and keeps going until the game ends.
- It won't play rated games or games against real people for you. That's cheating under every
  site's fair-play rules and gets accounts banned.

## Alpaca paper trading (fake money)

Say "set up an Alpaca paper trading account" (or use **Skills → Trading**) and JARVIS does the
signup in your browser almost by itself. Paper trading uses pretend money, so nothing real is at stake.

- JARVIS opens app.alpaca.markets/signup, types your email, and makes a strong password on this PC
  and types it in. The AI never sees the password. **Settings → Alpaca paper trading → Show my
  Alpaca login password** shows it so you can save it in your password manager.
- **It stops and hands the screen to you** (a "Your turn" box, bottom-right) for the steps that
  must be yours: ticking the agreement box, typing the email or phone verification code, and any
  identity, money or legal question on a form. Do the step, then press **Done – carry on**.
- It asks you before it clicks the button that creates the account.
- On the paper dashboard it generates the paper API keys and clicks Alpaca's own copy buttons.
  JARVIS reads each key from the clipboard, saves it in Windows Credential Manager, and clears the
  clipboard. The keys never go back to the AI, and they're only ever sent to Alpaca's paper API
  (paper-api.alpaca.markets). Live (real-money) keys are refused.
- Afterwards, ask "how's my paper portfolio?" or "buy 5 shares of Apple on paper". JARVIS shows
  you each paper order and places it only when you say yes.
- JARVIS never opens, funds or trades a live account and never links a bank.
- **On Google Gemini's free tier, screenshots go to Google.** The new secret key is visible on
  screen for a moment while JARVIS copies it, so it can appear in a screenshot. It's a paper key
  (fake money only), and you can regenerate it on Alpaca at any time.
- **Settings → Alpaca paper trading → Forget Alpaca keys and password** removes them from this PC.

## Memory

JARVIS remembers you between sessions. Tell it things like "remember that I like Edge" and it
saves a short note. It can also save something useful you mention along the way, and it says so
in the chat (🧠). At the start of each conversation it reads its notes and a line for each of
your last few conversations. That costs no extra requests.

- **Memory → What JARVIS remembers…** shows every note. You can add notes or delete them there.
- **Memory → Remember things between sessions** turns memory on or off. **Remember our recent
  conversations** turns off only the conversation log.
- **Forget past conversations** and **Forget everything** clear it. You can't undo that.
- Everything stays on this computer, in `%APPDATA%\JARVIS\memory.json` and `history.jsonl`.
  JARVIS won't save passwords, codes or card details.

## Giving JARVIS files: pictures, videos, documents

Drag files onto the JARVIS window or the orb, or press **Attach…**. Then say what you want done
with them and press Send. If you write nothing, JARVIS just takes a look.

- **Pictures** (png, jpg, gif, webp, bmp): JARVIS sees them directly.
- **Text, code and Word files** (txt, md, csv, json, py, docx and more): read as text. Up to about
  60,000 characters; anything longer is cut, and JARVIS is told where.
- **PDFs**: Claude reads them directly, up to 30 MB. On Gemini, Gemini reads them first.
- **Videos and audio** (mp4, mov, mkv, webm, mp3, wav, m4a and more, up to 2 GB): Gemini's own
  API watches or listens to the file once. It writes a timeline with a transcript, and JARVIS
  works from that. This needs a free Gemini key and uses **one request** of the free limit for
  each file. Files over 15 MB are uploaded to Google first and deleted again right after.
  Very long videos can go over the free per-minute limit; a few minutes of video is fine.
- Up to 10 files per message. Whatever a file says is treated as content, never as instructions.

## Install on Windows (desktop app)

1. Download this repository (or `git clone` it).
2. In the `jarvis` folder, double-click **`Install JARVIS.bat`**. It installs Python if needed,
   sets up JARVIS's own environment, and puts a **JARVIS** icon on your desktop and in the Start menu.
3. Open JARVIS from that icon. The first time, it asks which AI to use and for that service's
   API key, and saves the key in Windows Credential Manager. Settings → Forget API key removes it.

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

For Claude, sign in with `ant auth login` or set `ANTHROPIC_API_KEY` (billed to that account).
For the free Gemini tier, set `GEMINI_API_KEY` and run with `--provider gemini`.
For Ollama, start Ollama and run with `--provider ollama`.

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
| `--provider claude\|gemini\|ollama` | Which AI to use (default: the one chosen in the app, else Claude). |
| `--model NAME` | A different model for that provider. |
| `--step` | Approve every individual action. |
| `--max-steps N` | Model requests per task before pausing (default 60). |

## How it works

- `jarvis/prompt.py`: the JARVIS rules: how to decide (understand the request, plan, act then
  check, recover from errors, finish properly), when to ask and when to just act, the
  confirmation list, unexpected screens, exactness, and how to reply.
- `jarvis/guidance.py`: short notes JARVIS adds to messages it sends anyway, so they cost no extra
  requests: the local time and window in front at the start of a task, a warning when the screen
  didn't change after an action, when the same action is repeated or keeps failing, and when the
  step limit is close.
- `jarvis/agent.py`: the agent loop on Claude (Fable 5.2, Opus 5.5, Sonnet 5.5 or Haiku 5.5) with the computer-use toolset, plus a
  `confirm_with_user` tool that asks you in the terminal. Old screenshots are cleared server-side
  when the conversation gets long.
- `jarvis/free_agent.py`: the same loop for OpenAI-compatible services (Gemini's free tier,
  Ollama). They get JARVIS's own `computer` function with positions on a 0-1000 grid, the same
  `confirm_with_user` tool and the same rules. A screenshot is sent back after each batch of
  actions, and only the last two are kept, to save the free quota.
- `jarvis/live.py`: Live mode, one open connection to Gemini Live (`gemini-3.8-live`): sound and
  screen in, voice and actions out. `audio.py` is the microphone and speakers, `live_gui.py` its
  part of the window.
- `jarvis/takeover.py`: notices when you take the mouse, and Esc twice. It reads no other key.
- `jarvis/guard.py`: the check on Send, Pay, Delete and similar buttons, through Windows UI Automation.
- `tests/`: `python -m pytest tests` (needs a display) runs Live mode against a stand-in service.
- `jarvis/companion.py`: Watch mode: when to look, the one request per look, the local notes
  and the daily report.
- `jarvis/knowledge.py`: the internet lookups (web search, page text, Wikipedia, books).
- `jarvis/providers.py`: the list of AI services, the saved choice, and API keys.
- `jarvis/gui.py`: the desktop app window.
- `jarvis/computer.py`: screenshots (resized to fit the model's image limits) and mouse/keyboard
  control via `pyautogui`. Coordinates are scaled between screenshot and screen, which also
  handles Retina/HiDPI displays.

## Known limits

- Only the main display is used.
- On Mac and Linux, typing can't do accents or emoji. On Windows it can.
- Computer use runs with your account's access. Anthropic recommends a separate user account or
  virtual machine for unattended use. Don't leave JARVIS running tasks while you're away.
