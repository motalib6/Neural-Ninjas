"""
AgriScan - YOLOv8 Classification Training Script
==================================================
Uses data_loader_demo.load_dataset() to train on:
  - rice_data/   →  3-class rice leaf disease model   (agriscan_rice)
  - cls_data/    → 15-class PlantVillage model         (agriscan_plant)

Quick start:
    python backend/training/train.py --data rice_data --epochs 100
    python backend/training/train.py --data cls_data  --epochs 50 --batch 32
"""

import sys
import argparse
from pathlib import Path

# Allow importing from backend/
ROOT = Path(__file__).parent.parent.parent
sys.path.insert(0, str(ROOT / "backend"))

from data_loader_demo import load_dataset    # reusable PyTorch data loader


def get_model_name(data: str, name: str = "") -> str:
    if name:
        return name
    return "agriscan_rice" if "rice" in data else ("agriscan_corn" if "corn" in data else "agriscan_plant")


def train(data: str, epochs: int, batch: int, imgsz: int, workers: int,
          fraction: float = 1.0, name: str = "") -> Path:
    """
    Full training pipeline.

    load_dataset() returns standard PyTorch DataLoaders:
        for images, labels in train_loader:
            # images: (batch, 3, 224, 224)
            # labels: (batch,)   ← class indices
            ...

    YOLO classify then trains using the same folder structure.
    """
    from ultralytics import YOLO

    # ── Step 1: Verify data loads correctly ───────────────────────────────────
    print(f"\n[→] Verifying dataset: {data}")
    train_loader, val_loader, classes = load_dataset(
        data_dir=data, batch_size=batch, imgsz=imgsz
    )
    print(f"[✓] {len(train_loader.dataset):,} train | {len(val_loader.dataset):,} val | {len(classes)} classes")
    print(f"    Classes: {classes}")

    # ── Step 2: Confirm batch shapes ──────────────────────────────────────────
    images, labels = next(iter(train_loader))
    print(f"[✓] Batch  images={list(images.shape)}  labels={list(labels.shape)}")

    # ── Step 3: YOLO classify train ───────────────────────────────────────────
    model_name = get_model_name(data, name)
    print(f"\n[→] Training: {model_name}  epochs={epochs}  batch={batch}  imgsz={imgsz}  fraction={fraction}\n")

    model = YOLO("yolov8n-cls.pt")    # pretrained ImageNet nano classifier

    model.train(
        data      = str(ROOT / data),
        epochs    = epochs,
        imgsz     = imgsz,
        batch     = batch,
        workers   = workers,
        fraction  = fraction,
        project   = str(ROOT / "runs" / "classify"),
        name      = model_name,
        exist_ok  = True,
        plots     = True,
        # ── Augmentations (critical for small datasets like rice_data) ───────
        hsv_h     = 0.02,
        hsv_s     = 0.8,
        hsv_v     = 0.5,
        fliplr    = 0.5,
        flipud    = 0.1,
        degrees   = 15,
        translate = 0.15,
        scale     = 0.6,
        erasing   = 0.5,
    )

    best_pt = ROOT / "runs" / "classify" / "runs" / "classify" / model_name / "weights" / "best.pt"
    print(f"\n[✓] Training complete → {best_pt}")
    return best_pt


def main():
    parser = argparse.ArgumentParser(description="AgriScan YOLO Training")
    parser.add_argument("--data",    default="rice_data",
                        help="rice_data (3-class) or cls_data (15-class)")
    parser.add_argument("--epochs",   type=int,   default=100)
    parser.add_argument("--batch",    type=int,   default=16)
    parser.add_argument("--imgsz",    type=int,   default=224)
    parser.add_argument("--workers",  type=int,   default=4)
    parser.add_argument("--fraction", type=float, default=1.0,
                        help="Fraction of dataset to use (e.g. 0.3 for 30%)")
    parser.add_argument("--name",     type=str,   default="",
                        help="Custom run name (overrides auto-derived name)")
    args = parser.parse_args()
    train(data=args.data, epochs=args.epochs, batch=args.batch,
          imgsz=args.imgsz, workers=args.workers, fraction=args.fraction, name=args.name)


if __name__ == "__main__":
    main()


# ── Legacy stub kept for backwards compat ─────────────────────────────────────
def train_model():
    # Legacy stub — use train() directly
    pass
    # Export the model to ONNX or TFLite for deployment (optional)
    # success = model.export(format='onnx')
    
    # --- Note on Switching Datasets ---
    # If you want to train on PlantVillage (Diseases):
    # 1. Update wheat_config.yaml with the correct classes.
    # 2. Change the project name above to 'yolov8n_plant_disease'.
    # 3. Ensure your data/ directory has the PlantVillage images/labels.

if __name__ == '__main__':
    # Ensure this runs in the correct directory context
    # Usually you run this from the folder containing the script
    train_model()
