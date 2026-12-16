"""Random component trees with the facts a request has to mention. Wording is in generate_prompts.py."""

EXERCISES = ["push-ups", "squats", "lunges", "burpees", "sit-ups", "crunches", "pull-ups", "chin-ups", "dips", "deadlifts",
             "bench press", "shoulder press", "biceps curls", "rows", "jumping jacks", "mountain climbers", "leg raises",
             "calf raises", "glute bridges", "step-ups", "box jumps", "kettlebell swings", "thrusters", "overhead press",
             "hip thrusts", "bicycle crunches", "russian twists", "leg press", "lat pulldowns", "triceps dips"]
HOLDS = ["planks", "wall sits", "side planks", "dead hangs", "hollow holds", "bridge holds", "squat holds", "handstands",
         "boat pose", "warrior pose", "tree pose", "cobra stretch"]
TIMED = ["meditation", "tea", "pasta", "eggs", "laundry", "nap", "pizza", "rice", "homework", "reading", "yoga", "stretching",
         "walk", "run", "plank", "parking", "break", "study", "coffee", "bread", "cookies", "shower", "screen time", "piano practice",
         "guitar practice", "face mask", "ice pack", "cooldown", "warm-up", "breathing", "journaling", "cleaning", "dough", "marinade",
         "presentation", "focus", "chicken", "soup", "ride", "swim"]
# What is counted, and the label for it.
COUNTS = [("glasses of water", "Water"), ("pages", "Pages"), ("laps", "Laps"), ("sets", "Sets"), ("reps", "Reps"), ("cups of coffee", "Coffee"),
          ("pomodoros", "Pomodoros"), ("rounds", "Rounds"), ("points", "Points"), ("goals", "Goals"), ("holes", "Holes"),
          ("serves", "Serves"), ("stairs", "Stairs"), ("pills", "Pills"), ("calls", "Calls"), ("rows", "Rows"), ("stitches", "Stitches"),
          ("boxes", "Boxes"), ("throws", "Throws"), ("shots", "Shots"), ("songs", "Songs"), ("chapters", "Chapters"),
          ("servings of fruit", "Fruit"), ("deliveries", "Deliveries"), ("photos", "Photos"), ("emails", "Emails")]
COUNT_TIMED = [("pages", "Pages", "reading"), ("laps", "Laps", "swimming"), ("serves", "Serves", "tennis"), ("shots", "Shots", "basketball"),
               ("emails", "Emails", "inbox"), ("rows", "Rows", "knitting"), ("throws", "Throws", "darts"), ("calls", "Calls", "sales"),
               ("problems", "Problems", "maths"), ("words", "Words", "spanish"), ("boxes", "Boxes", "moving"), ("holes", "Holes", "golf")]
