"""3D models: JARVIS writes a Blender Python script, and this runs it in Blender in the background.

Each run saves the model (.blend and .glb) and a rendered preview picture into
Documents\\JARVIS Creations\\3D\\<name>, and the picture goes back to the model so it can look at
what it made and improve it, run after run.

The script is checked before it runs: it may only use Blender's own modules and math, and can't
open files, run programs or save anywhere itself. That guards against mistakes, not a determined
attacker, so only scripts JARVIS wrote itself are run.
"""

from __future__ import annotations

import ast
import base64
import glob
import logging
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Callable

from . import skills

log = logging.getLogger("jarvis")

TIMEOUT = 420  # seconds for one run: building, rendering the preview and saving
ALLOWED_MODULES = {"bpy", "bmesh", "mathutils", "math", "random", "colorsys", "itertools",
                   "functools", "collections", "typing", "dataclasses"}
BLOCKED_NAMES = {"open", "eval", "exec", "compile", "__import__", "getattr", "setattr", "delattr",
                 "globals", "locals", "vars", "input", "breakpoint", "exit", "quit"}
BLOCKED_ATTRS = {"save_as_mainfile", "save_mainfile", "open_mainfile", "quit_blender", "filepath",
                 "export_scene", "export_mesh", "addon_install", "addon_enable", "run_script",
                 "script_python_file_run", "execfile", "libraries", "driver_namespace",
                 "driver_add", "preferences", "app", "system", "popen", "path"}

DESCRIPTION = (
    "Build a 3D model in Blender. Write a complete Blender Python (bpy) script that builds the "
    "scene from an empty file: objects, modifiers, materials, and optionally lights and a camera "
    "(added automatically if missing). It runs in the background, then you get a rendered "
    "preview picture, Blender's errors if any, and the size of what you built. Look at the "
    "picture and run an improved full script until it looks right. Each run is saved, as .blend "
    "and .glb, in Documents\\JARVIS Creations\\3D\\<name>. Only bpy, bmesh, mathutils, math, "
    "random and colorsys can be imported; don't open or save files yourself. Load the '3d' skill "
    "first. open true opens the final model in Blender for the user."
)
SCHEMA = {
    "type": "object",
    "properties": {
        "name": {"type": "string", "description": "What it is, e.g. 'Realistic rabbit'. Use the same name on every run."},
        "script": {"type": "string", "description": "The whole bpy script."},
        "open": {"type": "boolean", "description": "Open the result in Blender for the user (on the last run)."},
    },
    "required": ["name", "script"],
}

NOT_INSTALLED = (
    "Blender isn't installed on this computer, so 3D models can't be built yet. Tell the user: "
    "Blender is free (blender.org). Ask whether they want it installed; don't install it without "
    "a clear yes. If they say yes, install it with open_app/the screen from blender.org, or in a "
    "terminal with: winget install --id BlenderFoundation.Blender -e. Then try again."
)

