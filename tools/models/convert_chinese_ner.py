#!/usr/bin/env python3
"""Download uer/roberta-base-finetuned-cluener2020-chinese, convert to 4-bit CoreML pack, verify, and zip for offline import."""
from __future__ import annotations

import hashlib
import json
import shutil
import zipfile
from pathlib import Path

import coremltools as ct
import coremltools.optimize.coreml as cto
from coremltools.converters.mil import Builder as mb
from coremltools.converters.mil.frontend.torch.ops import _get_inputs
from coremltools.converters.mil.frontend.torch.torch_op_registry import register_torch_op
import numpy as np
import torch
from transformers import AutoModelForTokenClassification, AutoTokenizer


@register_torch_op
def new_ones(context, node):
    inputs = _get_inputs(context, node, expected=6)
    size = mb.cast(x=inputs[1], dtype="int32")
    res = mb.fill(shape=size, value=1.0)
    res = mb.cast(x=res, dtype="int32", name=node.name)
    context.add(res)

ROOT = Path(__file__).resolve().parents[2]
CACHE = Path(__file__).resolve().parent / "cache"
OUT_ROOT = Path(__file__).resolve().parent / "output"
NER_DIR = OUT_ROOT / "QuickCoverChineseNER"
NER_PACKAGE = NER_DIR / "QuickCoverChineseNER.mlpackage"
NER_ZIP = OUT_ROOT / "QuickCoverChineseNER-pack.zip"
MANIFEST = OUT_ROOT / "manifest.json"
MODELS_DIR = ROOT / "QuickCover" / "Resources" / "Models"

MODEL_ID = "uer/roberta-base-finetuned-cluener2020-chinese"
MAX_LEN = 128


class NERWrapper(torch.nn.Module):
    """Calls Bert embeddings -> encoder -> classifier directly with a clean 4D float attention mask
    so TorchScript/CoreML avoids transformers v5 dynamic boolean masking ops."""
    def __init__(self, base: torch.nn.Module):
        super().__init__()
        self.embeddings = base.bert.embeddings
        self.encoder = base.bert.encoder
        self.classifier = base.classifier
        self.register_buffer("token_type_ids", torch.zeros((1, MAX_LEN), dtype=torch.long))
        self.register_buffer("position_ids", torch.arange(MAX_LEN, dtype=torch.long).unsqueeze(0))

    def forward(self, input_ids: torch.Tensor, attention_mask: torch.Tensor) -> torch.Tensor:
        seq = self.embeddings(
            input_ids=input_ids,
            token_type_ids=self.token_type_ids,
            position_ids=self.position_ids,
        )
        # Standard additive mask [B, 1, 1, S]: 0.0 for valid tokens, -10000.0 for padding
        ext_mask = (1.0 - attention_mask.to(torch.float32)).unsqueeze(1).unsqueeze(2) * -10000.0
        enc_out = self.encoder(seq, attention_mask=ext_mask, return_dict=False)[0]
        return self.classifier(enc_out)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def dir_size_mb(path: Path) -> float:
    return sum(p.stat().st_size for p in path.rglob("*") if p.is_file()) / 1024 / 1024


