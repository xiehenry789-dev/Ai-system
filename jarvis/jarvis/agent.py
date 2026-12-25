"""The JARVIS agent loop: send the conversation to Claude, run the computer actions it asks
for on this machine, and stop for the user's confirmation before consequential actions."""

from __future__ import annotations

import threading
from dataclasses import dataclass, field
from typing import Any, Callable

import anthropic
import pyautogui

from . import alpaca, blender3d, chess_engine, files, knowledge, memory as memory_mod, skills, tasks
from .computer import Computer, ComputerError, describe_action
from .guidance import WRAP_UP_STEPS, Watcher, image_fingerprint, plain_lookup, plain_step, task_context
from .prompt import SYSTEM_PROMPT
from .takeover import TakenOver

MODEL = "claude-fable-5-2"
# Models that return their progress notes between tool calls (thinking display "updates"), and
# models that can retry a declined request on another model server-side. Others, such as Claude
# Haiku 5.5, get readable thinking summaries and no fallback.
UPDATES_MODELS = ("claude-opus-5-5", "claude-sonnet-5-5", "claude-fable-5", "claude-mythos-5")
FALLBACK_MODELS = ("claude-opus-5-5", "claude-opus-5", "claude-sonnet-5-5", "claude-fable-5-1",
                   "claude-fable-5-2")


def request_options(model: str) -> dict:
    """The model-specific parts of a request, so any current Claude model works."""
    betas = ["context-management-2025-06-27"]  # server-side clearing of old screenshots
    options: dict = {}
    if model.startswith(UPDATES_MODELS):
        betas.append("thinking-display-updates-2026-08-18")
        options["thinking"] = {"type": "adaptive", "display": "updates"}
    else:
        options["thinking"] = {"type": "adaptive", "display": "summarized"}
    if model in FALLBACK_MODELS:
        betas.append("server-side-fallback-2026-07-01")
        options["fallbacks"] = "default"
    options["betas"] = betas
    return options

NOT_EXECUTED = "Not executed: an earlier computer action in this turn failed."

CONFIRM_TOOL = {
    "name": "confirm_with_user",
    "description": (
        "Ask the user to approve one specific consequential action before you take it: sending, "
        "posting, paying, ordering, booking, deleting, overwriting, submitting a form, accepting "
        "terms, installing, granting permissions, sharing personal information, or changing "
        "security, privacy or account settings. Call it just before the committing click or key "
        "press. Returns 'approved' or 'denied' (with any note from the user). On 'denied', do not "
        "take the action."
    ),
    "input_schema": {
        "type": "object",
        "properties": {
            "action": {
                "type": "string",
                "description": "Exactly what will happen, e.g. 'Send the email to sam@example.com with subject \"Notes\"'.",
            },
            "details": {
                "type": "string",
                "description": "Key details the user should check: recipient, amount, date, file name, final text.",
            },
        },
        "required": ["action", "details"],
        "additionalProperties": False,
    },
    "strict": True,
}

RESEARCH_TOOL = {
    "name": "research",
    "description": knowledge.DESCRIPTION,
    "input_schema": {**knowledge.SCHEMA, "additionalProperties": False},
}

MEMORY_TOOL = {
    "name": "memory",
    "description": memory_mod.DESCRIPTION,
    "input_schema": {**memory_mod.SCHEMA, "additionalProperties": False},
}

SKILL_TOOL = {
    "name": "use_skill",
    "description": skills.DESCRIPTION_USE,
    "input_schema": {**skills.SCHEMA_USE, "additionalProperties": False},
}
SAVE_TOOL = {
    "name": "save_file",
    "description": skills.DESCRIPTION_SAVE,
    "input_schema": {**skills.SCHEMA_SAVE, "additionalProperties": False},
}

CHESS_TOOL = {
    "name": "play_chess",
    "description": skills.DESCRIPTION_CHESS,
    "input_schema": {**skills.SCHEMA_CHESS, "additionalProperties": False},
}
ENGINE_TOOL = {
    "name": "chess_engine",
    "description": chess_engine.DESCRIPTION,
    "input_schema": {**chess_engine.SCHEMA, "additionalProperties": False},
}

