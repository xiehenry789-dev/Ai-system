"""JARVIS's skills: playbooks for writing, design, studying and coding, plus a way to save what
it makes (drafts, palettes, logos, pages, code) into a JARVIS folder in Documents.

A skill's full playbook is only loaded when JARVIS needs it (the `use_skill` tool), so the
system prompt stays short and cached and the free limits go further.
"""

from __future__ import annotations

import json
import logging
import os
import re
import sys
from pathlib import Path

log = logging.getLogger("jarvis")

SKILLS: dict[str, tuple[str, str]] = {
    "writing": (
        "emails, messages, essays, stories, posts, cover letters; editing, rewriting and proofreading",
        """# Writing skill

## Before you write
- Work out the purpose (inform, ask, persuade, apologize, entertain), the reader, and the tone
  (friendly, formal, funny). If one of these really changes the result and you can't infer it,
  ask one short question. Otherwise pick sensibly and say what you assumed.
- Use only facts the user gave you. Put a clear [placeholder] for anything missing (names,
  dates, numbers). Never invent quotes, sources or promises.

## Shapes that work
- Email or message: a subject that says what it's about; a greeting; the point in the first
  line; short paragraphs; one clear ask or next step; a sign-off. Keep it as short as it can be.
- Essay or report: a one-sentence main idea, then an outline (intro with the main idea, one
  paragraph per point with an example or evidence, a conclusion that answers "so what?").
  Share the outline first for anything long, then write.
- Story: a character who wants something, an obstacle, a change. Show, don't tell. Vary
  sentence length.
- Post or caption: a hook in the first line, one idea, a call to action if there is one.

## Editing someone's writing
- Keep their meaning and voice. Fix spelling, grammar and clarity first; suggest bigger changes
  separately. For short texts, give the cleaned-up version and a short list of what changed.
- Preserve their exact numbers, names, dates and quotes.

## School work
- Help the user learn: outlines, feedback, examples and explanations are great. If it's for a
  grade, write in their voice and level, and remind them in a few words to check their
  teacher's rules on AI help.

## Delivering
- Put short pieces straight in your reply. Save long ones (over about 300 words), or anything
  the user wants to keep, with save_file (kind "markdown" or "text") and tell them where it is.
- To put text into an app (email, Word, Docs), type it there with the computer tool, then
  STOP before sending, posting or submitting and use confirm_with_user.
""",
    ),
    "design": (
        "color palettes, fonts, layouts, logos and icons, posters, slides, room or outfit ideas, "
        "critiquing a design on screen",
        """# Design skill

## Start with the brief
- What is it for, who sees it, and what feeling should it give (calm, bold, playful, premium)?
  Ask one question if the answer changes everything; otherwise assume and say so.

## Color palettes
- Give 5 colors with roles: background, surface, text, primary (accent), secondary/highlight.
  Use hex codes. Text on its background must have strong contrast (at least 4.5:1); say so
  when you've checked it, and never claim a contrast you didn't work out.
- Base it on one idea (e.g. "deep space": navy, cyan glow, white text). Offer a light and a
  dark version when it's for a screen.
- Save it with save_file kind "palette" so the user gets a picture of the swatches. Content is
  JSON: [{"name": "Background", "hex": "#0b1020"}, ...].

## Type and layout
- Two fonts at most: one for headings, one for text (e.g. Montserrat + Inter, Playfair Display +
  Source Sans 3). Say where to get them (Google Fonts is free).
- Use a clear hierarchy: one big thing, then medium, then small. Align to a grid. Use spacing in
  steps of 8 px. Leave empty space; it looks expensive.

## Logos and icons
- Offer 2-3 different concepts in a sentence each (e.g. lettermark, symbol, wordmark). Keep them
  simple: they must read at 32 px and in one color.
- To make one, write clean SVG (a viewBox, simple shapes and paths, the palette's colors, no
  external fonts or images) and save it with save_file kind "svg", open true, so it opens in the
  browser. Improve it from the user's feedback.

## Pages, posters and mockups
- For a web page, poster or slide mockup, write one self-contained HTML file (inline CSS, no
  external links) and save it with save_file kind "html", open true.

## Pictures and photos
- You can't generate photos or paintings in this app. Offer an SVG, an HTML mockup, or a
  detailed prompt the user can paste into an image generator.

## Critiquing what's on screen
- Look at the screenshot, then give 3 specific, kind, fixable points (spacing, contrast,
  alignment, hierarchy, consistency), most important first, each with how to fix it.
""",
    ),
    "study": (
        "explaining topics, homework help, math step by step, practice questions, flashcards, study plans",
        """# Study skill

## Teach, don't just answer
- Find the user's level from how they ask. Explain with simple words first, then the proper
  terms. Use an everyday example or analogy.
- For math and science, go step by step and show the working; check the result (plug it back
  in, check units). Say "let's check" rather than claiming it's right without checking.
- For graded homework, guide: give hints and the method, do a similar example, then let them try.
  If they ask for the answer, give it with the steps so they learn from it.

## Facts
- Look facts up with the research tool when you're not certain, and name the source. Say when
  something is uncertain or debated.

## Practice
- Offer a few practice questions that get slowly harder, with answers hidden at the end.
- Flashcards: "front — back" lines; save them with save_file kind "markdown" if they want to keep
  them.
- Study plan: short sessions (25 minutes), mix topics, test yourself, review the next day and the
  next week. Make it fit their dates.
""",
    ),
    "coding": (
        "Roblox Studio and Luau, Python, websites, fixing errors, explaining code",
        """# Coding skill

## Understand first
- What should it do, where does it run (Roblox Studio, Python, a website), and what happens now
  (paste the error). Ask for the error message or the script if you need it.

## Write code that works
- Small, complete, runnable pieces with comments on the tricky lines. Say exactly where it goes.
- Roblox / Luau: say which script type and where it goes (Script in ServerScriptService,
  LocalScript in StarterPlayerScripts or StarterGui, ModuleScript in ReplicatedStorage). Use
  `local` variables and `game:GetService(...)`. Never trust the client: the server checks every
  RemoteEvent (types, ranges, cooldowns) before changing money, items or health. Save player data
  with DataStoreService using pcall and retries.
- Python: standard library first; say which `pip install` a package needs before using it.
- Web: one HTML file with inline CSS and JS is easiest to try.

## Fixing errors
- Read the error: the file, line and message. Explain what it means in plain words, the cause,
  and the fix. Change as little as possible.

## Delivering
- Short code in the reply. Longer files with save_file kind "code" (give the right file name and
  extension, e.g. "ShopServer.luau" or "game.py").
- Don't run downloaded or unknown code. Ask before installing anything.
""",
    ),
    "chess": (
        "playing chess: the JARVIS chess board, or games on a chess website against its computer bots",
        """# Chess skill

## The JARVIS chess board (best)
- If the user wants to play you, or watch you play, open the JARVIS chess board with play_chess
  (mode "white" or "black" for the user's color, or "watch" for JARVIS vs JARVIS; level easy,
  medium or hard). It plays whole games by itself with the engine on this computer: no more
  messages, no AI requests. Then tell them in one line and stop: you don't need the screen.

## On a website, against the site's computer bots only
- Never play for the user in rated games, tournaments or any game against a real person, and
  never help them during one: it's cheating under every site's fair-play rules and gets accounts
  banned. If that's what they ask, say so kindly and offer the JARVIS board or a bot game.
- Against a computer bot (e.g. "Play vs Computer"), play the whole game without stopping to
  report each move, until it's over or the user stops you:
  1. Read the board from the screenshot: every piece and square, whose turn it is, and which
     side you play (the user's side is at the bottom). Write it as FEN.
  2. Call chess_engine with that FEN. Play its move by dragging the piece (left_click_drag) or
     clicking the piece then the square. For a promotion, pick the piece the engine says.
  3. Wait for the bot's reply (a short wait), take a new screenshot, and repeat.
  4. If the board you read doesn't match what you expected, read it again carefully before
     moving. If a move doesn't go through, check the screen instead of repeating it.
- Say one short line every few moves at most. At the end, say who won.
- If you run low on steps, say how the game stands; the user can say "continue".
""",
    ),
    "3d": (
        "3D models: building them in Blender with the blender tool, from simple objects to realistic animals and props",
        """# 3D skill (Blender)

You build models by writing a bpy script and running it with the `blender` tool. You see a render
of each version, so work like a 3D artist: block out, look, fix, refine. Never ask the user to
paste or run scripts in Blender's console: the tool runs them. Use task_plan for the job.

## Plan
1. Gather what it should look like: proportions, silhouette, colors. Use research for real
   measurements (e.g. a rabbit: body ~40 cm long, head ~1/4 of it, ears ~10 cm). Build to
   real-world size in meters, standing on z = 0, facing -Y (towards the default camera).
2. Version 1: the blockout. Get the silhouette and proportions right before any detail.
3. Then improve in passes, one aspect at a time, looking at each render: shape, then surface
   detail, then materials, then fur or small parts, then lighting.

## Organic shapes (animals, people, plants) must be ONE smooth surface, not glued primitives
- Best: a skin-modifier skeleton. Make a mesh of vertices and edges along the spine, head,
  ears, legs and tail (bmesh), set each vertex's skin radius (obj.data.skin_vertices[0].data[i].radius
  = (rx, ry)), add a Skin modifier, then Subdivision Surface (levels 2, render_levels 3). This
  gives one continuous body with natural joins.
- Or metaballs (bpy.data.metaballs) for blobby bodies, then convert: keep resolution 0.02-0.05.
- Then sculpt-like detail with Displace modifiers driven by procedural textures (clouds, voronoi,
  musgrave/noise) at small strength (0.002-0.01), and Smooth/Corrective Smooth modifiers.
- Eyes: glossy dark spheres sunk most of the way into the head (only a slight bulge), on the
  sides of the head for prey animals like rabbits; keep fur out of them (a vertex group with
  zero density around the eyes, set as the particle system's density group).
- Look at the real animal's shape: a sitting rabbit is a compact rounded loaf with big thighs,
  short front legs tucked under the chest, and wide, flat, slightly cupped ears.
- Avoid stacking separate spheres and cubes for a body: it reads as a toy.

## Hard-surface objects (props, furniture, vehicles)
- Start from cubes/cylinders, then Bevel (segments 3+), Solidify, Boolean, Array, Mirror and
  Subdivision modifiers. Real objects have bevelled edges: always bevel.

## Materials (realism comes mostly from here)
- Principled BSDF: base color from a real reference; roughness 0.4-0.8 for organic things;
  subsurface weight 0.1-0.3 with a warm radius for skin, ears, wax, fruit.
- Add variation: a Noise or Voronoi texture through a ColorRamp into base color and roughness,
  and a Bump node for small surface detail. Flat single colors look fake.
- The render engine names and many settings change between Blender versions (this PC may run
  Blender 5.x). If Blender says an attribute doesn't exist, read the error and use the current
  name; don't repeat the same mistake.
- Node inputs differ between Blender versions: look up sockets by name with a fallback, e.g.
  bsdf.inputs.get("Subsurface Weight") or bsdf.inputs.get("Subsurface").

## Fur and hair
- Particle hair: obj.modifiers.new("Fur", "PARTICLE_SYSTEM"); settings = obj.particle_systems[0].settings;
  settings.type = "HAIR"; settings.count 3000-20000; settings.hair_length 0.01-0.03 (meters);
  settings.child_type = "INTERPOLATED"; settings.child_percent (viewport) and
  settings.rendered_child_count 10-30 (there is no child_nbr in Blender 5). Leave
  use_advanced_hair off: with it, the length comes from normal_factor and hairs become meters
  long. Material: a Principled Hair BSDF (ShaderNodeBsdfHairPrincipled; set its parametrization
  to "COLOR" or its Color input is ignored and the fur comes out pale) if available, else a
  Principled BSDF in the fur color, set with settings.material = <slot number, from 1>. Keep
  counts moderate so it renders in time.
- If the render shows only hair or a blur, the fur is too long or the camera too close: render
  once without the fur to check the body underneath.
- If hair fails in this Blender version, fall back to a fine fur bump on the material.

## Light and camera
- JARVIS adds a camera and three area lights if you don't. For a nicer render add your own: a
  key light, a softer fill, a rim light behind for fur edges, and a ground plane with a matte
  material so the model doesn't float.

## Each run
- Always send the whole script, building everything from an empty scene. Use the same name each
  time so versions go in one folder.
- Read the size line in the result: if the model is 4 m long, your units are wrong.
- After each render, list what's off compared to the real thing, and fix the biggest problem.
- Stop when it looks right or after about 6-8 versions, then run the best one with open true and
  tell the user where it's saved (.blend for Blender, .glb for other apps and 3D printing slicers
  that take it).

## Be honest
- Script-built models can look good and clearly realistic in shape, materials and fur, but not
  like a hand-sculpted or scanned asset with every muscle and wrinkle. Say so plainly if the user
  expects that. Don't claim "photorealistic" unless the render really is.
""",
    ),
    "alpaca": (
        "Alpaca PAPER trading: setting up a free paper (fake-money) account and its API keys, "
        "checking the paper portfolio, placing paper trades",
        """# Alpaca paper trading skill

PAPER ONLY. Paper trading uses fake money. Never open, fund or trade the live (real-money)
account, never link a bank, deposit, transfer or "upgrade to live", and never generate live keys.
If a page pushes you there, stop and tell the user. The `alpaca` tool only talks to the paper API.

## Setting up the account ("set up Alpaca" or similar)
First call alpaca status. If paper keys are already saved, run alpaca check and tell the user
it's already set up. Otherwise call task_plan with these steps and work through them:
1. Ask which email to use, unless the user said it in this conversation or your memory has it
   (then use it and say which). Never guess an email.
2. Open https://app.alpaca.markets/signup with open_url. Use the plain sign-up with email and
   password, not "Sign in with Google" or another account.
3. Type the email. Click the password field and call alpaca type_password: it types a strong
   password made on this computer, and you never see it. For a "confirm password" field, click
   it and call type_password again.
4. Fill other simple fields (country, name) only from what the user told you. For any identity,
   financial or legal question (date of birth, tax ID, income, employment, trading experience,
   "are you affiliated with…"), do NOT answer it: call alpaca hand_over, reason "form_question".
5. The terms or agreement checkbox: never tick it. Call alpaca hand_over, reason "agreement".
6. Just before clicking the button that creates the account, call confirm_with_user ("Create the
   Alpaca paper trading account for <email>").
7. An email or phone verification code: never look in their inbox or type it. Call alpaca
   hand_over, reason "verification_code".
8. Once signed in, make sure the dashboard shows the PAPER account (the account switcher at the
   top left says Paper; a paper account number starts with PA). Switch to it if needed. If you
   only see a live account or an application for one, don't fill it in: look for the paper
   switcher, and if there's none, stop and tell the user.
9. Find the API Keys panel on the paper dashboard (often on the Home page, on the right) and click
   Generate New Keys. If keys already exist, regenerating breaks the old ones: ask with
   confirm_with_user first.
10. Click the copy button next to the key ID and call alpaca save_key, field "key_id". Click the
    copy button next to the secret and call alpaca save_key, field "secret". Never type, read
    out, write down or repeat the key or the secret yourself. If there's no copy button, call
    hand_over, reason "form_question", asking the user to select and copy the key ID (Ctrl+C);
    save it, then the same for the secret.
11. Close the keys box straight away, so the secret isn't left on screen.
12. Call alpaca check, with the email, to confirm the keys work. Tell the user it's done, with the
    paper account number and buying power, and that the Alpaca login password is under
    Settings → Alpaca paper trading.

## Hand-overs
hand_over shows the user a small "your turn" box and waits until they press Done. Only these
steps are the user's: the agreement box, verification codes, and identity, financial or legal
answers. Everything else you do yourself. After a hand-over, look at the page before going on.

## Paper trading after setup
- "How's my paper portfolio?": alpaca account, positions and orders. Give the numbers exactly.
- "Buy 5 Apple shares on paper": alpaca place_order. The tool asks the user itself, so don't also
  call confirm_with_user. Market orders fill only while the US market is open; say so out of hours.
- Don't present a guess about prices or markets as fact. You can explain what an order does.
""",
    ),
}