def main() -> None:
    CACHE.mkdir(parents=True, exist_ok=True)
    NER_DIR.mkdir(parents=True, exist_ok=True)

    print(f"Downloading {MODEL_ID}...")
    tokenizer = AutoTokenizer.from_pretrained(MODEL_ID, cache_dir=str(CACHE))
    base_model = AutoModelForTokenClassification.from_pretrained(
        MODEL_ID,
        cache_dir=str(CACHE),
        attn_implementation="eager",
    )
    base_model.eval()

    wrapper = NERWrapper(base_model).eval()
    sample = tokenizer(
        "收货人李明住上海市浦东新区张江路88号",
        max_length=MAX_LEN,
        padding="max_length",
        truncation=True,
        return_tensors="pt",
    )
    input_ids = sample["input_ids"].to(torch.int32)
    attention_mask = sample["attention_mask"].to(torch.int32)

    with torch.no_grad():
        ref_out = base_model(input_ids=input_ids.long(), attention_mask=attention_mask.long()).logits
        wrap_out = wrapper(input_ids, attention_mask)
        max_diff = float((ref_out - wrap_out).abs().max())
        print(f"NERWrapper vs HF base_model max logit diff: {max_diff:.2e}")
        assert max_diff < 1e-4, f"Wrapper mismatch: {max_diff}"
        traced = torch.jit.trace(wrapper, (input_ids, attention_mask), check_trace=False)

    print("Converting Chinese NER model to FP16 CoreML...")
    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.TensorType(name="input_ids", shape=(1, MAX_LEN), dtype=np.int32),
            ct.TensorType(name="attention_mask", shape=(1, MAX_LEN), dtype=np.int32),
        ],
        outputs=[ct.TensorType(name="logits", dtype=np.float32)],
        convert_to="mlprogram",
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )

    print("Applying 4-bit weight palettization (~45-55 MB target)...")
    op_config = cto.OpPalettizerConfig(mode="kmeans", nbits=4, weight_threshold=512)
    config = cto.OptimizationConfig(global_config=op_config)
    quantized = cto.palettize_weights(mlmodel, config=config)

    if NER_PACKAGE.exists():
        shutil.rmtree(NER_PACKAGE)
    quantized.save(str(NER_PACKAGE))

    # Save pure WordPiece vocab.txt (sorted by token ID) & labels.json next to .mlpackage
    vocab_file = NER_DIR / "vocab.txt"
    labels_file = NER_DIR / "labels.json"
    vocab_items = sorted(tokenizer.get_vocab().items(), key=lambda kv: kv[1])
    vocab_file.write_text("\n".join(tok for tok, _ in vocab_items) + "\n", encoding="utf-8")
    print(f"Saved WordPiece vocab.txt ({len(vocab_items)} tokens)")
    id2label = {str(k): str(v) for k, v in base_model.config.id2label.items()}
    labels_file.write_text(json.dumps(id2label, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    # Verify quantized CoreML model inference
    test_text = "收货人李明住上海市浦东新区张江路88号"
    enc = tokenizer(test_text, max_length=MAX_LEN, padding="max_length", truncation=True, return_tensors="np")
    pred = quantized.predict({
        "input_ids": enc["input_ids"].astype(np.int32),
        "attention_mask": enc["attention_mask"].astype(np.int32),
    })
    logits = pred["logits"][0]
    tokens = tokenizer.convert_ids_to_tokens(enc["input_ids"][0])
    tags = [id2label[str(int(idx))] for idx in logits.argmax(axis=-1)]
    non_o = [(tok, tag) for tok, tag in zip(tokens, tags) if tag not in ("O", "[PAD]") and tok not in ("[CLS]", "[SEP]", "[PAD]")]
    print(f"Chinese NER verified entities on '{test_text}': {non_o}")
    assert len(non_o) >= 3, f"Expected NER entities, got {non_o}"
    del quantized, mlmodel, traced, wrapper, base_model

    # Create importable ZIP offline pack for QuickCover Settings (delete old tokenizer.model if any)
    tok_model = NER_DIR / "tokenizer.model"
    if tok_model.exists():
        tok_model.unlink()
    if NER_ZIP.exists():
        NER_ZIP.unlink()
    with zipfile.ZipFile(NER_ZIP, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
        for file in sorted(p for p in NER_DIR.rglob("*") if p.is_file()):
            zf.write(file, arcname=file.relative_to(NER_DIR))

    # Build manifest with SHA-256 checksums for all artifacts
    manifest_data = {
        "chinesePIINER": {
            "zip": NER_ZIP.name,
            "sizeMB": round(NER_ZIP.stat().st_size / 1024 / 1024, 2),
            "sha256": sha256_file(NER_ZIP),
            "modelSizeMB": round(dir_size_mb(NER_PACKAGE), 2),
        },
        "bundled": {},
    }
    for name in ["QuickCoverVisualPrivacy.mlpackage", "QuickCoverPPOCRDet.mlpackage", "QuickCoverPPOCRRec.mlpackage"]:
        p = MODELS_DIR / name
        if p.exists():
            manifest_data["bundled"][name] = {"sizeMB": round(dir_size_mb(p), 2)}
    MANIFEST.write_text(json.dumps(manifest_data, indent=2) + "\n", encoding="utf-8")
    print(f"Created {NER_ZIP} ({manifest_data['chinesePIINER']['sizeMB']} MB), sha256={manifest_data['chinesePIINER']['sha256']}")


if __name__ == "__main__":
    main()
