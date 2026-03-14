"""
================================================================
     AGRI MITRA - DATA SYNC VERIFICATION TOOL
     AI Engineer's Pre-Training Data Integrity Check
================================================================

Run this script from the project root directory:
    python check_data.py

It will scan all dataset directories, verify file counts,
check image-label alignment for YOLO, validate CSV files,
and produce a comprehensive report.
"""

import os
import sys
import io
from pathlib import Path
from collections import defaultdict

# Fix Windows console encoding
if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')

# ----------------------------------------------------------------
# CONFIG: Adjust paths if your project structure is different
# ----------------------------------------------------------------
PROJECT_ROOT = Path(__file__).parent.resolve()

# Supported image extensions
IMG_EXTENSIONS = {'.jpg', '.jpeg', '.png', '.bmp', '.tif', '.tiff', '.webp'}
# Supported label extensions (YOLO format)
LABEL_EXTENSIONS = {'.txt'}
# Supported tabular data extensions
CSV_EXTENSIONS = {'.csv', '.xlsx', '.xls', '.json'}


def print_header(title, width=64):
    """Print a styled section header."""
    print(f"\n{'=' * width}")
    print(f"  {title}")
    print(f"{'=' * width}")


def count_files(directory, extensions=None):
    """Recursively count files in a directory, optionally filtering by extension."""
    count = 0
    if not os.path.exists(directory):
        return 0
    for root, dirs, files in os.walk(directory):
        for f in files:
            if extensions is None:
                count += 1
            elif Path(f).suffix.lower() in extensions:
                count += 1
    return count


def get_file_list(directory, extensions):
    """Get set of filenames (without extension) in a directory."""
    names = set()
    if not os.path.exists(directory):
        return names
    for f in os.listdir(directory):
        if Path(f).suffix.lower() in extensions:
            names.add(Path(f).stem)
    return names


def format_size(size_bytes):
    """Convert bytes to human-readable format."""
    for unit in ['B', 'KB', 'MB', 'GB']:
        if size_bytes < 1024:
            return f"{size_bytes:.1f} {unit}"
        size_bytes /= 1024
    return f"{size_bytes:.1f} TB"


def get_dir_size(directory):
    """Calculate total size of a directory."""
    total = 0
    if not os.path.exists(directory):
        return 0
    for root, dirs, files in os.walk(directory):
        for f in files:
            fp = os.path.join(root, f)
            try:
                total += os.path.getsize(fp)
            except OSError:
                pass
    return total


def list_subdirs(directory):
    """List immediate subdirectories."""
    if not os.path.exists(directory):
        return []
    return [d for d in os.listdir(directory) if os.path.isdir(os.path.join(directory, d))]


# ----------------------------------------------------------------
# SECTION 1: DATASET DIRECTORIES CHECK
# ----------------------------------------------------------------
def check_datasets():
    print_header("1. DATASET DIRECTORIES STATUS")

    datasets = {
        "Rice Disease (Kaggle)": "data/rice-leaf-diseases",
        "Corn/Maize Disease (Kaggle)": "data/corn-or-maize-leaf-disease-dataset",
        "PlantVillage (Agriscan)": "agriscan_plant/PlantVillage",
        "Crop Yield - Indian States": "data/crop-yield-in-indian-states-dataset",
        "Crop Yield - General": "data/crop-yield-prediction-dataset",
        "Rice Data (Processed)": "rice_data",
        "Corn Data (Processed)": "corn_data",
        "Classification Data": "cls_data",
    }

    found = 0
    missing = 0
    results = {}

    for name, rel_path in datasets.items():
        full_path = PROJECT_ROOT / rel_path
        if full_path.exists():
            total_files = count_files(str(full_path))
            img_count = count_files(str(full_path), IMG_EXTENSIONS)
            csv_count = count_files(str(full_path), CSV_EXTENSIONS)
            dir_size = format_size(get_dir_size(str(full_path)))
            subdirs = list_subdirs(str(full_path))

            print(f"  [OK] {name}")
            print(f"       Path: {rel_path}")
            print(f"       Total Files: {total_files} | Images: {img_count} | CSVs: {csv_count} | Size: {dir_size}")
            if subdirs:
                print(f"       Classes/Subdirs: {', '.join(subdirs[:8])}")
                if len(subdirs) > 8:
                    print(f"       ... and {len(subdirs) - 8} more")
            found += 1
            results[name] = {"status": "FOUND", "files": total_files, "images": img_count}
        else:
            print(f"  [MISSING] {name}")
            print(f"       Expected Path: {rel_path}")
            print(f"       ACTION: Download or move dataset to this location")
            missing += 1
            results[name] = {"status": "MISSING", "files": 0, "images": 0}

    print(f"\n  >> Summary: {found} found, {missing} missing out of {len(datasets)} datasets")
    return results