DESCRIPTION_USE = (
    "Load one of your skills: a short playbook for doing a kind of task really well. Use it at "
    "the start of a task that fits, before you answer: " + "; ".join(
        f"'{name}' ({summary})" for name, (summary, _p) in SKILLS.items()) + ". Load each skill at most "
    "once per conversation; it stays available after that."
)
SCHEMA_USE = {
    "type": "object",
    "properties": {"name": {"type": "string", "enum": list(SKILLS)}},
    "required": ["name"],
}

DESCRIPTION_CHESS = (
    "Open the JARVIS chess board on the user's screen. It plays whole games by itself with the "
    "engine on this computer (no further messages or AI requests needed). mode 'watch': JARVIS "
    "plays itself while the user watches (use this when they just want you to play); 'white' or "
    "'black': the user plays that color against JARVIS. level: easy, medium or hard."
)
SCHEMA_CHESS = {
    "type": "object",
    "properties": {
        "mode": {"type": "string", "enum": ["watch", "white", "black"]},
        "level": {"type": "string", "enum": ["easy", "medium", "hard"]},
    },
    "required": ["mode"],
}

KINDS = {"text": ".txt", "markdown": ".md", "html": ".html", "svg": ".svg", "code": "", "palette": ".png"}
DESCRIPTION_SAVE = (
    "Save something you made for the user as a new file in their Documents\\JARVIS Creations folder (it "
    "never overwrites; a number is added if the name is taken). kind: 'markdown' or 'text' for "
    "writing, 'html' for a page or mockup, 'svg' for a logo or icon, 'code' for a code file (put "
    "the extension in the name), 'palette' for a color palette (content is JSON: a list of "
    "{\"name\", \"hex\"}; saved as a picture of the swatches). open true opens the file for the "
    "user afterwards. Returns the full path."
)
SCHEMA_SAVE = {
    "type": "object",
    "properties": {
        "name": {"type": "string", "description": "A short file name, e.g. 'Birthday email' or 'ShopServer.luau'."},
        "kind": {"type": "string", "enum": list(KINDS)},
        "content": {"type": "string"},
        "open": {"type": "boolean", "description": "Open the file for the user after saving."},
    },
    "required": ["name", "kind", "content"],
}
MAX_BYTES = 2 * 1024 * 1024


