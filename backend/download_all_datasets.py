"""
AgriScan - Download All Kaggle Datasets
"""
import kagglehub
from pathlib import Path

datasets = [
    ("smaranjitghose/corn-or-maize-leaf-disease-dataset", "corn"),
    ("vbookshelf/rice-leaf-diseases",                     "rice"),
    ("patelris/crop-yield-prediction-dataset",            "yield_csv"),
    ("akshatgupta7/crop-yield-in-indian-states-dataset",  "indian_yield_csv"),
]

print("Downloading datasets...\n")
paths = {}
for slug, name in datasets:
    print(f"[→] {slug}")
    try:
        p = kagglehub.dataset_download(slug)
        paths[name] = p
        print(f"    ✓ {p}\n")
    except Exception as e:
        print(f"    ✗ FAILED: {e}\n")

print("\n=== STRUCTURE PREVIEW ===")
for name, p in paths.items():
    root = Path(p)
    all_items = sorted(root.rglob("*"))
    dirs  = [x for x in all_items if x.is_dir()]
    files = [x for x in all_items if x.is_file()]
    imgs  = [f for f in files if f.suffix.lower() in (".jpg",".jpeg",".png")]
    csvs  = [f for f in files if f.suffix.lower() == ".csv"]
    print(f"\n[{name}]  path={p}")
    print(f"  Folders : {len(dirs)}   Images: {len(imgs)}   CSVs: {len(csvs)}")
    for d in sorted(dirs)[:8]:
        rel = d.relative_to(root)
        img_count = len(list(d.glob("*.jpg"))) + len(list(d.glob("*.JPG"))) + len(list(d.glob("*.png")))
        print(f"    {rel}/  ({img_count} imgs)")
    for c in csvs[:5]:
        print(f"    CSV: {c.relative_to(root)}")
