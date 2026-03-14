"""
Setup rice-leaf-diseases dataset into rice_data/train/<class> / rice_data/val/<class>
for YOLOv8 classification training.
"""
import shutil
import random
from pathlib import Path

SRC  = Path(r"C:\Users\91720\.cache\kagglehub\datasets\vbookshelf\rice-leaf-diseases\versions\1\rice_leaf_diseases")
DEST = Path(__file__).parent.parent / "rice_data"
SEED = 42
VAL  = 0.2

random.seed(SEED)

classes = sorted(d.name for d in SRC.iterdir() if d.is_dir())
print(f"\nRice Leaf Disease Dataset Setup")
print(f"Classes ({len(classes)}): {classes}\n")

total_train = total_val = 0

for cls in classes:
    imgs = sorted((SRC / cls).glob("*"))
    imgs = [f for f in imgs if f.suffix.lower() in (".jpg", ".jpeg", ".png")]
    random.shuffle(imgs)

    n_val   = max(1, int(len(imgs) * VAL))
    val_imgs = imgs[:n_val]
    trn_imgs = imgs[n_val:]

    for split, files in [("train", trn_imgs), ("val", val_imgs)]:
        out = DEST / split / cls
        out.mkdir(parents=True, exist_ok=True)
        for f in files:
            shutil.copy2(f, out / f.name)

    total_train += len(trn_imgs)
    total_val   += len(val_imgs)
    print(f"  {cls:<30}  train={len(trn_imgs):>3}  val={n_val:>2}")

print(f"\n  TOTAL  train={total_train}  val={total_val}")
print(f"\n[✓] rice_data/ ready → {DEST.resolve()}")
