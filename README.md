# NanoWatch

**An LLM trained on OpenUI, running on Apple Watch.**

## Demo

https://github.com/user-attachments/assets/2b4c29a2-5009-4625-ae7e-7c9461fe85ba

## About

<img src="docs/nanowatch-water.png" alt="Apple Watch in airplane mode showing a water counter, 0 of 8, drawn from the model's output" width="300" align="right">

NanoWatch is SmolLM2-135M fine-tuned on OpenUI Lang, running offline on a 2020 Apple Watch. Ask by voice, Scribble or tap, and the model writes the screen on the Watch. The renderer draws it as native SwiftUI while it streams, with working buttons. It works in airplane mode, with no cloud.

Built for the Burn The Chat OpenUI Buildathon.

**Model on Hugging Face:** [jyotirmayk/NanoWatch-135M](https://huggingface.co/jyotirmayk/NanoWatch-135M), with GGUF files for llama.cpp, full weights and the OpenUI grammar.

```
> Track bicep workout, three sets, 10 repetitions
root = Stack([a, b, c])
a = Text("Bicep workout")
b = Counter("Sets", 0, 3)
c = Counter("Reps", 0, 10)
```

## Results

Training took the model from 0.3% to 86% of screens fully right on 300 held-out test requests, and to 66% on 50 hand-written ones. Grammar-constrained decoding means every answer is a valid screen. Details are in the [model README](openui-nano-model/README.md).

Apple Watch Series 6 (2020), Release build, averaged over 5 requests:

| Generation | First UI | Complete UI | Peak memory | Model load | Valid screens |
|---|---|---|---|---|---|
| 30.5 tokens/s | 1.2 s | 2.1 s | 87.3 MB | 0.8 s | 5 of 5 |

The shipped model file is 112 MB (Q5).

<br clear="right">

## What's in this repo

| Folder | What it is |
|---|---|
| [`openui-watch`](openui-watch/README.md) | Swift package that checks and draws OpenUI Lang screens on Apple Watch |
| [`openui-nano-model`](openui-nano-model/README.md) | The small offline model, its data, training and evaluation, and the `NanoWatch` app |
| [`WristUI`](WristUI/README.md) | The earlier Watch and iPhone project |

Keep `openui-watch` and `openui-nano-model` side by side: the model's Swift packages find the renderer by relative path.

[CHANGELOG.md](CHANGELOG.md) lists what was built, the results and what is still open.

## Not in git

| Left out | How to get it back |
|---|---|
| Model weights, `openui-nano-model/models/` and `watch/App/nano.gguf` | Over GitHub's 100 MB file limit. Back them up separately, or retrain as described in the model README. `MODEL_CHECKSUMS.sha256` identifies the released files |
| `llama.xcframework` | `openui-nano-model/runtime/build_llama.sh` |
| Python environment, llama.cpp source, build folders | Steps in the model README |

`NanoWatch` needs `nano.gguf` and `llama.xcframework` in place before it builds.
