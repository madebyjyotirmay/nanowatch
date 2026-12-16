"""Writes data/realistic.jsonl: 50 requests worded by hand, away from the training templates.

These say more about real use than data/test.jsonl, whose wording comes from the same templates as training.
"""
import json

from common import ROOT, SYSTEM, check, render, user_message

T = lambda label, seconds: ("Timer", label, seconds)
C = lambda label, target, start=0: ("Counter", label, start, target)
L = lambda *items: ("Checklist", list(items))
X = lambda content: ("Text", content)
NO = [("Unsupported", "-")]
WORKOUT = [X("Squats"), C("Sets", 4), T("Rest", 60)]
BAG = [X("Gym bag"), L("Shoes", "Towel", "Lock")]

CASES = [
    ("Wake me from my nap in twenty minutes", [T("Nap", 1200)]),
    ("The pasta needs 11 minutes", [T("Pasta", 660)]),
    ("Boil eggs, six and a half minutes", [T("Eggs", 390)]),
    ("I'm steeping tea for 4 min", [T("Tea", 240)]),
    ("90 second countdown", [T("Timer", 90)]),
    ("Parking meter runs out in 2 hours", [T("Parking", 7200)]),
    ("Pizza's in the oven, 14 minutes to go", [T("Pizza", 840)]),
    ("An hour and fifteen minutes for the roast", [T("Roast", 4500)]),
    ("Let me meditate for a quarter of an hour", [T("Meditation", 900)]),
    ("One minute plank", [T("Plank", 60)]),
    ("I should drink eight glasses of water today", [C("Water", 8)]),
    ("Swim 40 laps", [C("Laps", 40)]),
    ("Count to 100", [C("Counter", 100)]),
    ("Already had 3 coffees, my limit is 5", [C("Coffee", 5, 3)]),
    ("Tally up 12 boxes while I unload the van", [C("Boxes", 12)]),
    ("Reading goal, 25 pages", [C("Pages", 25)]),
    ("I'm buying milk, eggs and bread", [L("Milk", "Eggs", "Bread")]),
    ("Remember keys, wallet, phone", [L("Keys", "Wallet", "Phone")]),
    ("Things to pack: passport, charger, sunglasses, swimsuit", [L("Passport", "Charger", "Sunglasses", "Swimsuit")]),
    ("Before I leave: lock the door, feed the cat, turn off the oven", [L("Lock the door", "Feed the cat", "Turn off the oven")]),
    ("Shopping: bananas, rice, olive oil, garlic, onions", [L("Bananas", "Rice", "Olive oil", "Garlic", "Onions")]),
    ("Remind me on screen to breathe slowly", [X("Breathe slowly")]),
    ("Just show gate 22", [X("Gate 22")]),
    ("Track three sets of push-ups with one minute rest", [X("Push-ups"), C("Sets", 3), T("Rest", 60)]),
    ("Doing squats today, 5 sets, two minutes between them", [X("Squats"), C("Sets", 5), T("Rest", 120)]),
    ("Bench press 4x8, rest 90 seconds", [X("Bench press"), C("Sets", 4), C("Reps", 8), T("Rest", 90)]),
    ("Pull-ups: 3 rounds of 6", [X("Pull-ups"), C("Sets", 3), C("Reps", 6)]),
    ("Planks, hold 45 seconds, 3 times, half a minute off", [X("Planks"), C("Sets", 3), T("Hold", 45), T("Rest", 30)]),
    ("Six sets of lunges please with 30 seconds to recover", [X("Lunges"), C("Sets", 6), T("Rest", 30)]),
    ("Deadlifts, 5 by 5, three minute rests", [X("Deadlifts"), C("Sets", 5), C("Reps", 5), T("Rest", 180)]),
    ("Run for 20 minutes and then stretch for 5", [T("Run", 1200), T("Stretch", 300)]),
    ("Rice 18 minutes, chicken 25 minutes", [T("Rice", 1080), T("Chicken", 1500)]),
    ("Yoga for half an hour, bring mat, towel and water", [T("Yoga", 1800), L("Mat", "Towel", "Water")]),
    ("Keep score between Tom and Ana, first to 11 wins", [("Row", [C("Tom", 11), C("Ana", 11)])]),
    ("Table tennis, me and you, up to 21", [("Row", [C("Me", 21), C("You", 21)])]),
    ("Beach trip, I need sunscreen, hat and a book", [X("Beach trip"), L("Sunscreen", "Hat", "Book")]),
    ("Can I get 30 pages done in 45 minutes of reading", [X("Reading"), C("Pages", 30), T("Reading", 2700)]),
    ("ok so um four sets of dips and like 45 seconds rest", [X("Dips"), C("Sets", 4), T("Rest", 45)]),
    ("Actually make the rest 2 minutes", [X("Squats"), C("Sets", 4), T("Rest", 120)], WORKOUT),
    ("I'll do 6 sets", [X("Squats"), C("Sets", 6), T("Rest", 60)], WORKOUT),
    ("Put headphones on there as well", [X("Gym bag"), L("Shoes", "Towel", "Lock", "Headphones")], BAG),
    ("Forget the towel", [X("Gym bag"), L("Shoes", "Lock")], BAG),
    ("I don't need the timer", [X("Squats"), C("Sets", 4)], WORKOUT),
    ("How do I get to the train station", NO),
    ("Is it going to snow tonight", NO),
    ("Ring my sister", NO),
    ("Put on some Beatles", NO),
    ("What's my pulse", NO),
    ("Start a timer", NO),
    ("Make me a checklist", NO),
]


def main():
    assert len(CASES) == 50
    programs = [render(case[1]) for case in CASES]
    assert all(r["valid"] for r in check(programs))
    with open(ROOT / "data/realistic.jsonl", "w") as file:
        for case, program in zip(CASES, programs):
            before = render(case[2]) if len(case) > 2 else None
            kinds = {c[0] for c in case[1]}
            category = "modification" if before else "unsupported" if kinds == {"Unsupported"} else "single" if len(case[1]) == 1 else "composition"
            file.write(json.dumps({"messages": [{"role": "system", "content": SYSTEM}, {"role": "user", "content": user_message(case[0], before)},
                                                {"role": "assistant", "content": program}], "category": category}, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
