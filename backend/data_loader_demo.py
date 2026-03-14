"""
AgriScan - Dataset Loader Demo
================================
TensorFlow ka tf.keras.utils.image_dataset_from_directory() ka
PyTorch equivalent - torchvision.datasets.ImageFolder

Kyun PyTorch?  Python 3.13 ke saath TensorFlow abhi compatible nahi hai.
PyTorch (already installed via ultralytics) same kaam karta hai.

Run:
    python backend/data_loader_demo.py            # default: rice_data
    python backend/data_loader_demo.py --data cls_data  # PlantVillage
"""

import argparse
from pathlib import Path

import torch
from torch.utils.data import DataLoader
from torchvision import datasets, transforms

# ── Paths ─────────────────────────────────────────────────────────────────────
WORKSPACE = Path(__file__).parent.parent


def build_transforms(imgsz: int = 224, augment: bool = False):
    """
    tf.keras image_dataset_from_directory ka equivalent:
    images ko resize karke tensor mein convert karo.
    """
    if augment:
        return transforms.Compose([
            transforms.Resize((imgsz, imgsz)),
            transforms.RandomHorizontalFlip(),
            transforms.RandomRotation(15),
            transforms.ColorJitter(brightness=0.3, saturation=0.4),
            transforms.ToTensor(),
            transforms.Normalize(mean=[0.485, 0.456, 0.406],   # ImageNet stats
                                 std=[0.229, 0.224, 0.225]),
        ])
    return transforms.Compose([
        transforms.Resize((imgsz, imgsz)),
        transforms.ToTensor(),
        transforms.Normalize(mean=[0.485, 0.456, 0.406],
                             std=[0.229, 0.224, 0.225]),
    ])


def load_dataset(data_dir: str, batch_size: int = 32, imgsz: int = 224):
    """
    tf.keras.utils.image_dataset_from_directory() ka PyTorch equivalent.

    TF equivalent:
        train_ds = tf.keras.utils.image_dataset_from_directory(
            "data/", image_size=(224, 224), batch_size=32
        )

    PyTorch equivalent (below):
    """
    data_path = WORKSPACE / data_dir
    train_dir = data_path / "train"
    val_dir   = data_path / "val"

    if not train_dir.exists():
        raise FileNotFoundError(f"Train folder not found: {train_dir}")

    # ── Load datasets ──────────────────────────────────────────────────────────
    train_ds = datasets.ImageFolder(
        root      = str(train_dir),
        transform = build_transforms(imgsz, augment=True),
    )
    val_ds = datasets.ImageFolder(
        root      = str(val_dir),
        transform = build_transforms(imgsz, augment=False),
    )

    # ── DataLoaders (batched iterators, like TF Dataset) ───────────────────────
    train_loader = DataLoader(train_ds, batch_size=batch_size, shuffle=True,  num_workers=0, pin_memory=False)
    val_loader   = DataLoader(val_ds,   batch_size=batch_size, shuffle=False, num_workers=0, pin_memory=False)

    return train_loader, val_loader, train_ds.classes


def print_dataset_info(loader: DataLoader, split: str, classes: list[str]):
    """Dataset ka overview print karo."""
    ds = loader.dataset
    print(f"\n  [{split}]")
    print(f"    Total images  : {len(ds):,}")
    print(f"    Batch size    : {loader.batch_size}")
    print(f"    Total batches : {len(loader)}")
    print(f"    Classes ({len(classes)}): {classes}")

    # Per-class count
    from collections import Counter
    counts = Counter(ds.targets)
    print(f"\n    Class distribution:")
    for idx, cls in enumerate(classes):
        bar = "█" * (counts[idx] // 3)
        print(f"      {cls:<40} {counts[idx]:>4}  {bar}")


def iterate_one_batch(loader: DataLoader, classes: list[str]):
    """Ek batch iterate karke shape dikhao — exactly like TF Dataset."""
    images, labels = next(iter(loader))
    print(f"\n  First batch shape:")
    print(f"    images : {list(images.shape)}  (batch, channels, height, width)")
    print(f"    labels : {list(labels.shape)}  → {[classes[l] for l in labels[:5].tolist()]}...")
    print(f"\n    Pixel value range: min={images.min():.3f}  max={images.max():.3f}  (normalized)")


def main():
    parser = argparse.ArgumentParser(description="AgriScan Dataset Loader Demo")
    parser.add_argument("--data",       default="rice_data",  help="Data folder (rice_data or cls_data)")
    parser.add_argument("--batch_size", type=int, default=32, help="Batch size")
    parser.add_argument("--imgsz",      type=int, default=224, help="Image size")
    args = parser.parse_args()

    print("\n" + "=" * 60)
    print("  AgriScan - PyTorch Dataset Loader")
    print(f"  (TF image_dataset_from_directory equivalent)")
    print("=" * 60)

    print(f"\n[→] Loading '{args.data}' (batch={args.batch_size}, imgsz={args.imgsz})...")

    train_loader, val_loader, classes = load_dataset(
        data_dir   = args.data,
        batch_size = args.batch_size,
        imgsz      = args.imgsz,
    )

    # ── Dataset info ───────────────────────────────────────────────────────────
    print_dataset_info(train_loader, "TRAIN", classes)
    print_dataset_info(val_loader,   "VAL",   classes)

    # ── Sample batch ──────────────────────────────────────────────────────────
    print(f"\n[→] Iterating one batch from train loader...")
    iterate_one_batch(train_loader, classes)

    print(f"\n[✓] Dataset ready! Use train_loader and val_loader in your training loop.")
    print(f"\n  Example usage in a training loop:")
    print("""
    for epoch in range(num_epochs):
        for images, labels in train_loader:   # ← exactly like TF Dataset
            optimizer.zero_grad()
            outputs = model(images)
            loss = criterion(outputs, labels)
            loss.backward()
            optimizer.step()
    """)
    print("=" * 60 + "\n")

    return train_loader, val_loader, classes


if __name__ == "__main__":
    main()
