"""Writes grammar/openui.gbnf from schema/components.json.

The grammar allows exactly the programs the training data uses: `root = Stack([a, b])`, then each
name declared once, in order. So names always resolve and nothing can refer to itself.
"""
from common import ROOT, SCHEMA, model_components

NAMES = "abcdefghijklmnop"


def integers(low, high):
    """Alternatives that match the whole numbers low...high, without leading zeros."""
    def same_length(a, b):
        if not a: return [""]
        if a == "0" * len(a) and b == "9" * len(b): return ["[0-9]" * len(a)]
        if a[0] == b[0]: return [f'"{a[0]}" {rest}'.strip() for rest in same_length(a[1:], b[1:])]
        n, (first, last), out = len(a) - 1, (int(a[0]), int(b[0])), []
        if a[1:] != "0" * n:
            out += [f'"{first}" {rest}' for rest in same_length(a[1:], "9" * n)]
            first += 1
        tail = []
        if b[1:] != "9" * n:
            tail = [f'"{last}" {rest}'.strip() for rest in same_length("0" * n, b[1:])]
            last -= 1
        if first <= last: out.append((f"[{first}-{last}]" if first < last else f'"{first}"') + " [0-9]" * n)
        return out + tail

    out = []
    for length in range(len(str(low)), len(str(high)) + 1):
        a = max(low, 10 ** (length - 1) if length > 1 else 0)
        b = min(high, 10 ** length - 1)
        if a <= b: out += same_length(str(a), str(b))
    return " | ".join(dict.fromkeys(out))


def build():
    limits, components = SCHEMA["limits"], model_components()
    containers = [c for c in components if any(p["type"] == "components" for p in c["props"])]
    leaves = [c for c in components if c not in containers]
    inner = [c for c in containers if c["name"] != SCHEMA["root"]]
    lines = [f"# Generated from components.json {SCHEMA['version']} by scripts/generate_grammar.py. Don't edit."]

    # One alternative per number of children, so every name in root has its declaration.
    most = min(limits["components"] - 1, 8)
    shapes = []
    for n in range(1, most + 1):
        names = NAMES[:n]
        shapes.append(f'"{SCHEMA["root"].join(["root = ", "(["])}{", ".join(names)}])" ' + " ".join(f'"\\n{x} = " item' for x in names))
    lines += ["root ::= " + " | ".join(f"shape{i}" for i in range(1, most + 1))]
    lines += [f"shape{i} ::= {shape}" for i, shape in enumerate(shapes, 1)]
    lines += ["item ::= leaf | " + " | ".join(c["name"].lower() for c in inner) if inner else "item ::= leaf"]
    lines += ["leaf ::= " + " | ".join(c["name"].lower() for c in leaves)]

    for component in inner + leaves:
        rule, args = component["name"].lower(), []
        for prop in component["props"]:
            name = f"{rule}-{prop['name']}"
            match prop["type"]:
                case "string": args.append("string")
                case "integer":
                    lines.append(f"{name} ::= {integers(int(prop['minimum']), int(prop['maximum']))}")
                    args.append(name)
                case "strings":
                    args.append(f'"[" string (", " string){{{prop.get("minItems", 1) - 1},{prop["maxItems"] - 1}}} "]"')
                case "components":
                    args.append(f'"[" leaf (", " leaf){{1,{prop["maxItems"] - 1}}} "]"')
                case other: raise SystemExit(f"No grammar for {other} yet ({component['name']}.{prop['name']})")
        lines.append(f'{rule} ::= "{component["name"]}(" ' + ' ", " '.join(args) + ' ")"')
    # No quotes, backslashes or line breaks, and not only spaces.
    lines.append(f'string ::= "\\"" [^"\\\\\\x00-\\x20] [^"\\\\\\x00-\\x1F]{{0,{limits["textLength"] - 1}}} "\\""')
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    (ROOT / "grammar/openui.gbnf").write_text(build())
