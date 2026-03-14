"""
AgriScan - Dataset Setup Script
================================
Ye script:
1. Kaggle se PlantDisease dataset download karta hai (agar already nahi hai)
2. PlantVillage classification dataset se YOLO format labels generate karta hai
3. Train/Val split create karta hai (80/20)
4. Images aur Labels ka sync verify karta hai
"""

import os
import sys
import shutil
import json
import random
from pathlib import Path

# ── Paths ──────────────────────────────────────────────────────────────────────
WORKSPACE = Path(__file__).parent.parent
DATA_DIR   = WORKSPACE / "data"
IMG_TRAIN  = DATA_DIR / "images" / "train"
IMG_VAL    = DATA_DIR / "images" / "val"
LBL_TRAIN  = DATA_DIR / "labels" / "train"
LBL_VAL    = DATA_DIR / "labels" / "val"
PLANT_VILLAGE = IMG_TRAIN / "PlantVillage"

# ── Kaggle Download (agar images nahi hain) ────────────────────────────────────
def download_dataset_if_missing():
    """Kaggle se dataset download karo agar images missing hain."""
    # Un images ko count karo jo already exist karti hain
    existing = list(IMG_TRAIN.rglob("*.jpg")) + list(IMG_TRAIN.rglob("*.JPG")) + \
               list(IMG_TRAIN.rglob("*.jpeg")) + list(IMG_TRAIN.rglob("*.png"))
    
    if len(existing) > 1000:
        print(f"[✓] Dataset already present: {len(existing):,} images found — skipping download.")
        return True

    print("[↓] Downloading PlantDisease dataset from Kaggle...")
    kaggle_json = Path.home() / ".kaggle" / "kaggle.json"
    if not kaggle_json.exists():
        print("[✗] kaggle.json not found at ~/.kaggle/kaggle.json")
        print("    Please copy your kaggle.json there first.")
        return False

    try:
        import kagglehub
        path = kagglehub.dataset_download("emmarex/plantdisease")
        print(f"[✓] Downloaded to: {path}")
        # Move/copy downloaded images to our data folder
        _move_kagglehub_to_project(Path(path))
        return True
    except Exception as e:
        print(f"[!] kagglehub failed ({e}), trying kaggle CLI...")
        os.makedirs(DATA_DIR, exist_ok=True)
        ret = os.system(f'kaggle datasets download -d emmarex/plantdisease -p "{DATA_DIR}" --unzip')
        return ret == 0


def _move_kagglehub_to_project(src: Path):
    """kagglehub cache se project data folder mein files move karo."""
    dest = PLANT_VILLAGE
    dest.mkdir(parents=True, exist_ok=True)
    for item in src.rglob("*"):
        if item.is_file() and item.suffix.lower() in ('.jpg', '.jpeg', '.png'):
            rel = item.relative_to(src)
            target = dest / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(item, target)
    print(f"[✓] Moved images → {dest}")


# ── Class Map ──────────────────────────────────────────────────────────────────
def build_class_map() -> dict[str, int]:
    """PlantVillage folder names se class IDs generate karo."""
    if not PLANT_VILLAGE.exists():
        print(f"[✗] PlantVillage folder not found: {PLANT_VILLAGE}")
        return {}
    
    # Collect class names from both top-level and nested PlantVillage dirs
    # but exclude the nested "PlantVillage" folder itself as a class name
    top_classes = {
        d.name for d in PLANT_VILLAGE.iterdir()
        if d.is_dir() and not d.name.startswith('.') and d.name != "PlantVillage"
    }
    nested_pv = PLANT_VILLAGE / "PlantVillage"
    nested_classes = set()
    if nested_pv.is_dir():
        nested_classes = {
            d.name for d in nested_pv.iterdir()
            if d.is_dir() and not d.name.startswith('.')
        }
    classes = sorted(top_classes | nested_classes)
    
    # Remove duplicate nested folder from the flat list
    class_map = {name: idx for idx, name in enumerate(classes)}
    
    # Save classes.txt for YOLO
    classes_file = DATA_DIR / "classes.txt"
    classes_file.write_text("\n".join(classes))
    print(f"[✓] {len(class_map)} classes saved → {classes_file}")
    
    # Save dataset.yaml for YOLOv8
    yaml_content = f"""# AgriScan PlantVillage Dataset
path: {DATA_DIR.as_posix()}
train: images/train
val:   images/val

nc: {len(class_map)}
names:
{chr(10).join(f'  {i}: {n}' for n, i in class_map.items())}
"""
    yaml_file = DATA_DIR / "dataset.yaml"
    yaml_file.write_text(yaml_content)
    print(f"[✓] dataset.yaml saved → {yaml_file}")
    
    return class_map