BLENDER_TOOL = {
    "name": "blender",
    "description": blender3d.DESCRIPTION,
    "input_schema": {**blender3d.SCHEMA, "additionalProperties": False},
}
ALPACA_TOOL = {
    "name": "alpaca",
    "description": alpaca.DESCRIPTION,
    "input_schema": {**alpaca.SCHEMA, "additionalProperties": False},
}
PLAN_TOOL = {
    "name": "task_plan",
    "description": tasks.DESCRIPTION,
    "input_schema": tasks.SCHEMA,
}

TOOLS: list[dict] = [
    {"type": "computer_toolset_20260801"},
    CONFIRM_TOOL,
    RESEARCH_TOOL,
    SKILL_TOOL,
    SAVE_TOOL,
    CHESS_TOOL,
    ENGINE_TOOL,
    BLENDER_TOOL,
    PLAN_TOOL,
    ALPACA_TOOL,
]

CONTEXT_MANAGEMENT = {
    "edits": [
        {
            "type": "clear_tool_uses_20250919",
            "trigger": {"type": "input_tokens", "value": 120_000},
            "keep": {"type": "tool_uses", "value": 8},
            "exclude_tools": ["confirm_with_user"],
        }
    ]
}


class Stopped(Exception):
    """The user pressed Stop."""


@dataclass
class UI:
    """How the agent talks to the person at the keyboard. The CLI supplies these."""

    say: Callable[[str], None]  # streamed assistant text
    note: Callable[[str], None]  # progress notes and action log lines
    confirm: Callable[[str, str], tuple[bool, str]]  # (action, details) -> (approved, note)
    approve_action: Callable[[str], bool] | None = None  # set in step-by-step mode
    status: Callable[[str], None] | None = None  # one short line: what JARVIS is doing right now
    app_action: Callable[[str, dict], str] | None = None  # asks the app to do something (open chess)
    # Gives the user the screen for one step that must be theirs (a "your turn" box); waits until
    # they press Done (True) or Stop (False). (what to do, extra detail) -> (done, note)
    hand_over: Callable[[str, str], tuple[bool, str]] | None = None

    def doing(self, text: str) -> None:
        """Show what JARVIS is doing now, in plain words, in the chat and the status bar."""
        self.note(f"  {text}")
        if self.status:
            self.status(text)


def wait_for_mouse(ui: UI, computer: Computer, stop_event: threading.Event, err: Exception) -> str:
    """You moved the mouse during a task: JARVIS waits until you let go, then looks again."""
    ui.doing("You've got the mouse. I'll carry on when you let go…")
    if not computer.takeover.wait_until_free(stop_event.is_set):
        stop_event.set()
        return f"{err} They kept using it, so the task was stopped."
    return f"{err} They have let go of it now. Look at the screen again before you go on."


def run_plan_tool(ui: UI, plan: tasks.Plan, args: dict) -> str:
    """task_plan: keeps the plan for a big job and shows it to the user."""
    value = plan.update(args)
    if not value.startswith("Error"):
        ui.note("  Plan:\n" + plan.show())
        ui.doing(plan.status())
    return value


def run_blender_tool(ui: UI, args: dict, stop_event: threading.Event) -> tuple[str, dict | None]:
    """blender: builds a 3D model. Returns (text, rendered preview image block or None)."""
    text, image = blender3d.run(args, should_stop=stop_event.is_set, status=ui.doing)
    ui.note(f"  🧊 {text.splitlines()[0]}")
    return text, image


def extend_for_plan(ui: UI, plan: tasks.Plan, watcher: Watcher, step: int, limit: int,
                    per_round: int, wrap_up: int) -> int:
    """Near the step limit of a big task with steps left, give it another round of steps."""
    if limit - step <= wrap_up + 1 and plan.should_extend():
        limit += per_round
        watcher.max_steps = limit
        ui.note(f"  Big task: keeping going (round {plan.extensions + 1}), {plan.status().lower()}")
    return limit


