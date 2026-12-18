# Changelog

Newest first. Nothing has been published or released yet.

## Unreleased

### Still open

- Measure battery use on the Watch.
- Check haptics, notification delivery, the Digital Crown and VoiceOver on a physical Watch.
- Choose a licence for `openui-watch` and `openui-nano-model`.
- Publish the code and model, record the airplane-mode video, post and submit.

## 2026-12-18

### Changed

- **Colourful screens.** Each kind of block has its own colour: timers orange, counters green, checklists blue, unsupported answers yellow. Blocks of one kind side by side, such as a scoreboard, get a colour each. The renderer picks colours, never the model.
- **Icons from labels.** "Push-ups", "Green tea" and "Shopping list" get a matching icon, chosen by keyword in code.
- **Progress you can see.** A timer alone on its screen is a large ring that drains. Every timer turns red in its last 10 seconds and green when done. Counters fill a ring towards their target. Checklists show "2 of 4 done", then "All done".

### Fixed

- In NanoWatch, the Change and Try again buttons no longer cover the last block. The screen scrolls far enough to clear them.

### Verified

- **Apple Watch Series 6, Release build:** 30.5 tokens/s, first UI 1.2 s, complete UI 2.1 s, peak memory 87.3 MB, model load 0.8 s, 5 of 5 valid. This meets the plan's speed and response-time gates (8 tokens/s, 5 s, 12 s).
- Renderer: 21 of 21 tests pass, including checks that every icon exists.
- Simulator: colours, the draining ring, red last seconds, the green finish, the counter ring, checklist ticks and the scroll fix.
- NanoWatch builds for Watch hardware.

## 2026-12-17

### Added

- **NanoWatch app:** takes a spoken or typed request, runs the model on the Watch and draws the result. It can change the current screen, try again, and restore the last screen after a relaunch.
- **Benchmark screen:** runs five requests and shows load time, prompt time, tokens per second, first UI, complete UI, peak memory and valid screens. It also prints JSON to Xcode's console.
- Model README with results, known mistakes and steps to reproduce.
- This repository, its README and SHA-256 checksums for the model files.

### Changed

- The app ships the Q5 model (112 MB) instead of Q4 (105 MB). Q5 gets 86.0% of test screens fully right, against 81.0% for Q4.
- Quantization is now calibrated on training examples. Q5 loses about 1 point against full precision.

### Verified

- Renderer: 19 of 19 tests pass.
- Grammar: accepts all 11,547 reference programs and refuses the bad ones.
- NanoWatch builds for the simulator and, unsigned, for Watch hardware.
- In the simulator: push-ups screen correct, weather request declined, last screen restored after a relaunch.

### Known issues

- A valid screen can have wrong contents. "Boil eggs, six and a half minutes" gives the right 6:30 timer plus an extra 6:00 one.
- Changing an existing screen works 63% of the time on the generated test and 40% on hand-written requests.
- Two stretch targets are missed on the generated test: right values (86%, target 95%) and whole screen right (86%, target 90%).

## 2026-12-16

### Added: `openui-watch`

- OpenUI Lang parser (thesysdev/openui v1.3.0, MIT) compiled for watchOS, including the Series 6's `arm64_32`.
- One schema file, `Schema/components.json` v1.0.0, shared by the renderer, training data, grammar and evaluation.
- Core components: Stack, Row, Text, Timer, Counter, Checklist, plus an `Unsupported` answer.
- Extra components: Stopwatch, Progress, Metric, IntervalTimer, Toggle, Button.
- Limits: 16 components, depth 4, 120 characters of text, 12 checklist items, 24-hour timers.
- Validation with diagnostics, streaming, component state, native actions, saved state and timer alerts.
- `openui-watch-check`, a command-line checker.
- `WatchPlayground`, a standalone Watch app that plays four example screens.

### Added: `openui-nano-model`

- Dataset generator: 10,897 training, 300 validation and 300 test examples, plus 50 hand-written requests. The sets share no example families, and no training request appears in the test or hand-written sets.
- Grammar generated from the schema, so the model can only write valid screens.
- Training, export and evaluation scripts. Training runs at low priority with internet access blocked.
- A GGUF converter that doesn't need PyTorch.
- Swift engine around llama.cpp v1.2.0, with a build script for Watch, simulator and Mac, and the `nano-bench` tool.

### Model results

Percentage of screens fully right, with the grammar on.

| Model | Generated test (300) | Hand-written (50) |
|---|---|---|
| Stock SmolLM2-135M, Q4 | 0.3 | 0 |
| Round 1, LoRA, Q8 | 37.3 | 40 |
| Round 2, all 30 layers, full precision | 87.0 | 70 |
| Round 2, Q5 (shipped) | 86.0 | 66 |

All round 2 screens were valid with the grammar on.

### Changed

- Replaced the planned LoRA training with training all 30 layers (79% of the weights) on more data, because round 1 reached only 37%.

### Fixed

- The renderer accepted some programs with wrongly typed values, such as `"60"` for a number. It now reports them as invalid.

### Security

- Python packages pinned by hash, at least 14 days old, with no known vulnerabilities found. Their contents were scanned, with nothing malicious found. A scan can't prove a package is safe.
- Base model files matched their published hashes and contain no custom code. llama.cpp came from the official repository with a verified commit signature.

### Left out of the plan

- Card, Divider, Slider and Chart components.
- A separate `validate_dataset.py`: validation happens inside `generate_prompts.py`.

## Before 2026-12-16

- `WristUI`, the earlier Watch and iPhone project. Included here unchanged.