# ----------------------------------------------------------------
# SECTION 2: YOLO IMAGE-LABEL SYNC CHECK
# ----------------------------------------------------------------
def check_yolo_sync():
    print_header("2. YOLOv8 IMAGE <-> LABEL SYNC CHECK (Object Detection)")

    splits = ["train", "val"]
    yolo_ok = True

    for split in splits:
        img_dir = PROJECT_ROOT / "data" / "images" / split
        lbl_dir = PROJECT_ROOT / "data" / "labels" / split

        print(f"\n  [{split.upper()}]")

        if not img_dir.exists():
            print(f"    [MISSING] Image dir: data/images/{split}")
            yolo_ok = False
            continue
        if not lbl_dir.exists():
            print(f"    [MISSING] Label dir: data/labels/{split}")
            yolo_ok = False
            continue

        images = get_file_list(str(img_dir), IMG_EXTENSIONS)
        labels = get_file_list(str(lbl_dir), LABEL_EXTENSIONS)

        imgs_without_labels = images - labels
        labels_without_imgs = labels - images

        print(f"    Images: {len(images)}")
        print(f"    Labels: {len(labels)}")

        if len(images) == len(labels) and not imgs_without_labels and not labels_without_imgs:
            print(f"    [OK] PERFECT SYNC! Every image has a matching label.")
        else:
            yolo_ok = False
            if imgs_without_labels:
                print(f"    [WARNING] {len(imgs_without_labels)} images WITHOUT labels:")
                for name in list(imgs_without_labels)[:5]:
                    print(f"        - {name}")
                if len(imgs_without_labels) > 5:
                    print(f"        ... and {len(imgs_without_labels) - 5} more")

            if labels_without_imgs:
                print(f"    [WARNING] {len(labels_without_imgs)} labels WITHOUT images:")
                for name in list(labels_without_imgs)[:5]:
                    print(f"        - {name}")
                if len(labels_without_imgs) > 5:
                    print(f"        ... and {len(labels_without_imgs) - 5} more")

    # Check dataset.yaml
    yaml_path = PROJECT_ROOT / "data" / "dataset.yaml"
    if yaml_path.exists():
        print(f"\n  [OK] dataset.yaml found at: data/dataset.yaml")
    else:
        print(f"\n  [MISSING] dataset.yaml MISSING! YOLO training needs this file.")
        yolo_ok = False

    return yolo_ok


# ----------------------------------------------------------------
# SECTION 3: CLASSIFICATION DATA CHECK (Rice/Corn/PlantVillage)
# ----------------------------------------------------------------
def check_classification_data():
    print_header("3. CLASSIFICATION DATA CHECK (Image Classification)")

    cls_datasets = {
        "Rice Disease (Processed)": {
            "train": "rice_data/train",
            "val": "rice_data/val",
        },
        "Corn Disease (Processed)": {
            "train": "corn_data/train",
            "val": "corn_data/val",
        },
        "Classification Data (General)": {
            "train": "cls_data/train",
            "val": "cls_data/val",
        },
        "PlantVillage (Agriscan)": {
            "root": "agriscan_plant/PlantVillage",
        },
    }

    all_ok = True

    for name, paths in cls_datasets.items():
        print(f"\n  [{name}]")
        for split_name, rel_path in paths.items():
            full_path = PROJECT_ROOT / rel_path
            if full_path.exists():
                classes = list_subdirs(str(full_path))
                img_count = count_files(str(full_path), IMG_EXTENSIONS)
                print(f"    [OK] {split_name}: {img_count} images, {len(classes)} classes")
                if classes:
                    # Show per-class count
                    for cls_name in sorted(classes)[:10]:
                        cls_path = full_path / cls_name
                        cls_imgs = count_files(str(cls_path), IMG_EXTENSIONS)
                        print(f"       - {cls_name}: {cls_imgs} images")
                    if len(classes) > 10:
                        print(f"       ... and {len(classes) - 10} more classes")
            else:
                print(f"    [MISSING] {split_name}: {rel_path}")
                all_ok = False

    return all_ok


