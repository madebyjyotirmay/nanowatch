"""Converts a SmolLM2 (Llama) checkpoint to an f16 GGUF file.

Does what llama.cpp's convert_hf_to_gguf.py does for this one model, without needing PyTorch.
"""
import json
import sys
from pathlib import Path

import gguf
import mlx.core as mx
import numpy as np


def permute(w, heads):
    """Hugging Face stores rotary weights in another order than llama.cpp reads them."""
    return w.reshape(heads, 2, w.shape[0] // heads // 2, *w.shape[1:]).swapaxes(1, 2).reshape(w.shape)


def main(folder, out):
    folder = Path(folder)
    config = json.loads((folder / "config.json").read_text())
    assert config["architectures"] == ["LlamaForCausalLM"] and config["tie_word_embeddings"]
    heads, kv_heads = config["num_attention_heads"], config["num_key_value_heads"]
    writer = gguf.GGUFWriter(out, "llama")
    writer.add_name("OpenUI Nano")
    writer.add_context_length(config["max_position_embeddings"])
    writer.add_embedding_length(config["hidden_size"])
    writer.add_block_count(config["num_hidden_layers"])
    writer.add_feed_forward_length(config["intermediate_size"])
    writer.add_head_count(heads)
    writer.add_head_count_kv(kv_heads)
    writer.add_layer_norm_rms_eps(config["rms_norm_eps"])
    theta = config.get("rope_theta") or config["rope_parameters"]["rope_theta"]
    writer.add_rope_freq_base(theta)
    writer.add_rope_dimension_count(config["hidden_size"] // heads)
    writer.add_vocab_size(config["vocab_size"])
    writer.add_file_type(gguf.LlamaFileType.MOSTLY_F16)

    tokenizer = json.loads((folder / "tokenizer.json").read_text())
    special = {t["id"]: t for t in tokenizer["added_tokens"]}
    names = {i: t for t, i in tokenizer["model"]["vocab"].items()} | {i: t["content"] for i, t in special.items()}
    assert sorted(names) == list(range(config["vocab_size"]))
    writer.add_tokenizer_model("gpt2")
    writer.add_tokenizer_pre("smollm")
    writer.add_token_list([names[i] for i in range(len(names))])
    writer.add_token_types([gguf.TokenType.CONTROL if i in special and special[i]["special"] else gguf.TokenType.NORMAL for i in range(len(names))])
    writer.add_token_merges([m if isinstance(m, str) else " ".join(m) for m in tokenizer["model"]["merges"]])
    ids = {t: i for i, t in names.items()}
    writer.add_bos_token_id(ids["<|im_start|>"])
    writer.add_eos_token_id(ids["<|im_end|>"])
    writer.add_unk_token_id(ids["<|endoftext|>"])
    writer.add_add_bos_token(False)
    writer.add_chat_template("{% for m in messages %}{{'<|im_start|>' + m['role'] + '\n' + m['content'] + '<|im_end|>' + '\n'}}{% endfor %}"
                             "{% if add_generation_prompt %}{{ '<|im_start|>assistant\n' }}{% endif %}")

    tensors = {}
    for file in sorted(folder.glob("*.safetensors")): tensors |= mx.load(str(file))
    mapping = gguf.get_tensor_name_map(gguf.MODEL_ARCH.LLAMA, config["num_hidden_layers"])
    for name, tensor in tensors.items():
        if name == "lm_head.weight": continue  # The same as the embeddings.
        data = np.array(tensor.astype(mx.float32))
        if name.endswith("q_proj.weight"): data = permute(data, heads)
        if name.endswith("k_proj.weight"): data = permute(data, kv_heads)
        target = mapping.get_name(name, try_suffixes=(".weight",))
        assert target, name
        writer.add_tensor(target, data.astype(np.float16) if data.ndim > 1 else data)
    writer.write_header_to_file()
    writer.write_kv_data_to_file()
    writer.write_tensors_to_file()
    writer.close()


if __name__ == "__main__":
    main(*sys.argv[1:])