ALPACA_STEPS = {"status": "Checking the Alpaca setup…", "hand_over": "Your turn on the Alpaca page…",
                "type_password": "Typing the Alpaca password (kept on this computer)…",
                "save_key": "Saving the Alpaca paper key in Credential Manager…",
                "check": "Testing the Alpaca paper keys…", "account": "Checking the paper account…",
                "positions": "Checking paper positions…", "orders": "Checking open paper orders…",
                "place_order": "Preparing a paper order…", "cancel_order": "Cancelling a paper order…"}


def run_alpaca_tool(ui: UI, args: dict) -> str:
    """alpaca: paper trading setup and paper trades. Secrets never come back in the result."""
    ui.doing(ALPACA_STEPS.get(str(args.get("action")), "Working on Alpaca paper trading…"))
    value = alpaca.run(args, confirm=ui.confirm, hand_over=ui.hand_over,
                       type_text=lambda t: pyautogui.write(t, interval=0.02))
    ui.note(f"  📈 {value.splitlines()[0]}")
    return value


def run_chess_tool(ui: UI, name: str, args: dict) -> str:
    if name == "chess_engine":
        ui.doing("Working out the best chess move…")
        return chess_engine.run(args)
    if not ui.app_action:
        return "Error: the chess board is only available in the JARVIS desktop app."
    ui.doing("Opening the JARVIS chess board…")
    return ui.app_action("play_chess", args)


