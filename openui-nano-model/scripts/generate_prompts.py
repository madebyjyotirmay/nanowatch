"""Writes data/{train,valid,test}.jsonl: 3,000 requests with the programs that answer them.

Wording comes from templates in this file, not from another model, so no provider's terms apply.
Every program goes through the Watch's own parser before it is kept.
"""
import argparse
import hashlib
import json
import random
import re
from collections import Counter, defaultdict

from common import ROOT, SCHEMA, SYSTEM, check, render, user_message
from generate_trees import COUNT_TIMED, COUNTS, EXERCISES, HOLDS, LISTS, NOTES, PAIRS, TIMED, UNSUPPORTED

SIZES = {"composition": 900, "single": 750, "numbers": 450, "variation": 300, "modification": 300, "unsupported": 300}
ONES = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
TENS = "x x twenty thirty forty fifty sixty seventy eighty ninety".split()
UNSUPPORTED_MESSAGE = "I can't do {} here. Try a timer, counter or checklist."


def words(n):
    if n < 20: return ONES[n]
    if n < 100: return TENS[n // 10] + ("" if n % 10 == 0 else "-" + ONES[n % 10])
    if n % 100 == 0 and n < 1000: return ONES[n // 100] + " hundred"
    return str(n)


def title(text): return text[0].upper() + text[1:]


class Writer:
    def __init__(self, rng): self.rng = rng
    def pick(self, *options): return self.rng.choice(options)
    def number(self, n, spoken=0.35): return words(n) if self.rng.random() < spoken else str(n)

    def seconds(self, kind="any"):
        r = self.rng
        short, medium = [10, 15, 20, 30, 40, 45, 60, 75, 90, 120, 150, 180], [m * 60 for m in range(1, 61)]
        if kind == "rest": return r.choice(short)
        if kind == "odd": return r.choice([r.randrange(1, 60) * 60 + r.choice([0, 15, 30, 45]), r.randrange(5, 600, 5), r.randrange(1, 13) * 1800,
                                           r.randrange(1, 4) * 3600 + r.choice([0, 5, 10, 15, 20, 30, 45]) * 60])
        return r.choice(short + medium + [s * 300 for s in range(1, 13)] * 2 + [5400, 7200])

    def duration(self, s, noun=False):
        """A spoken duration. With `noun`, the form used before one: "5 minute"."""
        r, (h, rest) = self.rng, divmod(s, 3600)
        m, sec = divmod(rest, 60)
        unit = lambda n, name: f"{self.number(n)} {name}{'' if noun or n == 1 else 's'}"
        options = []
        if s < 120 or (s < 600 and s % 60): options += [unit(s, "second"), f"{s} sec", f"{s}s"]
        if sec == 0 and s <= 7200: options += [unit(s // 60, "minute")] * 3 + [f"{s // 60} min"]
        if h and rest == 0: options += [unit(h, "hour")] * 3
        if not noun:
            if h and m and not sec: options += [f"{unit(h, 'hour')} and {unit(m, 'minute')}", f"{unit(h, 'hour')} {unit(m, 'minute')}"]
            if not h and m and sec: options += [f"{unit(m, 'minute')} and {unit(sec, 'second')}", f"{unit(m, 'minute')} {unit(sec, 'second')}", f"{m}:{sec:02d}"]
            if s == 30: options += ["half a minute"]
            if s == 60: options += ["a minute"]
            if s == 1800: options += ["half an hour"]
            if s == 3600: options += ["an hour"]
            if s == 900: options += ["a quarter of an hour"]
            if rest == 1800 and h: options += ["an hour and a half" if h == 1 else f"{words(h)} and a half hours"]
            if not h and sec == 30 and m: options += [f"{m}.5 minutes", "a minute and a half" if m == 1 else f"{words(m)} and a half minutes"]
        return r.choice(options or [f"{s} seconds"])

    def listing(self, items):
        if len(items) == 1: return items[0]
        return ", ".join(items[:-1]) + self.pick(" and ", ", ", ", and ") + items[-1]

    def items(self, name, low=2, high=6):
        pool = LISTS[name]
        return self.rng.sample(pool, self.rng.randint(low, min(high, len(pool))))


def single(w, odd=False):
    """One component."""
    kind = w.pick("timer", "timer", "counter") if odd else w.pick("timer", "timer", "counter", "checklist", "checklist", "note")
    if kind == "timer":
        s = w.seconds("odd" if odd else "any")
        if w.rng.random() < 0.3:
            text = w.pick("Set a timer for {d}", "{d} timer", "Timer for {d}", "Start a {n} timer", "Count down {d}", "Remind me in {d}", "Give me {d}")
            text = text.format(d=w.duration(s), n=w.duration(s, noun=True))
            return "timer", text, [("Timer", "Timer", s)]
        t = w.rng.choice(TIMED)
        text = w.pick("Set a {t} timer for {d}", "{n} {t} timer", "{t} timer, {d}", "Time my {t} for {d}", "{t} for {d}", "I need {d} for {t}",
                      "Start a {n} {t} timer", "Countdown for {t}, {d}").format(t=t, d=w.duration(s), n=w.duration(s, noun=True))
        return f"timer:{t}", text, [("Timer", title(t), s)]
    if kind == "counter":
        thing, label = w.rng.choice(COUNTS)
        n = w.rng.randrange(2, 500) if odd else w.pick(2, 3, 4, 5, 6, 8, 10, 12, 15, 18, 20, 21, 24, 25, 30, 40, 50, 100)
        start = w.rng.randrange(1, n) if odd and w.rng.random() < 0.5 else 0
        if start:
            text = w.pick("Count {n} {t}, I'm already at {s}", "Counter for {n} {t} starting at {s}", "{s} of {n} {t} done, keep counting",
                          "Track {t} from {s} to {n}")
        else:
            text = w.pick("Count {n} {t}", "Track {n} {t}", "Counter for {n} {t}", "Help me count {n} {t}", "I want to do {n} {t}", "{t} counter up to {n}",
                          "Goal of {n} {t} today", "Keep track of {n} {t}")
        return f"counter:{label}", text.format(n=w.number(n), t=thing, s=w.number(start)), [("Counter", label, start, n)]
    if kind == "checklist":
        name = w.rng.choice(list(LISTS))
        items = w.items(name)
        text = w.pick("Checklist: {i}", "Checklist with {i}", "Make a list of {i}", "List {i}", "I need to tick off {i}", "To do: {i}",
                      "Don't let me forget {i}", "Check off {i}").format(i=w.listing(items))
        return f"checklist:{name}", text, [("Checklist", [title(i) for i in items])]
    note = w.rng.choice(NOTES)
    text = w.pick("Show a note that says {t}", "Display {t}", "Write {t}", "Put {t} on screen", "Show the text {t}", "Note: {t}").format(t=note)
    return f"note:{note}", text, [("Text", title(note))]


def composition(w, odd=False):
    """Several components."""
    shape = w.pick("sets-rest", "sets-rest", "sets-reps", "sets-reps-rest", "hold", "timer-list", "two-timers", "titled-list", "count-in-time", "score", "score-time")
    p, rest = w.pick, w.seconds("odd" if odd and w.rng.random() < 0.3 else "rest")
    if shape in ("sets-rest", "sets-reps", "sets-reps-rest"):
        e, n, reps = w.rng.choice(EXERCISES), w.rng.randint(2, 8 if not odd else 20), w.pick(5, 6, 8, 10, 12, 15, 20, 25) if not odd else w.rng.randint(3, 60)
        a = dict(e=e, n=w.number(n), r=w.number(reps), d=w.duration(rest), dn=w.duration(rest, noun=True))
        c = [("Text", title(e)), ("Counter", "Sets", 0, n)]
        if shape == "sets-rest":
            text = p("Track {n} sets of {e} with {d} rest", "{n} sets of {e}, {d} rest", "{e}, {n} sets, rest {d}", "{n} sets of {e} with a {dn} rest between",
                     "I'm doing {n} sets of {e} and resting {d}", "Help me do {n} sets of {e} with {d} breaks", "{e} workout: {n} sets and {d} of rest")
            c += [("Timer", "Rest", rest)]
        elif shape == "sets-reps":
            text = p("{n} sets of {r} {e}", "Track {n} sets of {r} {e}", "{e}, {n} sets of {r} reps", "{e} {n} by {r}", "Count sets and reps for {e}: {n} sets, {r} reps",
                     "I want {n} sets of {r} {e}")
            c += [("Counter", "Reps", 0, reps)]
        else:
            text = p("{n} sets of {r} {e} with {d} rest", "{e}: {n} sets, {r} reps, {d} rest", "Track {n} sets of {r} {e}, rest {d}",
                     "{n} by {r} {e} with a {dn} rest", "I'm doing {n} sets of {r} {e} and resting {d}")
            c += [("Counter", "Reps", 0, reps), ("Timer", "Rest", rest)]
        return f"{shape}:{e}", text.format(**a), c
    if shape == "hold":
        e, n, hold = w.rng.choice(HOLDS), w.rng.randint(2, 6), w.seconds("rest")
        text = p("{n} sets of {e}, {h} each, {d} rest", "{e}: {n} sets, hold {h}, rest {d}", "Hold {e} for {h}, {n} sets, with {d} rest",
                 "{n} {e} of {h} with {d} breaks").format(n=w.number(n), e=e, h=w.duration(hold), d=w.duration(rest))
        return f"hold:{e}", text, [("Text", title(e)), ("Counter", "Sets", 0, n), ("Timer", "Hold", hold), ("Timer", "Rest", rest)]
    if shape in ("timer-list", "titled-list"):
        name = w.rng.choice(list(LISTS))
        items = w.items(name)
        checklist, i = ("Checklist", [title(x) for x in items]), w.listing(items)
        if shape == "titled-list":
            text = p("{t} checklist: {i}", "{t} list with {i}", "Checklist for {t}: {i}", "For {t} I need {i}", "Pack for {t}: {i}", "{t}: {i}")
            return f"{shape}:{name}", text.format(t=name, i=i), [("Text", title(name)), checklist]
        s = w.seconds("odd" if odd else "any")
        text = p("{n} {t} timer and a checklist: {i}", "{t} in {d}: {i}", "Give me {d} for {t} with a list of {i}", "{t} checklist with {i}, and a {n} timer",
                 "Timer for {d} and tick off {i} for {t}").format(t=name, i=i, d=w.duration(s), n=w.duration(s, noun=True))
        return f"{shape}:{name}", text, [("Timer", title(name), s), checklist]
    if shape == "two-timers":
        x, y = w.rng.sample(TIMED, 2)
        s, t = w.seconds("odd" if odd else "any"), w.seconds("odd" if odd else "any")
        text = p("{s} {x} then {t} {y}", "{x} for {s}, then {y} for {t}", "Two timers: {x} {s} and {y} {t}", "{x} {s}, {y} {t}",
                 "Time {x} for {s} and {y} for {t}").format(x=x, y=y, s=w.duration(s), t=w.duration(t))
        return f"two-timers:{x}", text, [("Timer", title(x), s), ("Timer", title(y), t)]
    if shape == "count-in-time":
        thing, label, name = w.rng.choice(COUNT_TIMED)
        n, s = (w.rng.randint(2, 200) if odd else w.pick(5, 9, 10, 12, 15, 18, 20, 25, 30, 40, 50)), w.seconds("odd" if odd else "any")
        text = p("{n} {t} in {d} for {a}", "{a}: {n} {t} in {d}", "{a} session, {n} {t}, {d}", "Count {n} {t} during {d} of {a}",
                 "Track {n} {t} with a {dn} {a} timer").format(n=w.number(n), t=thing, a=name, d=w.duration(s), dn=w.duration(s, noun=True))
        return f"{shape}:{name}", text, [("Text", title(name)), ("Counter", label, 0, n), ("Timer", title(name), s)]
    x, y = w.rng.choice(PAIRS)
    n = w.rng.randint(2, 120) if odd else w.pick(5, 7, 10, 11, 15, 21, 25)
    row = ("Row", [("Counter", title(x), 0, n), ("Counter", title(y), 0, n)])
    if shape == "score":
        text = p("Score for {x} and {y} up to {n}", "Keep score, {x} against {y}, first to {n}", "{x} versus {y} to {n}", "Two counters side by side, {x} and {y}, to {n}",
                 "Scoreboard for {x} and {y}, playing to {n}")
        return f"score:{x}", text.format(x=x, y=y, n=w.number(n)), [row]
    s = w.seconds("odd" if odd else "any")
    text = p("Score for {x} and {y} to {n} with a {dn} timer", "{x} versus {y} to {n}, {d} on the clock", "Scoreboard {x} and {y}, first to {n}, match lasts {d}")
    return f"score-time:{x}", text.format(x=x, y=y, n=w.number(n), d=w.duration(s), dn=w.duration(s, noun=True)), [row, ("Timer", "Match", s)]


def numbers(w): return single(w, odd=True) if w.rng.random() < 0.6 else composition(w, odd=True)


def dictate(w, text):
    """How dictation writes it: no punctuation to rely on, fillers, spelled-out asides."""
    text = text[0].lower() + text[1:]
    if w.rng.random() < 0.7: text = text.replace(": ", " ").replace(".", "." if re.search(r"\d\.\d", text) else "")
    text = w.pick("{}", "um {}", "okay {}", "hey {}", "so {}", "can you do {}", "please {}", "uh {}", "okay so {}", "I want {}", "let's do {}", "could you make {}").format(text)
    return text + w.pick("", "", " please", " thanks", " okay", " right now", " for me")


def variation(w):
    family, text, components = composition(w) if w.rng.random() < 0.55 else single(w)
    return family, dictate(w, text), components


def modification(w):
    """A change to a program that is on screen."""
    family, _, before = composition(w) if w.rng.random() < 0.7 else single(w)
    after, p, choices = list(before), w.pick, []
    for i, c in enumerate(before):
        if c[0] == "Timer": choices += [("time", i)] * 2
        if c[0] == "Counter": choices += [("target", i)]
        if c[0] == "Checklist": choices += [("add", i), ("add", i)] + ([("remove", i)] if len(c[1]) > 2 else [])
        if len(before) > 1 and c[0] != "Text": choices += [("drop", i)]
    if not any(c[0] == "Timer" for c in before): choices += [("new-timer", 0)]
    op, i = w.rng.choice(choices)
    if op == "time":
        s = w.seconds()
        while s == before[i][2]: s = w.seconds()
        after[i] = ("Timer", before[i][1], s)
        text = p("Make {t} {d}", "Change {t} to {d}", "Set {t} to {d}", "{t} should be {d}").format(t=before[i][1].lower(), d=w.duration(s))
    elif op == "target":
        n = w.rng.choice([x for x in (2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 25, 30, 50) if x != before[i][3] and x > before[i][2]])
        after[i] = (*before[i][:3], n)
        text = p("Make it {n} {t}", "Change {t} to {n}", "{n} {t} instead", "Set {t} to {n}").format(t=before[i][1].lower(), n=w.number(n))
    elif op == "add":
        item = w.rng.choice([x for pool in LISTS.values() for x in pool if title(x) not in before[i][1]])
        after[i] = ("Checklist", [*before[i][1], title(item)])
        text = p("Add {x}", "Add {x} to the list", "Also {x}", "Put {x} on the list too").format(x=item)
    elif op == "remove":
        item = w.rng.choice(before[i][1])
        after[i] = ("Checklist", [x for x in before[i][1] if x != item])
        text = p("Remove {x}", "Take {x} off the list", "Delete {x}", "I don't need {x}").format(x=item.lower())
    elif op == "drop":
        del after[i]
        what = {"Timer": "timer", "Counter": "counter", "Checklist": "checklist", "Row": "score"}[before[i][0]]
        if sum(c[0] == before[i][0] for c in before) > 1: what = f"{before[i][1].lower()} {what}"
        text = p("Remove the {w}", "Drop the {w}", "No {w}", "Get rid of the {w}").format(w=what)
    else:
        s = w.seconds()
        after.append(("Timer", "Timer", s))
        text = p("Add a {n} timer", "Also a timer for {d}", "Add a timer, {d}").format(n=w.duration(s, noun=True), d=w.duration(s))
    return f"{op}:{family}", user_message(text, render(before)), after


def unsupported(w):
    if w.rng.random() < 0.65:
        topic = w.rng.choice(list(UNSUPPORTED))
        text = w.rng.choice(UNSUPPORTED[topic])
        return f"no:{topic}", dictate(w, text) if w.rng.random() < 0.5 else title(text), [("Unsupported", UNSUPPORTED_MESSAGE.format(topic))]
    kind = w.pick("timer", "counter", "list")
    if kind == "timer":
        t = w.rng.choice(TIMED)
        text, message = w.pick("Set a {t} timer", "{t} timer", "Time my {t}", "Start a timer for {t}", "I need a timer for {t}").format(t=t), "How long should the timer be?"
    elif kind == "counter":
        t, _ = w.rng.choice(COUNTS)
        text, message = w.pick("Count my {t}", "{t} counter", "Track {t}", "Keep track of my {t}").format(t=t), "How many do you want to count to?"
    else:
        t = w.rng.choice(list(LISTS))
        text, message = w.pick("{t} checklist", "Make a {t} list", "Checklist for {t}", "I need a list for {t}").format(t=t), "What should be on the list?"
    return f"ask:{kind}:{t}", dictate(w, text) if w.rng.random() < 0.3 else text, [("Unsupported", message)]


MAKERS = {"composition": composition, "single": single, "numbers": numbers, "variation": variation, "modification": modification, "unsupported": unsupported}


def generate(seed, sizes):
    rng, seen, rows = random.Random(seed), set(), []
    w = Writer(rng)
    for category, size in sizes.items():
        made = tries = 0
        while made < size:
            tries += 1
            if tries > size * 200: break  # Out of variety, which only happens to small categories.
            family, text, components = MAKERS[category](w)
            text = text if category in ("variation", "modification") else title(text)
            key = text.lower()
            if key in seen: continue
            seen.add(key)
            rows.append({"category": category, "family": f"{category}/{family}", "user": text, "assistant": render(components)})
            made += 1
    return rows


def split(rows, seed):
    """80/10/10. A family (an intent with its topic and composition) is only ever in one split."""
    out = {"train": [], "valid": [], "test": []}
    for category in SIZES:
        families = defaultdict(list)
        for row in rows:
            if row["category"] == category: families[row["family"]].append(row)
        names, total = sorted(families), sum(map(len, families.values()))
        random.Random(f"{seed}{category}").shuffle(names)
        need = {"test": total * 0.1, "valid": total * 0.1}
        for name in names:
            group = families[name]
            place = next((s for s in ("test", "valid") if need.get(s, 0) >= len(group)), "train")
            if place != "train": need[place] -= len(group)
            out[place] += group
    for part in out.values(): random.Random(seed).shuffle(part)
    return out


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--seed", type=int, default=7)
    args.add_argument("--scale", type=float, default=1, help="0.02 makes a small set to try the pipeline")
    args.add_argument("--extra", type=float, default=0, help="adds this many times 3,000 more training examples")
    args.add_argument("--out", default="data")
    args = args.parse_args()
    rows = generate(args.seed, {k: max(10, round(v * args.scale)) for k, v in SIZES.items()})
    bad = [(r, c["errors"]) for r, c in zip(rows, check([r["assistant"] for r in rows])) if not c["valid"]]
    assert not bad, bad[:3]
    parts, digest = split(rows, args.seed), hashlib.sha256()
    if args.extra:
        # More training data. Nothing from a held-out family, and no request that is already there.
        held = {r["family"] for k in ("valid", "test") for r in parts[k]}
        seen = {r["user"].lower() for part in parts.values() for r in part}
        more = generate(args.seed + 1, {k: round(v * args.extra) for k, v in SIZES.items()})
        more = [r for r in more if r["family"] not in held and r["user"].lower() not in seen]
        assert all(c["valid"] for c in check([r["assistant"] for r in more]))
        parts["train"] += more
        random.Random(args.seed).shuffle(parts["train"])
    folder = ROOT / args.out
    folder.mkdir(exist_ok=True)
    for name, part in parts.items():
        text = "".join(json.dumps({"messages": [{"role": "system", "content": SYSTEM}, {"role": "user", "content": r["user"]},
                                                {"role": "assistant", "content": r["assistant"]}],
                                   "category": r["category"], "family": r["family"]}, ensure_ascii=False) + "\n" for r in part)
        (folder / f"{name}.jsonl").write_text(text)
        digest.update(text.encode())
    info = {"seed": args.seed, "schema_version": SCHEMA["version"], "sha256": digest.hexdigest(),
            "sizes": {k: len(v) for k, v in parts.items()}, "categories": {k: Counter(r["category"] for r in v) for k, v in parts.items()}}
    (folder / "dataset.json").write_text(json.dumps(info, indent=2) + "\n")
    print(json.dumps(info, indent=2))


if __name__ == "__main__":
    main()
