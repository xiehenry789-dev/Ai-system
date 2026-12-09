"""Long tasks: a plan JARVIS keeps for big jobs, shown to the user, that lets it keep going.

The model calls the task_plan tool with its steps and marks them done as it goes. While steps are
left, the agent gives it more steps instead of stopping at the usual limit, up to a hard cap.
"""

from __future__ import annotations

from dataclasses import dataclass, field

MAX_EXTENSIONS = 3  # a big task may run up to 4x the usual number of steps

DESCRIPTION = (
    "Keep a plan for a big task (building something, a long document, a multi-part job). Call it "
    "at the start with every step, then again whenever you finish a step (mark it done) or the "
    "plan changes. Always send the whole list. While steps are left, you get extra steps to keep "
    "working instead of stopping, so work through the plan without asking the user to say "
    "'continue'. The user sees the plan. Don't use it for quick tasks."
)
SCHEMA = {
    "type": "object",
    "properties": {
        "steps": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {
                    "text": {"type": "string", "description": "The step, in a few words."},
                    "done": {"type": "boolean"},
                },
                "required": ["text"],
            },
        },
    },
    "required": ["steps"],
}


@dataclass
class Plan:
    steps: list[dict] = field(default_factory=list)
    extensions: int = 0

    def reset(self) -> None:
        self.steps = []
        self.extensions = 0

    @property
    def unfinished(self) -> bool:
        return any(not s["done"] for s in self.steps)

    def current(self) -> tuple[int, dict] | None:
        for i, s in enumerate(self.steps):
            if not s["done"]:
                return i, s
        return None

    def update(self, args: dict) -> str:
        raw = args.get("steps")
        if not isinstance(raw, list) or not raw:
            return "Error: give the plan as a list of steps, each {\"text\", \"done\"}."
        steps = []
        for item in raw[:30]:
            if isinstance(item, str):
                item = {"text": item}
            if isinstance(item, dict) and str(item.get("text", "")).strip():
                steps.append({"text": str(item["text"]).strip()[:120], "done": bool(item.get("done"))})
        if not steps:
            return "Error: the steps had no text."
        self.steps = steps
        now = self.current()
        if now is None:
            return "Plan updated: every step is done. Finish with your final answer."
        return f"Plan saved. Now on step {now[0] + 1} of {len(steps)}: {now[1]['text']}"

    def show(self) -> str:
        """The plan as the user sees it in the chat."""
        lines = []
        now = self.current()
        for i, s in enumerate(self.steps):
            mark = "✓" if s["done"] else ("▸" if now and now[0] == i else "○")
            lines.append(f"    {mark} {s['text']}")
        return "\n".join(lines)

    def status(self) -> str:
        now = self.current()
        if now is None:
            return "Finishing up…"
        return f"Step {now[0] + 1} of {len(self.steps)}: {now[1]['text']}"

    def should_extend(self) -> bool:
        """Called near the step limit: whether to give the task another round of steps."""
        if self.unfinished and self.extensions < MAX_EXTENSIONS:
            self.extensions += 1
            return True
        return False