def use_skill(args: dict) -> str:
    name = str(args.get("name", "")).strip().lower()
    if name not in SKILLS:
        return f"Error: no skill called {name!r}. Skills: {', '.join(SKILLS)}."
    return SKILLS[name][1]


def output_dir() -> Path:
    """Documents\\JARVIS Creations (OneDrive's Documents when Windows keeps Documents there)."""
    home = Path(os.environ.get("USERPROFILE") or Path.home())
    docs = None
    if sys.platform == "win32":
        try:
            import ctypes
            from ctypes import wintypes

            buf = ctypes.create_unicode_buffer(wintypes.MAX_PATH)
            if ctypes.windll.shell32.SHGetFolderPathW(None, 5, None, 0, buf) == 0:  # CSIDL_PERSONAL
                docs = Path(buf.value)
        except Exception:
            docs = None
    if docs is None:
        docs = home / "Documents"
    folder = docs / "JARVIS Creations"  # not "JARVIS": the app itself may live in Documents\\jarvis
    folder.mkdir(parents=True, exist_ok=True)
    return folder


def _safe_name(name: str, ext: str) -> str:
    name = re.sub(r'[<>:"/\\|?*\x00-\x1f]', "", name).strip(" .") or "JARVIS"
    name = name[:80]
    if ext and not name.lower().endswith(ext):
        stem = Path(name).stem if Path(name).suffix.lower() in KINDS.values() else name
        name = stem + ext
    if Path(name).stem.upper() in {"CON", "PRN", "AUX", "NUL", *(f"COM{i}" for i in range(1, 10)),
                                   *(f"LPT{i}" for i in range(1, 10))}:
        name = "_" + name
    return name