# ----------------------------------------------------------------
# SECTION 4: CSV/TABULAR DATA CHECK (Yield Prediction)
# ----------------------------------------------------------------
def check_tabular_data():
    print_header("4. TABULAR DATA CHECK (Yield/NPK Prediction)")

    csv_files = {
        "Crop Yield (Indian States)": "data/crop-yield-in-indian-states-dataset/crop_yield.csv",
        "Yield Data": "data/crop-yield-prediction-dataset/yield.csv",
        "Yield DataFrame": "data/crop-yield-prediction-dataset/yield_df.csv",
        "Pesticides Data": "data/crop-yield-prediction-dataset/pesticides.csv",
        "Rainfall Data": "data/crop-yield-prediction-dataset/rainfall.csv",
        "Temperature Data": "data/crop-yield-prediction-dataset/temp.csv",
    }

    found = 0
    for name, rel_path in csv_files.items():
        full_path = PROJECT_ROOT / rel_path
        if full_path.exists():
            size = format_size(full_path.stat().st_size)
            # Try to read first few lines to verify it's valid
            try:
                with open(full_path, 'r', encoding='utf-8', errors='ignore') as f:
                    header = f.readline().strip()
                    line_count = sum(1 for _ in f) + 1  # +1 for header
                cols = header.split(',')
                print(f"  [OK] {name}")
                print(f"       File: {rel_path} | Size: {size} | Rows: ~{line_count} | Cols: {len(cols)}")
                print(f"       Columns: {', '.join(cols[:6])}")
                if len(cols) > 6:
                    print(f"       ... and {len(cols) - 6} more columns")
            except Exception as e:
                print(f"  [WARNING] {name}: File exists but couldn't read ({e})")
            found += 1
        else:
            print(f"  [MISSING] {name}: ({rel_path})")

    print(f"\n  >> Summary: {found}/{len(csv_files)} tabular files found")
    return found == len(csv_files)


# ----------------------------------------------------------------
# SECTION 5: MODEL FILES CHECK
# ----------------------------------------------------------------
def check_model_files():
    print_header("5. MODEL FILES CHECK")

    model_files = {
        "YOLOv8 Nano (Detection)": "yolov8n.pt",
        "YOLOv8 Nano (Classification)": "yolov8n-cls.pt",
    }

    # Also check runs/ for trained models
    runs_dir = PROJECT_ROOT / "runs"

    for name, rel_path in model_files.items():
        full_path = PROJECT_ROOT / rel_path
        if full_path.exists():
            size = format_size(full_path.stat().st_size)
            print(f"  [OK] {name}: {rel_path} ({size})")
        else:
            print(f"  [MISSING] {name}: ({rel_path})")

    # Check for trained model checkpoints
    if runs_dir.exists():
        print(f"\n  Training Runs Found:")
        for run_type in list_subdirs(str(runs_dir)):
            run_type_path = runs_dir / run_type
            for run_name in list_subdirs(str(run_type_path)):
                run_path = run_type_path / run_name
                best_pt = run_path / "weights" / "best.pt"
                last_pt = run_path / "weights" / "last.pt"
                if best_pt.exists():
                    size = format_size(best_pt.stat().st_size)
                    print(f"    [OK] {run_type}/{run_name}/weights/best.pt ({size})")
                if last_pt.exists():
                    size = format_size(last_pt.stat().st_size)
                    print(f"    [OK] {run_type}/{run_name}/weights/last.pt ({size})")
    else:
        print(f"\n  [INFO] No training runs found (runs/ directory missing)")


