# OpenUI on Apple Watch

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