def _unique(folder: Path, name: str) -> Path:
    path = folder / name
    stem, suffix, n = path.stem, path.suffix, 2
    while path.exists():
        path = folder / f"{stem} ({n}){suffix}"
        n += 1
    return path


def palette_image(colors: list[dict], path: Path) -> None:
    from PIL import Image, ImageDraw, ImageFont

    w, h = 220, 300
    img = Image.new("RGB", (w * len(colors), h), "#ffffff")
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.truetype("segoeui.ttf" if sys.platform == "win32" else "DejaVuSans.ttf", 18)
        small = ImageFont.truetype("segoeui.ttf" if sys.platform == "win32" else "DejaVuSans.ttf", 15)
    except OSError:
        font = small = ImageFont.load_default()
    for i, c in enumerate(colors):
        x = i * w
        d.rectangle([x, 0, x + w, 210], fill=c["hex"])
        d.text((x + 14, 224), c.get("name", "")[:22], fill="#111111", font=font)
        d.text((x + 14, 254), c["hex"].upper(), fill="#555555", font=small)
    img.save(path)


def _parse_palette(content: str) -> list[dict]:
    try:
        data = json.loads(content)
    except ValueError:
        data = [{"name": m.group(1).strip(" :-"), "hex": m.group(2)}
                for m in re.finditer(r"([^#\n]*)(#[0-9a-fA-F]{6})", content)]
    if isinstance(data, dict):
        data = data.get("colors", [])
    out = []
    for item in data if isinstance(data, list) else []:
        if isinstance(item, str):
            item = {"name": "", "hex": item}
        hexv = str(item.get("hex", "")).strip()
        if re.fullmatch(r"#?[0-9a-fA-F]{6}", hexv):
            out.append({"name": str(item.get("name", ""))[:40], "hex": "#" + hexv.lstrip("#")})
    if not out:
        raise ValueError("no colors found: give a JSON list of {\"name\", \"hex\": \"#rrggbb\"}")
    return out[:10]