@dataclass
class Jarvis:
    ui: UI
    model: str = MODEL
    effort: str = "medium"
    max_steps: int = 60
    client: anthropic.Anthropic = field(default_factory=anthropic.Anthropic)
    computer: Computer = field(default_factory=Computer)
    messages: list[dict] = field(default_factory=list)
    stop_event: threading.Event = field(default_factory=threading.Event)
    watcher: Watcher = field(default_factory=Watcher)
    acted_since_screenshot: bool = False
    aside: str | None = None  # what watch mode last said, so "yes, do it" makes sense
    memory: Any = None  # memory.Memory, or None when memory is off
    media_key: str | None = None  # a Gemini key, for videos and audio
    plan: tasks.Plan = field(default_factory=tasks.Plan)  # the plan of a big task

    def ask_once(self, system: str, text: str, images: list[dict]) -> str:
        """One request outside the conversation, without tools (watch mode, daily report)."""
        response = self.client.beta.messages.create(
            model=self.model,
            max_tokens=8000,
            system=system,
            messages=[{"role": "user", "content": [*images, {"type": "text", "text": text}]}],
            output_config={"effort": "low"},
            **request_options(self.model),
        )
        if response.stop_reason == "refusal":
            return ""
        return "".join(b.text for b in response.content if b.type == "text")

    # ---- one model request ---------------------------------------------------------------

    def _request(self):
        with self.client.beta.messages.stream(
            model=self.model,
            max_tokens=64_000,
            system=SYSTEM_PROMPT,
            tools=TOOLS + ([MEMORY_TOOL] if self.memory else []),
            messages=self.messages,
            output_config={"effort": self.effort},
            context_management=CONTEXT_MANAGEMENT,
            cache_control={"type": "ephemeral"},
            **request_options(self.model),
        ) as stream:
            started_text = False
            for event in stream:
                if event.type == "content_block_delta" and event.delta.type == "text_delta":
                    started_text = True
                    self.ui.say(event.delta.text)
                elif event.type == "content_block_stop" and started_text:
                    self.ui.say("\n")
                    started_text = False
            return stream.get_final_message()

    # ---- running the tool calls --------------------------------------------------------

    def _run_tools(self, content: list[Any]) -> list[dict]:
        results: list[dict] = []
        failed = False
        stopped = False
        for block in content:
            if block.type != "tool_use":
                continue
            toolset = getattr(block, "toolset_name", None)
            result: dict = {"type": "tool_result", "tool_use_id": block.id}
            if toolset:
                result["toolset_name"] = toolset

            if toolset == "computer":
                if self.stop_event.is_set():
                    stopped = True
                if failed or stopped:
                    result.update(
                        content=NOT_EXECUTED if failed else "Not executed: the user stopped this action.",
                        is_error=True,
                    )
                else:
                    desc = describe_action(block.name, block.input)
                    if self.ui.approve_action and block.name not in ("screenshot", "zoom", "cursor_position") \
                            and not self.ui.approve_action(desc):
                        stopped = True
                        result.update(content="The user declined this action. Stop and ask them how to proceed.", is_error=True)
                    else:
                        self.ui.doing(plain_step(block.name, block.input))
                        self.watcher.action(block.name, block.input)
                        try:
                            value = self.computer.run(block.name, block.input)
                            result["content"] = value
                            if block.name == "screenshot":
                                self.watcher.screen(image_fingerprint(value), self.acted_since_screenshot)
                                self.acted_since_screenshot = False
                            elif block.name not in ("zoom", "cursor_position", "wait"):
                                self.acted_since_screenshot = True
                        except pyautogui.FailSafeException:
                            raise
                        except TakenOver as err:
                            failed = True
                            result.update(content=wait_for_mouse(self.ui, self.computer, self.stop_event, err),
                                          is_error=True)
                        except (ComputerError, ValueError, TypeError) as err:
                            failed = True
                            result.update(content=f"Error: {err}", is_error=True)
                            self.ui.note(f"    ✗ {err}")
                        except Exception as err:  # display locked, permission missing, etc.
                            failed = True
                            result.update(content=f"Error: {type(err).__name__}: {err}", is_error=True)
            elif block.name == "confirm_with_user":
                inp = block.input if isinstance(block.input, dict) else {}
                approved, note = self.ui.confirm(str(inp.get("action", "")), str(inp.get("details", "")))
                verdict = "approved" if approved else "denied"
                result["content"] = verdict + (f". User note: {note}" if note else "")
            elif block.name == "research":
                inp = block.input if isinstance(block.input, dict) else {}
                self.ui.doing(plain_lookup(inp))
                result["content"] = knowledge.run(inp)
            elif block.name == "use_skill":
                inp = block.input if isinstance(block.input, dict) else {}
                self.ui.doing(f"Using my {inp.get('name', '')} skill…")
                result["content"] = skills.use_skill(inp)
            elif block.name == "save_file":
                inp = block.input if isinstance(block.input, dict) else {}
                self.ui.doing(f"Saving {inp.get('name', 'a file')}…")
                result["content"] = skills.save_file(inp)
                self.ui.note(f"  💾 {result['content']}")
            elif block.name in ("play_chess", "chess_engine"):
                inp = block.input if isinstance(block.input, dict) else {}
                result["content"] = run_chess_tool(self.ui, block.name, inp)
            elif block.name == "task_plan":
                inp = block.input if isinstance(block.input, dict) else {}
                result["content"] = run_plan_tool(self.ui, self.plan, inp)
            elif block.name == "blender":
                inp = block.input if isinstance(block.input, dict) else {}
                text, image = run_blender_tool(self.ui, inp, self.stop_event)
                result["content"] = [{"type": "text", "text": text}] + ([image] if image else [])
            elif block.name == "alpaca":
                inp = block.input if isinstance(block.input, dict) else {}
                result["content"] = run_alpaca_tool(self.ui, inp)
            elif block.name == "memory" and self.memory:
                inp = block.input if isinstance(block.input, dict) else {}
                result["content"] = self.memory.run(inp)
                self.ui.note(f"  🧠 {result['content']}")
            else:
                result.update(content=f"Unknown tool {block.name!r}.", is_error=True)
            results.append(result)
        if any(getattr(b, "toolset_name", None) == "computer" for b in content if b.type == "tool_use"):
            self.watcher.step_result(failed)
        return results

    # ---- one user turn -------------------------------------------------------------------

    def handle(self, user_text: str, attachments: list | None = None) -> None:
        self.stop_event.clear()
        attached: list[dict] = []
        if attachments:
            attached, problems = files.prepare(attachments, user_text, pdf_native=True,
                                               media_key=self.media_key, status=self.ui.doing)
            for problem in problems:
                self.ui.note(f"  ✗ {problem}")
            if self.stop_event.is_set():
                raise Stopped()
        self.watcher.max_steps = self.max_steps
        self.watcher.start_task()
        self.acted_since_screenshot = True  # the first screenshot is compared with nothing
        remembered = self.memory.note() if (self.memory and not self.messages) else ""
        user_text = f"{user_text}\n\n{task_context(self.aside)}" + (f"\n\n{remembered}" if remembered else "")
        self.aside = None
        last = self.messages[-1] if self.messages else None
        if last and last["role"] == "user" and isinstance(last["content"], list):
            # After an interruption the last turn holds tool results: add the text to it.
            last["content"].extend([{"type": "text", "text": user_text}, *attached])
        elif attached:
            self.messages.append({"role": "user", "content": [{"type": "text", "text": user_text}, *attached]})
        else:
            self.messages.append({"role": "user", "content": user_text})
        if not self.plan.unfinished:
            self.plan.reset()
        self.plan.extensions = 0
        limit, step = self.max_steps, -1
        while step + 1 < limit:
            step += 1
            limit = extend_for_plan(self.ui, self.plan, self.watcher, step, limit, self.max_steps,
                                    WRAP_UP_STEPS)
            if self.stop_event.is_set():
                raise Stopped()
            response = self._request()
            # Append the full content (thinking blocks included) unchanged.
            self.messages.append({"role": "assistant", "content": response.content})

            for block in response.content:
                if block.type == "thinking" and getattr(block, "thinking", ""):
                    self.ui.doing(block.thinking.strip())
                elif block.type == "fallback":
                    self.ui.note(f"  (answered by {block.to.model} after a decline)")

            if response.stop_reason == "refusal":
                self.ui.note("JARVIS declined this request.")
                self._close_open_tool_calls(response.content, "Not executed: the request was declined.")
                return
            if response.stop_reason == "max_tokens":
                self.ui.note("The reply hit the length limit; nothing from it was run.")
                self._close_open_tool_calls(response.content, "Not executed: the reply was cut off.")
                return
            if response.stop_reason != "tool_use":
                return

            results = self._run_tools(response.content)
            self.watcher.step(step + 1)
            notes = self.watcher.take_notes()
            # A text block after the tool results reaches the model with them, at no extra request.
            self.messages.append({"role": "user", "content": results + (
                [{"type": "text", "text": notes}] if notes else [])})
            if self.stop_event.is_set():
                raise Stopped()
        self.ui.note(f"Stopped after {limit} steps. Say 'continue' to keep going.")

    def _close_open_tool_calls(self, content: list[Any], reason: str) -> None:
        """Answer any tool calls left in the last turn so the next request is valid."""
        results = []
        for block in content:
            if block.type == "tool_use":
                r = {"type": "tool_result", "tool_use_id": block.id, "content": reason, "is_error": True}
                if getattr(block, "toolset_name", None):
                    r["toolset_name"] = block.toolset_name
                results.append(r)
        if results:
            self.messages.append({"role": "user", "content": results})

    def interrupted(self) -> None:
        """After Ctrl+C mid-turn, make the history valid again."""
        last = self.messages[-1] if self.messages else None
        if last and last["role"] == "user" and (isinstance(last["content"], str) or not any(
                isinstance(b, dict) and b.get("type") == "tool_result" for b in last["content"])):
            self.messages.pop()  # no reply yet: drop the unanswered request
        elif self.messages and self.messages[-1]["role"] == "assistant":
            self._close_open_tool_calls(self.messages[-1]["content"], "Not executed: the user interrupted.")