# ── YOLO Label Generation ──────────────────────────────────────────────────────
def generate_yolo_labels(class_map: dict[str, int]):
    """
    PlantVillage classification images ke liye YOLO format labels generate karo.
    Kyunki ye classification dataset hai, poori image ek bounding box hai (cx=0.5, cy=0.5, w=1.0, h=1.0).
    Nested PlantVillage/PlantVillage/ structure ko bhi handle karta hai.
    """
    LBL_TRAIN.mkdir(parents=True, exist_ok=True)
    LBL_VAL.mkdir(parents=True, exist_ok=True)

    generated = 0
    skipped   = 0

    # Collect all class directories — handles both flat and nested structures
    # e.g. PlantVillage/<class>/ AND PlantVillage/PlantVillage/<class>/
    class_dirs_to_scan: list[tuple[str, int]] = []

    for class_name, class_id in class_map.items():
        # Top-level classes
        top = PLANT_VILLAGE / class_name
        if top.is_dir():
            class_dirs_to_scan.append((top, class_id))
        # Nested: PlantVillage/PlantVillage/<class>/
        nested = PLANT_VILLAGE / "PlantVillage" / class_name
        if nested.is_dir():
            class_dirs_to_scan.append((nested, class_id))

    for class_dir, class_id in class_dirs_to_scan:
        images = [
            f for f in class_dir.iterdir()
            if f.suffix.lower() in ('.jpg', '.jpeg', '.png')
        ]

        for img_path in images:
            # YOLO label: <class_id> <cx> <cy> <width> <height>  (normalized 0-1)
            label_line = f"{class_id} 0.5 0.5 1.0 1.0\n"
            label_file = LBL_TRAIN / f"{img_path.stem}.txt"

            if label_file.exists():
                skipped += 1
                continue

            label_file.write_text(label_line)
            generated += 1

    print(f"[✓] Labels: {generated:,} generated, {skipped:,} already existed → {LBL_TRAIN}")


# ── Train / Val Split ──────────────────────────────────────────────────────────
def create_train_val_split(val_ratio: float = 0.2, seed: int = 42):
    """
    Training images ka 20% validation mein move karo.
    Images aur unke corresponding labels dono move honge.
    """
    IMG_VAL.mkdir(parents=True, exist_ok=True)
    LBL_VAL.mkdir(parents=True, exist_ok=True)
    
    # Existing val images check karo
    existing_val = list(IMG_VAL.rglob("*.jpg")) + list(IMG_VAL.rglob("*.png"))
    if len(existing_val) > 100:
        print(f"[i] Val split already exists ({len(existing_val):,} images) — skipping split.")
        return
    
    random.seed(seed)
    
    # PlantVillage ke andar har class folder se split karo (stratified)
    moved_imgs   = 0
    moved_labels = 0
    
    for class_dir in sorted(PLANT_VILLAGE.iterdir()):
        if not class_dir.is_dir():
            continue
        
        images = [
            f for f in class_dir.iterdir()
            if f.suffix.lower() in ('.jpg', '.jpeg', '.png')
        ]
        random.shuffle(images)
        val_count = max(1, int(len(images) * val_ratio))
        val_images = images[:val_count]
        
        # Val class dir
        val_class_dir = IMG_VAL / "PlantVillage" / class_dir.name
        val_class_dir.mkdir(parents=True, exist_ok=True)
        
        for img in val_images:
            # Move image
            shutil.move(str(img), val_class_dir / img.name)
            moved_imgs += 1
            
            # Move corresponding label
            lbl_src = LBL_TRAIN / f"{img.stem}.txt"
            if lbl_src.exists():
                shutil.move(str(lbl_src), LBL_VAL / f"{img.stem}.txt")
                moved_labels += 1
    
    print(f"[✓] Val split: {moved_imgs:,} images + {moved_labels:,} labels moved → {IMG_VAL}")