def save_file(args: dict, folder: Path | None = None, opener=None) -> str:
    kind = str(args.get("kind", "")).strip().lower()
    if kind not in KINDS:
        return f"Error: kind must be one of {', '.join(KINDS)}."
    content = str(args.get("content", ""))
    if not content.strip():
        return "Error: nothing to save."
    if len(content.encode("utf-8")) > MAX_BYTES:
        return "Error: that's too big to save (2 MB at most)."
    folder = folder or output_dir()
    name = _safe_name(str(args.get("name", "")), KINDS[kind])
    if kind == "code" and not Path(name).suffix:
        name += ".txt"
    path = _unique(folder, name)
    try:
        if kind == "palette":
            palette_image(_parse_palette(content), path)
        else:
            path.write_text(content, encoding="utf-8")
    except (ValueError, OSError) as err:
        return f"Error: couldn't save it: {err}"
    if args.get("open"):
        try:
            (opener or _open)(path)
        except Exception as err:
            log.warning("Could not open %s: %s", path, err)
            return f"Saved to {path}, but couldn't open it ({err})."
        return f"Saved to {path} and opened it."
    return f"Saved to {path}"


def _open(path: Path) -> None:
    if sys.platform == "win32":
        os.startfile(path)  # type: ignore[attr-defined]