# Runs inside Blender: builds the user's script, adds a camera and lights if needed, renders a
# preview and saves the model. Paths are filled in below.
WRAPPER = r'''
import bpy, sys, math, traceback
from mathutils import Vector

USER, BLEND, GLB, PREVIEW = {user!r}, {blend!r}, {glb!r}, {preview!r}
bpy.ops.wm.read_factory_settings(use_empty=True)
try:
    with open(USER, encoding="utf-8") as f:
        code = compile(f.read(), "model_script.py", "exec")
    exec(code, {{"__name__": "__main__"}})
except Exception:
    print("JARVIS_SCRIPT_ERROR")
    traceback.print_exc()
    sys.exit(3)

scene = bpy.context.scene
KINDS = {{"MESH", "CURVE", "SURFACE", "META", "FONT", "CURVES", "POINTCLOUD", "VOLUME"}}
shown = [o for o in scene.objects if o.type in KINDS and not o.hide_render]
if not shown:
    print("JARVIS_EMPTY: the script made no visible objects")
    sys.exit(4)
deps = bpy.context.evaluated_depsgraph_get()

def corners(o):
    return [o.matrix_world @ Vector(c) for c in o.bound_box]

# Frame the model, not a big flat ground plane under it.
solid = [o for o in shown if max(p.z for p in corners(o)) - min(p.z for p in corners(o)) > 0.001]
pts = [p for o in (solid or shown) for p in corners(o)]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
center, size = (lo + hi) / 2, max((hi - lo).length, 0.01)
print("JARVIS_SIZE %.3f x %.3f x %.3f m, center (%.2f, %.2f, %.2f), %d objects" % (
    *(hi - lo), *center, len(shown)))
faces = 0
for o in shown:
    try:
        faces += len(o.evaluated_get(deps).to_mesh().polygons)
    except Exception:
        pass
print("JARVIS_FACES %d" % faces)

if scene.camera is None:
    cam = bpy.data.objects.new("JARVIS camera", bpy.data.cameras.new("JARVIS camera"))
    scene.collection.objects.link(cam)
    cam.location = center + Vector((0.9, -1.5, 0.55)).normalized() * size * 1.45
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    scene.camera = cam
if not any(o.type == "LIGHT" for o in scene.objects):
    for name, kind, energy, offset in (("Key", "AREA", 900, (1.2, -1.0, 1.4)),
                                       ("Fill", "AREA", 300, (-1.4, -0.6, 0.6)),
                                       ("Rim", "AREA", 600, (-0.4, 1.4, 1.2))):
        light = bpy.data.objects.new(name, bpy.data.lights.new(name, kind))
        light.data.energy = energy * size * size
        light.data.size = size
        light.location = center + Vector(offset) * size
        light.rotation_euler = (center - light.location).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(light)
if scene.world is None:
    scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.05, 0.055, 0.065, 1)
        bg.inputs[1].default_value = 0.6

r = scene.render
r.resolution_x = r.resolution_y = 900
r.resolution_percentage = 100
r.image_settings.file_format = "PNG"
r.filepath = PREVIEW
engines = bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items.keys()
rendered = False
for engine in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
    if engine not in engines:
        continue
    try:
        r.engine = engine
        if engine == "CYCLES":
            scene.cycles.samples = 48
            scene.cycles.use_denoising = True
        bpy.ops.render.render(write_still=True)
        rendered = True
        print("JARVIS_RENDERED with", engine)
        break
    except Exception as err:
        print("JARVIS_RENDER_FAILED", engine, err)
bpy.ops.wm.save_as_mainfile(filepath=BLEND)
try:
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB")
except Exception as err:
    print("JARVIS_GLB_FAILED", err)
print("JARVIS_DONE", "rendered" if rendered else "not rendered")
'''


def find_blender() -> str | None:
    """blender.exe from an install in the usual places, or on PATH."""
    if os.environ.get("JARVIS_BLENDER") and Path(os.environ["JARVIS_BLENDER"]).exists():
        return os.environ["JARVIS_BLENDER"]
    found = shutil.which("blender")
    if found:
        return found
    roots = [os.environ.get(v) for v in ("ProgramFiles", "ProgramW6432", "ProgramFiles(x86)")]
    roots = [r for r in roots if r]
    local = os.environ.get("LOCALAPPDATA")
    patterns = [os.path.join(r, "Blender Foundation", "*", "blender.exe") for r in roots]
    if local:
        patterns += [os.path.join(local, "Programs", "Blender Foundation", "*", "blender.exe"),
                     os.path.join(local, "Microsoft", "WindowsApps", "blender*.exe")]
    patterns += [os.path.join(r, "Steam", "steamapps", "common", "Blender", "blender.exe") for r in roots]
    candidates = [p for pat in patterns for p in glob.glob(pat)]
    if not candidates:
        return None

    def version(path: str) -> tuple:
        m = re.search(r"(\d+)\.(\d+)", path)
        return (int(m.group(1)), int(m.group(2))) if m else (0, 0)

    return max(candidates, key=version)


def check_script(script: str) -> str | None:
    """Why the script may not run, or None if it's fine."""
    try:
        tree = ast.parse(script)
    except SyntaxError as err:
        return f"the script has a syntax error on line {err.lineno}: {err.msg}"
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            mods = [a.name for a in node.names]
        elif isinstance(node, ast.ImportFrom):
            mods = [node.module or ""]
        else:
            mods = []
        for mod in mods:
            if mod.split(".")[0] not in ALLOWED_MODULES:
                return f"importing {mod!r} isn't allowed (only {', '.join(sorted(ALLOWED_MODULES))})"
        if isinstance(node, ast.Name) and node.id in BLOCKED_NAMES:
            return f"{node.id}() isn't allowed in a model script"
        if isinstance(node, ast.Attribute):
            if node.attr in BLOCKED_ATTRS:
                return f"'.{node.attr}' isn't allowed: JARVIS saves, exports and renders the model itself"
            if node.attr.startswith("__"):
                return "names that start with __ aren't allowed"
        if isinstance(node, ast.Name) and node.id.startswith("__") and node.id != "__name__":
            return "names that start with __ aren't allowed"
    return None


def _model_dir(name: str) -> Path:
    folder = skills.output_dir() / "3D" / skills._safe_name(name, "")
    folder.mkdir(parents=True, exist_ok=True)
    return folder


