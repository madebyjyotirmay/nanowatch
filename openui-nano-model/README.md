# openui-nano-model

A 135M-parameter model that turns a short request into a small Apple Watch screen, offline. It writes OpenUI Lang for the components in [`schema/components.json`](schema/components.json), which the `openui-watch` renderer draws.

```
> Track three sets of push-ups with one minute rest
root = Stack([a, b, c])
a = Text("Push-ups")
b = Counter("Sets", 0, 3)
c = Timer("Rest", 60)
```

**Status:** accuracy is measured on a Mac. Speed and memory are measured on an Apple Watch Series 6; battery use is not measured yet.

## Model

| | |
|---|---|
| Base | SmolLM2-135M-Instruct |
| Training | All 30 layers (106.2M of 134.5M weights), 3,600 steps, batch 8 (`configs/full.yaml`), about 20 minutes on an M4 |
| Shipped file | `nano-q5_k_m.gguf`, 112 MB |
| Limits | 512-token context, 128-token output, English |

`configs/lora.yaml` is an earlier LoRA run. It reached 37% success on `test` at best, so it was replaced by a full fine-tune on more data.

## Results

Percentages. "Success" means the whole screen is right: components, values and layout. `test` is 300 held-out generated requests. `realistic` is 50 hand-written ones.

| Model, with grammar | Valid screen | Components | Parameters | Composition | Success, test | Success, realistic |
|---|---|---|---|---|---|---|
| Stock Q4 | 23.3 | 8.3 | 0.3 | 8.3 | 0.3 | 0 |
| Full precision | 100 | 99.0 | 87.0 | 98.7 | 87.0 | 70 |
| Q8, 145 MB | 100 | 99.0 | 86.7 | 98.7 | 86.7 | 66 |
| **Q5, 112 MB** | 100 | 98.7 | 86.0 | 98.3 | 86.0 | 66 |
| Q4, 105 MB | 100 | 98.0 | 81.0 | 97.0 | 81.0 | 68 |

The component, parameter and composition columns are for `test`. Without the grammar, Q5 scores the same 86 on `test`, and 98% of its `realistic` screens are valid.

### Known mistakes

- **A valid screen can still be wrong.** The grammar guarantees form, not meaning. "Boil eggs, six and a half minutes" gives the right 6:30 timer plus a second 6:00 timer nobody asked for.
- Changing an existing screen is the weakest skill: 63% on `test`, 40% on `realistic`.
- Number wording is also weak, at 80% on `test`. Check a timer before relying on it.
- The `test` requests come from the same templates as the training data, so they flatter the model. `realistic` is the fairer number, but 50 requests make it rough.

## Data

10,897 training, 300 validation and 300 test examples, all made by this repo's templates. No other language model wrote any of it. The splits share no example families, and no training request appears in the test or realistic sets.

## Reproduce

Needs an Apple silicon Mac, Xcode, and Homebrew's `llama.cpp`. Put the base model in `models/base` and llama.cpp v1.2.0 (`7b923e60af99239b876f33c192b736623ab573cf`) in `third_party/llama.cpp`.

```bash
python3 -m venv .venv && .venv/bin/pip install --require-hashes -r requirements.lock.txt
(cd ../openui-watch && swift build -c release --product openui-watch-check)
.venv/bin/python scripts/generate_prompts.py --extra 3.5
.venv/bin/python scripts/generate_grammar.py
.venv/bin/python scripts/test_grammar.py
CONFIG=configs/full.yaml scripts/train.sh
scripts/export.sh models/full nano
.venv/bin/python scripts/evaluate.py --model models/nano-q5_k_m.gguf --name nano-q5_k_m
runtime/build_llama.sh
```

`train.sh` runs at low priority in a sandbox with no internet access and limited write access.

## On the Watch

Measured on an Apple Watch Series 6 (watchOS 26.6.1) with the Release build, Q5 model and grammar on. Averages over the Benchmark screen's 5 requests, 2026-12-18:

| Measure | Result | Plan's target |
|---|---|---|
| Speed | 30.5 tokens/s | 8 or more |
| First UI | 1.2 s | under 5 s |
| Complete UI | 2.1 s | under 12 s |
| Valid screens | 5 of 5 | 100% |
| Peak memory | 87.3 MB | |
| Model load | 0.8 s | |
| Prompt | 0.6 s | |

Open `watch/NanoWatch.xcodeproj`, choose your signing team, and run it on a Series 6 or later. The Benchmark screen reports load time, tokens per second, time to first and complete UI, and peak memory. The Watch build uses S6 chip instructions, so Series 4, Series 5 and the first SE can't run it.

## Third-party parts

SmolLM2-135M-Instruct (Apache 2.0), llama.cpp (MIT), the OpenUI Lang parser in `openui-watch` (MIT).
