# QuickCover On-Device CoreML Models

Reproducible offline conversion scripts for QuickCover's 100% on-device models:

1. **`convert_visual_plate.py`**
   - Source: `Koushim/yolov8-license-plate-detection` (`best.pt`, YOLOv8n)
   - Output: `QuickCover/Resources/Models/QuickCoverVisualPrivacy.mlpackage` (~5–6 MB FP16 + baked NMS)
2. **`convert_ppocr.py`**
   - Source: `SWHL/RapidOCR` (`PP-OCRv4/ch_PP-OCRv4_det_infer.onnx`, `PP-OCRv4/ch_PP-OCRv4_rec_infer.onnx`)
   - Output: `QuickCover/Resources/Models/QuickCoverPPOCRDet.mlpackage`, `QuickCoverPPOCRRec.mlpackage`, and `ppocr_keys_v1.txt` (~15 MB total)
3. **`convert_chinese_ner.py`**
   - Source: `uer/roberta-base-finetuned-cluener2020-chinese`
   - Output: `tools/models/output/QuickCoverChineseNER-pack.zip` (4-bit palettized CoreML model + `vocab.txt` + `labels.json`), ready for offline import in QuickCover Settings → Local Engines & Privacy Dictionary.

## Usage

```sh
uv venv tools/models/.venv --python 3.12
uv pip install --python tools/models/.venv/bin/python \
  torch coremltools onnx onnxruntime onnx2torch ultralytics transformers huggingface_hub pillow numpy scipy

tools/models/.venv/bin/python tools/models/convert_visual_plate.py
tools/models/.venv/bin/python tools/models/convert_ppocr.py
tools/models/.venv/bin/python tools/models/convert_chinese_ner.py
```
