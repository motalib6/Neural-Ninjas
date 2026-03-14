"""
AgriScan - Model Inference & Testing Script
============================================
Trained models se predictions karo aur results print karo.

Usage:
    python backend/test_models.py --model rice   --image path/to/leaf.jpg
    python backend/test_models.py --model plant  --image path/to/leaf.jpg
    python backend/test_models.py --model both   --image path/to/leaf.jpg
"""

import argparse
import sys
from pathlib import Path

# ── Model Paths ────────────────────────────────────────────────────────────────
WORKSPACE = Path(__file__).parent.parent

RICE_MODEL  = WORKSPACE / "runs" / "classify" / "runs" / "classify" / "agriscan_rice"  / "weights" / "best.pt"
CORN_MODEL  = WORKSPACE / "runs" / "classify" / "runs" / "classify" / "agriscan_corn"  / "weights" / "best.pt"
PLANT_MODEL = WORKSPACE / "runs" / "classify" / "runs" / "classify" / "agriscan_plant" / "weights" / "best.pt"


def predict(model_path: Path, image_path: str, label: str) -> dict:
    """YOLO classification model se prediction karo."""
    from ultralytics import YOLO

    if not model_path.exists():
        print(f"[✗] {label} model not found: {model_path}")
        print("    Training shuru karo pehle.")
        return {}

    print(f"\n[→] {label} Model: {model_path.name}")
    model   = YOLO(str(model_path))
    results = model.predict(image_path, imgsz=224, verbose=False)

    output = {}
    for result in results:
        names  = result.names            # {id: class_name}
        probs  = result.probs.data.tolist()
        ranked = sorted(zip(probs, names.values()), reverse=True)

        print(f"\n  {'Class':<45} {'Confidence':>10}")
        print(f"  {'-'*57}")
        for conf, cls in ranked[:5]:
            bar = "█" * int(conf * 20)
            print(f"  {cls:<45} {conf:>9.1%}  {bar}")

        top_conf, top_cls = ranked[0]
        print(f"\n  ✓ Prediction: {top_cls}  ({top_conf:.1%})")
        output = {"class": top_cls, "confidence": top_conf, "all": dict(zip([n for _, n in ranked], [c for c, _ in ranked]))}

    return output


def demo_predict(model_path: Path, label: str):
    """No image provided — pick a random val image to demo."""
    from ultralytics import YOLO
    import random

    if not model_path.exists():
        print(f"[!] {label} model not trained yet — skipping demo.")
        return

    # Find a val image
    if "rice" in label.lower():
        val_dir = WORKSPACE / "rice_data" / "val"
    elif "corn" in label.lower():
        val_dir = WORKSPACE / "corn_data" / "val"
    else:
        val_dir = WORKSPACE / "cls_data" / "val"
    images  = list(val_dir.rglob("*.jpg")) + list(val_dir.rglob("*.JPG")) + list(val_dir.rglob("*.png"))

    if not images:
        print(f"[!] No val images found in {val_dir}")
        return

    img = random.choice(images)
    # Get true label from parent folder name
    true_label = img.parent.name
    print(f"\n  Demo image : {img.relative_to(WORKSPACE)}")
    print(f"  True label : {true_label}")
    predict(model_path, str(img), label)


def main():
    parser = argparse.ArgumentParser(description="AgriScan Model Inference")
    parser.add_argument("--model", choices=["rice", "corn", "plant", "both", "all"], default="rice",
                        help="Which model to use (default: rice)")
    parser.add_argument("--image", type=str, default=None,
                        help="Path to leaf image (optional — uses random val image if not given)")
    args = parser.parse_args()

    print("\n" + "=" * 60)
    print("  AgriScan - Plant Disease Detection")
    print("=" * 60)

    if args.image:
        img = args.image
        if args.model in ("rice", "both", "all"):
            predict(RICE_MODEL, img, "Rice Leaf Disease")
        if args.model in ("corn", "both", "all"):
            predict(CORN_MODEL, img, "Corn Leaf Disease")
        if args.model in ("plant", "both", "all"):
            predict(PLANT_MODEL, img, "PlantVillage (15 classes)")
    else:
        print("\n  No image provided — running demo on random val images.\n")
        if args.model in ("rice", "both", "all"):
            demo_predict(RICE_MODEL, "Rice Leaf Disease")
        if args.model in ("corn", "both", "all"):
            demo_predict(CORN_MODEL, "Corn Leaf Disease")
        if args.model in ("plant", "both", "all"):
            demo_predict(PLANT_MODEL, "PlantVillage (15 classes)")

    print("\n" + "=" * 60)
    print("  Tip: --image path/to/your/leaf.jpg se apni image test karo")
    print("=" * 60 + "\n")


if __name__ == "__main__":
    main()
