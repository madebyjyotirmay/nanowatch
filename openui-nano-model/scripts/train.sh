#!/bin/zsh
# Fine-tunes the base model at low priority. CONFIG=configs/full.yaml trains the released one. Extra arguments go to mlx_lm.lora, e.g. --iters 20 --data data-small.
set -euo pipefail
cd ${0:A:h:h}
CONFIG=${CONFIG:-configs/lora.yaml}
nice -n 15 scripts/sandbox.sh .venv/bin/python -m mlx_lm lora --config $CONFIG "$@"