def _next_version(folder: Path, stem: str) -> int:
    n = 1
    while (folder / f"{stem} v{n}.blend").exists():
        n += 1
    return n


def _summary(output: str) -> list[str]:
    """The lines worth showing the model: ours, and errors with their tracebacks."""
    keep, tb = [], False
    for line in output.splitlines():
        if line.startswith("JARVIS_") or "Error" in line or "error:" in line.lower():
            keep.append(line)
        elif line.startswith("Traceback"):
            tb = True
            keep.append(line)
        elif tb:
            keep.append(line)
            if line and not line.startswith((" ", "\t")):
                tb = False
    return keep[-40:]


def run(args: dict, *, blender: str | None = None, folder: Path | None = None,
        should_stop: Callable[[], bool] = lambda: False, opener=None,
        status: Callable[[str], None] = lambda t: None) -> tuple[str, dict | None]:
    """Runs one model script. Returns (text for the model, preview image block or None)."""
    name = str(args.get("name", "")).strip() or "Model"
    script = str(args.get("script", ""))
    if not script.strip():
        return "Error: the script is empty.", None
    problem = check_script(script)
    if problem:
        return f"Error: not run, because {problem}. Fix the script and run it again.", None
    blender = blender or find_blender()
    if not blender:
        return NOT_INSTALLED, None

    folder = Path(folder or _model_dir(name)).resolve()  # Blender runs in another folder
    folder.mkdir(parents=True, exist_ok=True)
    stem = skills._safe_name(name, "")
    v = _next_version(folder, stem)
    blend, glb, preview = (folder / f"{stem} v{v}.blend", folder / f"{stem} v{v}.glb",
                           folder / f"{stem} v{v} preview.png")
    work = Path(tempfile.mkdtemp(prefix="jarvis3d_"))
    user, wrapper = work / "model_script.py", work / "run.py"
    user.write_text(script, encoding="utf-8")
    (folder / f"{stem} v{v} script.py").write_text(script, encoding="utf-8")
    wrapper.write_text(WRAPPER.format(user=str(user), blend=str(blend), glb=str(glb),
                                      preview=str(preview)), encoding="utf-8")
    cmd = [blender, "--background", "--factory-startup", "--python-exit-code", "1",
           "--python", str(wrapper)]
    flags = getattr(subprocess, "CREATE_NO_WINDOW", 0) if sys.platform == "win32" else 0
    status(f"Building {name} in Blender (version {v})…")
    started = time.monotonic()
    try:
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, cwd=str(work),
                                text=True, encoding="utf-8", errors="replace", creationflags=flags)
    except OSError as err:
        return f"Error: couldn't start Blender ({err}).", None
    output = ""
    try:
        while True:
            try:
                output, _ = proc.communicate(timeout=1.0)
                break
            except subprocess.TimeoutExpired:
                if should_stop():
                    proc.kill()
                    proc.communicate()
                    return "Stopped by the user.", None
                if time.monotonic() - started > TIMEOUT:
                    proc.kill()
                    output, _ = proc.communicate()
                    return (f"Error: Blender took more than {TIMEOUT // 60} minutes and was stopped. "
                            "Use fewer subdivisions, particles or objects.", None)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    took = time.monotonic() - started
    lines = _summary(output)
    log.info("Blender run %s v%d: exit %s in %.0fs", name, v, proc.returncode, took)
    if proc.returncode != 0 or "JARVIS_DONE" not in output:
        detail = "\n".join(lines) or output[-2000:]
        return (f"Blender couldn't build it (exit code {proc.returncode}). Fix the script and run "
                f"it again. Blender said:\n{detail}", None)

    text = [f"Built version {v} in {took:.0f} s.", *[l for l in lines if l.startswith("JARVIS_")]]
    text.append(f"Saved: {blend} and {glb.name}" if glb.exists() else f"Saved: {blend}")
    image = None
    if preview.exists():
        image = {"type": "image", "source": {"type": "base64", "media_type": "image/png",
                                             "data": base64.b64encode(preview.read_bytes()).decode()}}
        text.append("The rendered preview is attached. Compare it with what the user asked for: "
                    "shape, proportions, materials, details. Improve the script and run it again "
                    "if it isn't right yet.")
    else:
        text.append("No preview could be rendered, but the model was saved.")
    if args.get("open"):
        try:
            (opener or skills._open)(blend)
            text.append("Opened it in Blender for the user.")
        except Exception as err:
            text.append(f"Couldn't open it in Blender ({err}).")
    return "\n".join(text), image
