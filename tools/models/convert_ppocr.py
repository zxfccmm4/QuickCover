#!/usr/bin/env python3
"""Download SWHL/RapidOCR PP-OCRv4 mobile ONNX weights, convert to FP16 CoreML .mlpackage, and verify Chinese+digits OCR."""
from __future__ import annotations

import shutil
from pathlib import Path

import coremltools as ct
import numpy as np
import onnx
import onnxruntime as ort
import torch
from huggingface_hub import hf_hub_download
from onnx2torch import convert
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
CACHE = Path(__file__).resolve().parent / "cache"
OUT_MODELS = ROOT / "QuickCover" / "Resources" / "Models"
DET_OUT = OUT_MODELS / "QuickCoverPPOCRDet.mlpackage"
REC_OUT = OUT_MODELS / "QuickCoverPPOCRRec.mlpackage"
KEYS_OUT = OUT_MODELS / "ppocr_keys_v1.txt"


def extract_keys_from_onnx(onnx_path: Path) -> list[str]:
    model = onnx.load(str(onnx_path))
    for prop in model.metadata_props:
        if prop.key == "character" and prop.value.strip():
            lines = [line for line in prop.value.splitlines() if line != ""]
            print(f"Extracted {len(lines)} dictionary entries from ONNX metadata.")
            return lines
    raise RuntimeError("Could not find 'character' dictionary metadata inside rec ONNX model.")


def promote_constants_to_initializers(onnx_path: Path, fixed_input_shape: tuple[int, ...], out_onnx: Path) -> Path:
    """paddle2onnx stores weights as Constant nodes instead of graph.initializer; promote them for onnx2torch."""
    model = onnx.load(str(onnx_path))
    kept_nodes = []
    for node in model.graph.node:
        if node.op_type == "Constant" and node.output:
            tensor_attr = next((a for a in node.attribute if a.name == "value" and a.HasField("t")), None)
            if tensor_attr is not None:
                t = onnx.TensorProto()
                t.CopyFrom(tensor_attr.t)
                t.name = node.output[0]
                model.graph.initializer.append(t)
                continue
        kept_nodes.append(node)
    del model.graph.node[:]
    model.graph.node.extend(kept_nodes)

    if model.graph.input:
        inp = model.graph.input[0]
        dims = inp.type.tensor_type.shape.dim
        for idx, dim_val in enumerate(fixed_input_shape):
            if idx < len(dims):
                dims[idx].ClearField("dim_param")
                dims[idx].dim_value = int(dim_val)

    model = onnx.shape_inference.infer_shapes(model)
    onnx.save(model, str(out_onnx))

    # For models with dynamic neck/head shapes (like PP-OCRv4 rec), probe exact BatchNorm input shapes via ORT
    bn_inputs = [inp for n in model.graph.node if n.op_type == "BatchNormalization" for inp in n.input[:1]]
    if bn_inputs:
        probe_model = onnx.load(str(out_onnx))
        existing_outs = {o.name for o in probe_model.graph.output}
        for name in bn_inputs:
            if name not in existing_outs:
                probe_model.graph.output.append(onnx.helper.make_tensor_value_info(name, onnx.TensorProto.FLOAT, None))
        probe_path = out_onnx.with_name(f"probe_{out_onnx.name}")
        onnx.save(probe_model, str(probe_path))
        sess = ort.InferenceSession(str(probe_path), providers=["CPUExecutionProvider"])
        dummy = np.zeros(fixed_input_shape, dtype=np.float32)
        outs = sess.run([o.name for o in sess.get_outputs()], {sess.get_inputs()[0].name: dummy})
        shape_map = {o.name: list(val.shape) for o, val in zip(sess.get_outputs(), outs)}
        vi_map = {vi.name: vi for vi in model.graph.value_info}
        for name, shp in shape_map.items():
            if name in vi_map:
                del vi_map[name].type.tensor_type.shape.dim[:]
                for d in shp:
                    vi_map[name].type.tensor_type.shape.dim.add().dim_value = d
            else:
                model.graph.value_info.append(onnx.helper.make_tensor_value_info(name, onnx.TensorProto.FLOAT, shp))
        onnx.save(model, str(out_onnx))

    return out_onnx


