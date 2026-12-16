"""Checks the grammar against every reference program, and against programs it must refuse.

The grammar has no recursion, so it can be turned into one regular expression.
"""
import json
import re

from common import ROOT, SCHEMA
from generate_grammar import integers

TOKEN = re.compile(r'"(?:\\.|[^"\\])*"|\[(?:\\.|[^\]\\])*\]|[a-z][a-z0-9-]*|\{\d+,\d+\}|[()|]')


def to_regex(text):
    rules = dict(line.split(" ::= ", 1) for line in text.splitlines() if " ::= " in line)
    def expand(body):
        out = []
        for token in TOKEN.findall(body):
            if token[0] == '"': out.append(re.escape(json.loads(token)))
            elif token[0].isalpha(): out.append(f"(?:{expand(rules[token])})")
            elif token == "(": out.append("(?:")
            else: out.append(token)
        return "".join(out)
    return re.compile(expand(rules["root"]))


def main():
    grammar = (ROOT / "grammar/openui.gbnf").read_text()
    assert f"components.json {SCHEMA['version']} " in grammar, "The grammar is out of date"
    accepts, count = to_regex(grammar).fullmatch, 0
    for name in ("train", "valid", "test", "realistic"):
        for line in (ROOT / f"data/{name}.jsonl").read_text().splitlines():
            program = json.loads(line)["messages"][2]["content"]
            assert accepts(program), program
            count += 1
    good = 'root = Stack([a])\na = Timer("Rest", 86400)'
    assert accepts(good)
    for bad in [good.replace("86400", "86401"), good.replace("86400", "0"), good.replace("86400", "060"), good.replace("Timer", "Map"),
                good.replace("[a]", "[a, b]"), good.replace("Rest", ""), good.replace("Rest", " "), good + "\n", good.replace(", 86400", "")]:
        assert not accepts(bad), bad
    for low, high in [(0, 9999), (1, 86400), (7, 123), (10, 10), (1, 50), (100, 250)]:
        match = re.compile(integers(low, high).replace(" | ", "|").replace(" ", "").replace('"', "")).fullmatch
        assert all(bool(match(str(n))) == (low <= n <= high) for n in range(100000)), (low, high)
    print(f"The grammar accepts all {count} reference programs and refuses the bad ones.")


if __name__ == "__main__":
    main()
