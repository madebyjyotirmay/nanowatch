"""Scores a GGUF model on held-out requests, with and without the grammar.

Runs llama-server greedily, then checks every answer with the Watch's own parser. Answers that were
cut off count as failures.
"""
import argparse
import json
import socket
import subprocess
import time
import urllib.request
from collections import Counter, defaultdict

from common import ROOT, check

MAX_TOKENS = 128


def flat(node):
    for child in node["children"]:
        yield child
        yield from flat(child)


def facts(root):
    """What has to be right for the screen to work: components, numbers and list items, not label wording."""
    out = []
    for node in flat(root):
        v = node["values"]
        if node["type"] == "Timer": out.append(("Timer", v["seconds"]))
        elif node["type"] == "Counter": out.append(("Counter", v["initial"], v["target"]))
        elif node["type"] == "Checklist": out.append(("Checklist", *[i.lower() for i in v["items"]]))
        elif node["type"] == "Unsupported": out.append(("Unsupported",))
    return out


def shape(root): return (root["type"], *[shape(c) for c in root["children"]])
def full(root): return json.dumps(root, sort_keys=True).lower()


def score(report, expected, stopped):
    got, want = report.get("root") or {"type": "", "children": [], "values": {}}, expected["root"]
    texts_only = not facts(want)
    kinds = lambda r: Counter(f[0] for f in facts(r)) if not texts_only else Counter(n["type"] for n in flat(r))
    selection = kinds(got) == kinds(want)
    parameters = facts(got) == facts(want) if not texts_only else full(got) == full(want)
    syntax = stopped and not {"truncated", "noRoot"} & set(report["errors"])
    valid = stopped and report["valid"]
    return {"syntax": syntax, "schema": valid, "components": selection, "parameters": parameters,
            "composition": shape(got) == shape(want), "success": valid and parameters, "exact": valid and full(got) == full(want)}


class Server:
    def __init__(self, model):
        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            self.port = s.getsockname()[1]
        self.process = subprocess.Popen(["llama-server", "-m", model, "--port", str(self.port), "--host", "127.0.0.1", "-c", "4096", "-np", "4", "--no-webui"],
                                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(300):
            try:
                if self.call("/health", None)["status"] == "ok": return
            except OSError: time.sleep(0.2)
            if self.process.poll() is not None: break
        self.process.kill()
        raise SystemExit("llama-server didn't start")

    def call(self, path, body):
        request = urllib.request.Request(f"http://127.0.0.1:{self.port}{path}", json.dumps(body).encode() if body else None, {"Content-Type": "application/json"})
        return json.load(urllib.request.urlopen(request, timeout=120))

    def __enter__(self): return self
    def __exit__(self, *_): self.process.terminate(); self.process.wait()


def prompt(messages):
    """SmolLM2's chat format, written out so the Watch and this script send the same tokens."""
    return "".join(f"<|im_start|>{m['role']}\n{m['content']}<|im_end|>\n" for m in messages if m["role"] != "assistant") + "<|im_start|>assistant\n"


def run(model, rows, grammar):
    from concurrent.futures import ThreadPoolExecutor
    def ask(row):
        body = {"prompt": prompt(row["messages"]), "temperature": 0, "n_predict": MAX_TOKENS, "cache_prompt": False, "stop": ["<|im_end|>"]}
        if grammar: body["grammar"] = grammar
        return server.call("/completion", body)
    with Server(model) as server, ThreadPoolExecutor(4) as pool:
        answers = list(pool.map(ask, rows))
    reports, expected = check([a["content"] for a in answers]), check([r["messages"][2]["content"] for r in rows])
    results = []
    for row, answer, report, want in zip(rows, answers, reports, expected):
        stopped = answer["stop_type"] != "limit"
        results.append({"category": row["category"], "user": row["messages"][1]["content"], "want": row["messages"][2]["content"], "got": answer["content"],
                        "errors": report["errors"], "truncated": not stopped, "prompt_tokens": answer["tokens_evaluated"], "tokens": answer["tokens_predicted"],
                        **score(report, want, stopped)})
    return results


METRICS = ["syntax", "schema", "components", "parameters", "composition", "success", "exact"]


def summary(results):
    rate = lambda rows: {m: round(100 * sum(r[m] for r in rows) / len(rows), 1) for m in METRICS}
    groups = defaultdict(list)
    for r in results: groups[r["category"]].append(r)
    return {"count": len(results), **rate(results), "truncated": sum(r["truncated"] for r in results),
            "longest_prompt": max(r["prompt_tokens"] for r in results), "longest_output": max(r["tokens"] for r in results),
            "success_by_category": {k: rate(v)["success"] for k, v in sorted(groups.items())}}


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--model", required=True)
    args.add_argument("--name", required=True)
    args.add_argument("--data", nargs="+", default=["test", "realistic"])
    args.add_argument("--modes", nargs="+", default=["free", "grammar"])
    args = args.parse_args()
    grammar = (ROOT / "grammar/openui.gbnf").read_text()
    for data in args.data:
        rows = [json.loads(line) for line in (ROOT / f"data/{data}.jsonl").read_text().splitlines()]
        for mode in args.modes:
            results = run(args.model, rows, grammar if mode == "grammar" else None)
            report = {"model": args.name, "data": data, "mode": mode, **summary(results)}
            print(json.dumps(report))
            (ROOT / "benchmarks" / f"{args.name}-{data}-{mode}.json").write_text(json.dumps({**report, "results": results}, indent=1, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