def convert_onnx_to_coreml(onnx_path: Path, input_shape: tuple[int, ...], output_path: Path, input_name: str = "x") -> ct.models.MLModel:
    print(f"Converting {onnx_path.name} with shape {input_shape} -> {output_path.name}...")
    prepared = promote_constants_to_initializers(onnx_path, input_shape, CACHE / f"prepared_{onnx_path.name}")
    torch_model = convert(str(prepared))
    torch_model.eval()
    dummy = torch.randn(*input_shape, dtype=torch.float32)
    with torch.no_grad():
        traced = torch.jit.trace(torch_model, dummy, check_trace=False)

    mlmodel = ct.convert(
        traced,
        inputs=[ct.TensorType(name=input_name, shape=input_shape, dtype=np.float32)],
        convert_to="mlprogram",
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    if output_path.exists():
        shutil.rmtree(output_path)
    mlmodel.save(str(output_path))
    size_mb = sum(p.stat().st_size for p in output_path.rglob("*") if p.is_file()) / 1024 / 1024
    print(f"Saved {output_path} ({size_mb:.2f} MB)")
    return mlmodel


def verify_end_to_end(det_model: ct.models.MLModel, rec_model: ct.models.MLModel, keys: list[str]) -> None:
    # Render a clean synthetic Chinese + phone image
    canvas = Image.new("RGB", (640, 640), (255, 255, 255))
    draw = ImageDraw.Draw(canvas)
    font = None
    for candidate in [
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/STHeiti Medium.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
    ]:
        if Path(candidate).exists():
            font = ImageFont.truetype(candidate, 28)
            break
    sample_text = "姓名: 李明 13812345678"
    draw.text((40, 120), sample_text, fill=(0, 0, 0), font=font)

    # 1. Run DBNet detection
    arr = np.asarray(canvas, dtype=np.float32) / 255.0
    mean = np.array([0.485, 0.456, 0.406], dtype=np.float32)
    std = np.array([0.229, 0.224, 0.225], dtype=np.float32)
    det_input = np.transpose((arr - mean) / std, (2, 0, 1))[None, ...].astype(np.float32)
    det_out = det_model.predict({"x": det_input})
    prob = next(iter(det_out.values())).squeeze()
    ys, xs = np.where(prob > 0.3)
    assert len(xs) > 20 and len(ys) > 5, "DBNet failed to detect synthetic Chinese text region!"
    x0, x1 = max(0, int(xs.min()) - 6), min(640, int(xs.max()) + 6)
    y0, y1 = max(0, int(ys.min()) - 6), min(640, int(ys.max()) + 6)
    print(f"DBNet detected box: ({x0}, {y0}, {x1}, {y1}), max_prob={prob.max():.3f}")

    # 2. Crop and run CTC recognition
    crop = canvas.crop((x0, y0, x1, y1))
    scale = 48.0 / max(crop.height, 1)
    rw = min(320, max(1, int(round(crop.width * scale))))
    resized = crop.resize((rw, 48), Image.Resampling.BILINEAR)
    strip = Image.new("RGB", (320, 48), (128, 128, 128))
    strip.paste(resized, (0, 0))
    rec_arr = (np.asarray(strip, dtype=np.float32) / 255.0 - 0.5) / 0.5
    rec_input = np.transpose(rec_arr, (2, 0, 1))[None, ...].astype(np.float32)
    rec_out = rec_model.predict({"x": rec_input})
    logits = next(iter(rec_out.values()))
    if logits.ndim == 3 and logits.shape[0] == 1:
        logits = logits[0]  # [seqLen, numClasses]
    pred_ids = logits.argmax(axis=-1)
    decoded = []
    last = 0
    for idx in pred_ids:
        idx = int(idx)
        if idx != 0 and idx != last:
            if idx - 1 < len(keys):
                decoded.append(keys[idx - 1])
        last = idx
    text = "".join(decoded)
    print(f"PP-OCRv4 CoreML decoded text: {text!r}")
    assert any(d in text for d in ["13812345678", "李明", "姓名"]), f"Unexpected OCR result: {text!r}"


def main() -> None:
    CACHE.mkdir(parents=True, exist_ok=True)
    OUT_MODELS.mkdir(parents=True, exist_ok=True)

    print("Downloading PP-OCRv4 mobile ONNX models from SWHL/RapidOCR...")
    det_onnx = Path(hf_hub_download(repo_id="SWHL/RapidOCR", filename="PP-OCRv4/ch_PP-OCRv4_det_infer.onnx", cache_dir=str(CACHE)))
    rec_onnx = Path(hf_hub_download(repo_id="SWHL/RapidOCR", filename="PP-OCRv4/ch_PP-OCRv4_rec_infer.onnx", cache_dir=str(CACHE)))

    keys = extract_keys_from_onnx(rec_onnx)
    KEYS_OUT.write_text("\n".join(keys) + "\n", encoding="utf-8")
    print(f"Saved dictionary {KEYS_OUT} ({len(keys)} chars)")

    det_ml = convert_onnx_to_coreml(det_onnx, (1, 3, 640, 640), DET_OUT)
    rec_ml = convert_onnx_to_coreml(rec_onnx, (1, 3, 48, 320), REC_OUT)
    verify_end_to_end(det_ml, rec_ml, keys)


if __name__ == "__main__":
    main()
