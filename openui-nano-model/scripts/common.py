"""Shared by the dataset, grammar and evaluation scripts."""
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCHEMA = json.loads((ROOT / "schema/components.json").read_text())
CHECKER = ROOT.parent / "openui-watch/.build/release/openui-watch-check"

# The production prompt. The Watch app uses the same text (runtime/Sources/NanoModel/Prompt.swift).
SYSTEM = "Write OpenUI Lang for Apple Watch."


def model_components():
    return [c for c in SCHEMA["components"] if c.get("model")]


def user_message(request, program=None):
    """A change request carries the current program, a new request stands alone."""
    return f"{program}\n\n{request}" if program else request


def literal(value):
    if isinstance(value, (list, tuple)):
        return "[" + ", ".join(literal(v) for v in value) + "]"
    if isinstance(value, str):
        assert not set(value) & set('"\\\n'), value
        return f'"{value}"'
    return str(value)


def render(components):
    """Components as (type, args...) tuples. Children of a Row are written inside it."""
    def call(component):
        kind, *args = component
        if kind == "Row":
            return "Row([" + ", ".join(call(c) for c in args[0]) + "])"
        return f"{kind}({', '.join(literal(a) for a in args)})"

    names = "abcdefghijklmnop"[: len(components)]
    lines = [f"root = Stack([{', '.join(names)}])"]
    return "\n".join(lines + [f"{n} = {call(c)}" for n, c in zip(names, components)])


def check(programs):
    """Runs programs through the Watch's own parser and validator."""
    if not CHECKER.exists():
        raise SystemExit("Build the checker first: (cd ../openui-watch && swift build -c release --product openui-watch-check)")
    result = subprocess.run([CHECKER], input="".join(json.dumps(p) + "\n" for p in programs),
                            capture_output=True, text=True, check=True)
    reports = [json.loads(line) for line in result.stdout.splitlines()]
    assert len(reports) == len(programs)
    return reports
