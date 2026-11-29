#!/usr/bin/env python3
"""Download and convert YOLOv8n license plate detection weights into CoreML .mlpackage (FP16 + NMS)."""
from __future__ import annotations

import hashlib
import shutil
from pathlib import Path

import coremltools as ct
from huggingface_hub import hf_hub_download
from PIL import Image
from ultralytics import YOLO

ROOT = Path(__file__).resolve().parents[2]
CACHE = Path(__file__).resolve().parent / "cache"
OUT_MODELS = ROOT / "QuickCover" / "Resources" / "Models"
TARGET_PACKAGE = OUT_MODELS / "QuickCoverVisualPrivacy.mlpackage"


def sha256_dir(path: Path) -> str:
    h = hashlib.sha256()
    for file in sorted(p for p in path.rglob("*") if p.is_file()):
        h.update(str(file.relative_to(path)).encode())
        h.update(file.read_bytes())
    return h.hexdigest()


def main() -> None:
    CACHE.mkdir(parents=True, exist_ok=True)
    OUT_MODELS.mkdir(parents=True, exist_ok=True)

    print("Downloading Koushim/yolov8-license-plate-detection best.pt...")
    pt_path = hf_hub_download(
        repo_id="Koushim/yolov8-license-plate-detection",
        filename="best.pt",
        cache_dir=str(CACHE),
    )
    local_pt = CACHE / "yolov8n_license_plate.pt"
    shutil.copy2(pt_path, local_pt)

    model = YOLO(str(local_pt))
    print("Exporting YOLOv8n license plate model to CoreML (imgsz=640, nms=True, half=True)...")
    exported = Path(model.export(format="coreml", imgsz=640, nms=True, half=True))

    if TARGET_PACKAGE.exists():
        shutil.rmtree(TARGET_PACKAGE)
    shutil.copytree(exported, TARGET_PACKAGE)

    # Verify CoreML prediction on bundled plate fixture
    fixture = ROOT / "QuickCoverTests" / "Fixtures" / "plate_01_clear.jpg"
    if fixture.exists():
        mlmodel = ct.models.MLModel(str(TARGET_PACKAGE))
        img = Image.open(fixture).convert("RGB").resize((640, 640))
        spec_inputs = mlmodel.get_spec().description.input
        input_name = spec_inputs[0].name
        out = mlmodel.predict({input_name: img})
        print("CoreML predict keys on plate_01_clear.jpg:", list(out.keys()))
        for k, v in out.items():
            if hasattr(v, "shape"):
                print(f"  {k}: shape={v.shape}")

    total_bytes = sum(p.stat().st_size for p in TARGET_PACKAGE.rglob("*") if p.is_file())
    print(f"Saved {TARGET_PACKAGE} ({total_bytes / 1024 / 1024:.2f} MB), tree-sha256={sha256_dir(TARGET_PACKAGE)}")


if __name__ == "__main__":
    main()