LISTS = {
    "gym bag": ["shoes", "towel", "water bottle", "lock", "headphones", "shorts", "t-shirt", "socks", "gloves", "protein bar"],
    "groceries": ["milk", "eggs", "bread", "butter", "apples", "bananas", "rice", "cheese", "tomatoes", "onions", "chicken", "yogurt"],
    "beach trip": ["sunscreen", "towel", "hat", "sunglasses", "snacks", "water", "book", "umbrella", "swimsuit"],
    "travel": ["passport", "tickets", "charger", "wallet", "keys", "medicine", "adapter", "jacket", "toothbrush"],
    "morning routine": ["make the bed", "brush teeth", "shower", "breakfast", "vitamins", "stretch", "pack lunch", "feed the cat"],
    "bedtime": ["brush teeth", "lock the door", "set the alarm", "charge phone", "read", "lights off", "take medicine"],
    "camping": ["tent", "sleeping bag", "torch", "matches", "water", "stove", "map", "first aid kit", "rope"],
    "school bag": ["laptop", "notebook", "pencils", "lunch", "water bottle", "calculator", "gym kit", "homework"],
    "cleaning": ["vacuum", "dust", "mop the floor", "clean windows", "take out trash", "wash dishes", "laundry"],
    "office": ["badge", "laptop", "charger", "notebook", "lunch", "umbrella", "coffee"],
    "bike ride": ["helmet", "pump", "spare tube", "water", "lights", "gloves", "lock", "snacks"],
    "hike": ["boots", "map", "water", "snacks", "jacket", "torch", "whistle", "sunscreen"],
    "pancakes": ["flour", "eggs", "milk", "sugar", "butter", "salt", "baking powder", "syrup"],
    "salad": ["lettuce", "tomatoes", "cucumber", "olives", "feta", "onion", "dressing", "peppers"],
    "party": ["cake", "candles", "balloons", "music", "drinks", "plates", "cups", "ice", "napkins"],
    "car check": ["oil", "tyres", "lights", "wipers", "coolant", "fuel", "brakes"],
    "baby bag": ["nappies", "wipes", "bottle", "blanket", "spare clothes", "toys", "snacks"],
    "garden": ["water plants", "pull weeds", "mow the lawn", "rake leaves", "plant seeds", "trim the hedge"],
    "photo shoot": ["camera", "batteries", "tripod", "lens", "memory card", "lights", "backdrop"],
    "meeting": ["agenda", "slides", "notes", "projector", "coffee", "handouts"],
    "dog walk": ["leash", "treats", "bags", "water", "ball", "towel"],
    "picnic": ["blanket", "sandwiches", "fruit", "drinks", "cups", "napkins", "sunscreen", "cheese"],
    "warm-up": ["arm circles", "leg swings", "lunges", "high knees", "hip circles", "jumping jacks", "ankle rolls"],
    "painting": ["brushes", "paint", "tape", "drop cloth", "roller", "ladder", "primer"],
}
PAIRS = [("home", "away"), ("me", "you"), ("red", "blue"), ("us", "them"), ("left", "right"), ("team a", "team b"), ("wins", "losses"),
         ("player one", "player two"), ("kids", "parents"), ("goals", "assists")]
NOTES = ["drink more water", "call mum", "breathe slowly", "keep your back straight", "parked on level 3", "buy flowers", "you can do this",
         "gate 14", "room 208", "stand up tall", "be kind today", "pick up the parcel", "shoulders down", "dentist at noon", "relax your jaw",
         "take the stairs", "train leaves at 8", "back in five minutes", "no phone after ten", "ask about the invoice", "water the plants",
         "finish the report", "smile", "locker 52", "left knee out", "small steps", "slow down", "bring the charger"]
UNSUPPORTED = {
    "maps": ["show me a map of the park", "navigate home", "directions to the airport", "where is the nearest cafe", "find my way to the station"],
    "the weather": ["what's the weather today", "will it rain tomorrow", "show the forecast for paris", "how hot is it outside"],
    "messages": ["text my brother I'm late", "send a message to anna", "read my messages", "reply to sam"],
    "calls": ["call my wife", "ring the office", "phone the dentist", "call mum on speaker"],
    "music": ["play some jazz", "skip this song", "turn up the music", "play my running playlist"],
    "photos": ["take a picture", "show my holiday photos", "open the camera", "send the last photo"],
    "health data": ["what's my heart rate", "show my steps", "how did I sleep", "check my blood oxygen"],
    "payments": ["pay for my coffee", "send ten dollars to leo", "buy bitcoin", "show my bank balance"],
    "the news": ["read me the news", "what happened today", "latest headlines", "who won the election"],
    "the internet": ["search the web for shoes", "open youtube", "look up pasta recipes", "go to wikipedia"],
    "smart home controls": ["turn off the lights", "set the heating to 21", "lock the front door", "open the garage"],
    "my calendar": ["what's my next meeting", "add lunch with kim on friday", "show my calendar", "am I free at three"],
    "videos": ["play a video", "show a film trailer", "record a clip", "stream the match"],
    "stocks": ["how is apple stock doing", "show the share price", "chart of the nasdaq", "price of gold"],
    "translations": ["translate hello into french", "how do you say thanks in japanese", "speak spanish for me"],
    "charts": ["draw a chart of my weight", "make a pie chart", "graph my sales", "plot my runs"],
}