# ----------------------------------------------------------------
# SECTION 6: KAGGLEHUB CACHE CHECK
# ----------------------------------------------------------------
def check_kagglehub_cache():
    print_header("6. KAGGLEHUB CACHE CHECK")

    # Default Kagglehub cache locations
    home = Path.home()
    cache_paths = [
        home / ".cache" / "kagglehub" / "datasets",
        home / ".kaggle" / "datasets",
    ]

    cache_found = False
    for cache_dir in cache_paths:
        if cache_dir.exists():
            cache_found = True
            print(f"  [CACHE] Found at: {cache_dir}")
            datasets = list_subdirs(str(cache_dir))
            for ds in datasets[:10]:
                ds_path = cache_dir / ds
                total_files = count_files(str(ds_path))
                print(f"     - {ds}/ ({total_files} files)")
            if len(datasets) > 10:
                print(f"     ... and {len(datasets) - 10} more")

    if not cache_found:
        print(f"  [INFO] No Kagglehub cache found (this is normal if data is already in project)")

    # Check dataset_path.txt
    dspath = PROJECT_ROOT / "dataset_path.txt"
    if dspath.exists():
        with open(dspath, 'r') as f:
            cached_path = f.read().strip()
        print(f"\n  [NOTE] dataset_path.txt points to: {cached_path}")
        if os.path.exists(cached_path):
            total = count_files(cached_path)
            print(f"     [OK] Path EXISTS ({total} files)")
        else:
            print(f"     [MISSING] Path does NOT exist! Data may have been moved or cleaned.")


# ----------------------------------------------------------------
# SECTION 7: FINAL HEALTH REPORT
# ----------------------------------------------------------------
def print_final_report(dataset_results, yolo_ok, cls_ok, tabular_ok):
    print_header("FINAL DATA HEALTH REPORT")

    issues = []

    # Check datasets
    missing_datasets = [name for name, info in dataset_results.items() if info["status"] == "MISSING"]
    if missing_datasets:
        issues.append(f"  [X] {len(missing_datasets)} dataset(s) MISSING: {', '.join(missing_datasets)}")

    # Check YOLO
    if not yolo_ok:
        issues.append("  [X] YOLO image-label sync has issues (see Section 2)")

    # Check classification
    if not cls_ok:
        issues.append("  [X] Classification data has missing splits (see Section 3)")

    # Check tabular
    if not tabular_ok:
        issues.append("  [X] Some CSV/tabular files are missing (see Section 4)")

    if not issues:
        print("""
  ================================================================
  |          ALL DATA SYNCED PERFECTLY!                           |
  |                                                              |
  |  Aapka saara data sahi jagah par hai.                        |
  |  Aap confidently model training shuru kar sakte hain!        |
  ================================================================
        """)
    else:
        print(f"\n  WARNING: {len(issues)} ISSUE(S) FOUND:\n")
        for issue in issues:
            print(issue)
        print("""
  ================================================================
  |  FIX KARNE KE LIYE:                                         |
  |                                                              |
  |  1. Missing datasets ko kagglehub se download karein        |
  |  2. Ya phir cache folder se project mein move karein:       |
  |                                                              |
  |     import shutil, kagglehub                                |
  |     path = kagglehub.dataset_download("dataset_name")       |
  |     shutil.move(path, "data/target_folder")                 |
  |                                                              |
  |  3. Image-Label mismatch ho to orphan files hatayein        |
  ================================================================
        """)


# ----------------------------------------------------------------
# MAIN EXECUTION
# ----------------------------------------------------------------
def main():
    print(f"""
================================================================
     AGRI MITRA - DATA SYNC VERIFICATION TOOL
     AI Engineer's Pre-Training Data Integrity Check
================================================================
  Project Root: {str(PROJECT_ROOT)}
================================================================
    """)

    # Run all checks
    dataset_results = check_datasets()
    yolo_ok = check_yolo_sync()
    cls_ok = check_classification_data()
    tabular_ok = check_tabular_data()
    check_model_files()
    check_kagglehub_cache()

    # Final report
    print_final_report(dataset_results, yolo_ok, cls_ok, tabular_ok)


if __name__ == "__main__":
    main()