# ── Impact / Sync Check ────────────────────────────────────────────────────────
def verify_sync():
    """Images aur labels ka sync verify karo."""
    print("\n" + "="*60)
    print("  SYNC VERIFICATION REPORT")
    print("="*60)
    
    for split, img_dir, lbl_dir in [
        ("TRAIN", IMG_TRAIN, LBL_TRAIN),
        ("VAL",   IMG_VAL,   LBL_VAL),
    ]:
        imgs = {}
        for f in img_dir.rglob("*"):
            if f.suffix.lower() in ('.jpg', '.jpeg', '.png') and f.is_file():
                imgs[f.stem] = f
        
        lbls = {}
        for f in lbl_dir.rglob("*.txt"):
            lbls[f.stem] = f
        
        matched   = set(imgs.keys()) & set(lbls.keys())
        img_only  = set(imgs.keys()) - set(lbls.keys())
        lbl_only  = set(lbls.keys()) - set(imgs.keys())
        
        print(f"\n[{split}]")
        print(f"  Total Images : {len(imgs):>8,}")
        print(f"  Total Labels : {len(lbls):>8,}")
        print(f"  ✓ Matched    : {len(matched):>8,}")
        print(f"  ✗ Img w/o lbl: {len(img_only):>8,}")
        print(f"  ✗ Lbl w/o img: {len(lbl_only):>8,}")
        
        # First 5 matched pairs
        print(f"\n  Sample matched pairs (first 5):")
        for stem in sorted(matched)[:5]:
            print(f"    Image : {imgs[stem].relative_to(img_dir)}")
            print(f"    Label : {lbls[stem].relative_to(lbl_dir)}")
            print()
    
    print("="*60)


# ── Class Distribution ─────────────────────────────────────────────────────────
def show_class_distribution():
    """Har class mein kitni images hain yeh dikhao."""
    if not PLANT_VILLAGE.exists():
        return
    
    print("\n  CLASS DISTRIBUTION (Train)")
    print("  " + "-"*40)
    
    total = 0
    for class_dir in sorted(PLANT_VILLAGE.iterdir()):
        if not class_dir.is_dir():
            continue
        count = sum(1 for f in class_dir.iterdir() if f.suffix.lower() in ('.jpg', '.jpeg', '.png'))
        total += count
        bar = "█" * (count // 200)
        print(f"  {class_dir.name[:42]:<42} {count:>5} {bar}")
    
    print(f"  {'TOTAL':<42} {total:>5}")


# ── Main ───────────────────────────────────────────────────────────────────────
def main():
    print("\n" + "="*60)
    print("  AgriScan - Dataset Setup")
    print("="*60 + "\n")
    
    # Step 1: Download if missing
    if not download_dataset_if_missing():
        sys.exit(1)
    
    # Step 2: Build class map + save files
    class_map = build_class_map()
    if not class_map:
        sys.exit(1)
    
    # Step 3: Generate YOLO labels
    print("\n[→] Generating YOLO format labels...")
    generate_yolo_labels(class_map)
    
    # Step 4: Create train/val split
    print("\n[→] Creating train/val split (80/20)...")
    create_train_val_split(val_ratio=0.2)
    
    # Step 5: Verify sync
    verify_sync()
    
    # Step 6: Show class distribution
    show_class_distribution()
    
    print("\n[✓] Setup complete! Dataset is ready for YOLOv8 training.")
    print(f"    dataset.yaml → {DATA_DIR / 'dataset.yaml'}")


if __name__ == "__main__":
    main()
