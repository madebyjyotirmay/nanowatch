#!/bin/zsh
# Merges the adapter and writes GGUF files: export.sh <adapter folder> <name>. "none" exports the base model.
set -euo pipefail
cd ${0:A:h:h}
ADAPTER=$1; NAME=$2; MERGED=models/$NAME-merged
if [[ $ADAPTER == none ]]; then MERGED=models/base; else
    rm -rf $MERGED
    scripts/sandbox.sh .venv/bin/python -m mlx_lm fuse --model models/base --adapter-path $ADAPTER --save-path $MERGED
fi
scripts/sandbox.sh .venv/bin/python scripts/convert_gguf.py $MERGED models/$NAME-f16.gguf
# Calibrated on training examples: at this size it keeps far more accuracy than plain quantization.
if [[ ! -f models/calibration.txt ]]; then
    .venv/bin/python -c "
import json, sys
sys.path.insert(0, 'scripts')
from evaluate import prompt
rows = [json.loads(line) for line in open('data/train.jsonl')][:1500]
open('models/calibration.txt', 'w').write('\n'.join(prompt(r['messages']) + r['messages'][2]['content'] + '<|im_end|>' for r in rows))"
fi
llama-imatrix -m models/$NAME-f16.gguf -f models/calibration.txt -o models/$NAME.imatrix --parse-special -c 512 > /dev/null 2>&1
for type in Q4_K_M Q5_K_M Q8_0; do
    llama-quantize --imatrix models/$NAME.imatrix models/$NAME-f16.gguf models/$NAME-${type:l}.gguf $type > /dev/null 2>&1
done
# What the Watch app ships.
[[ $NAME == nano ]] && cp models/nano-q5_k_m.gguf watch/App/nano.gguf && cp grammar/openui.gbnf runtime/Sources/NanoModel/Resources/
ls -l models/$NAME-*.gguf
