import os
import re

def fix_file(filepath):
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()

    # Fix: remove 'show ...' from material.dart imports
    new_content = re.sub(r"import 'package:flutter/material.dart' show[^;]+;", "import 'package:flutter/material.dart';", content)

    # Fix relative imports for theme
    if 'lib/screens/android' in filepath.replace('\\', '/'):
        new_content = new_content.replace("import '../theme/m3_theme.dart'", "import '../../theme/m3_theme.dart'")
    if 'lib/screens/ios' in filepath.replace('\\', '/'):
        new_content = new_content.replace("import '../theme/ios_theme.dart'", "import '../../theme/ios_theme.dart'")

    if content != new_content:
        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(new_content)
        print(f"Fixed {filepath}")

def main():
    base_dir = r"c:\Users\91720\gecwp\HYPERSPACE-INNOVATION-HACKATHON-2026-hackthon\agriscan_flutter\lib"
    for root, dirs, files in os.walk(base_dir):
        for file in files:
            if file.endswith(".dart"):
                fix_file(os.path.join(root, file))

if __name__ == "__main__":
    main()
