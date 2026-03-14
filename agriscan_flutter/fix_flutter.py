import os
import re

def fix_file(filepath):
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()

    # Pattern 1: Missing .animate() and extra ); for Tweens
    # Example: _anim = Tween<double>(begin: 0, end: widget.value / 100)\n        );
    # Target: _anim = Tween<double>(begin: 0, end: widget.value / 100).animate(_ctrl);
    
    # Try to find the controller name. Usually it's _ctrl or _controller or _cardCtrl etc.
    # Look for AnimationController declaration
    controller_match = re.search(r'late AnimationController (\w+);', content)
    if not controller_match:
        controller_match = re.search(r'AnimationController\((?:.|\n)*?vsync: this', content) # maybe initialized directly
        # If still not found, guess _ctrl or _controller based on usage
    
    ctrl_name = controller_match.group(1) if controller_match and controller_match.groups() else "_ctrl"
    # Overwrite ctrl_name if we see another common one
    if "_controller" in content and "_ctrl" not in content: ctrl_name = "_controller"
    if "_entryCtrl" in content: ctrl_name = "_entryCtrl"
    if "_cardCtrl" in content: ctrl_name = "_cardCtrl"
    if "_listCtrl" in content: ctrl_name = "_listCtrl"
    if "_ringCtrl" in content: ctrl_name = "_ringCtrl"

    # Fix: _anim = Tween<...>(...)\s*);
    def dummy_replacer(match):
        prefix = match.group(1)
        tween_call = match.group(2)
        # Check if it already has .animate
        if ".animate" in tween_call:
            return match.group(0)
        return f"{prefix}{tween_call}.animate({ctrl_name});"

    new_content = re.sub(r'(_anim\s*=\s*)(Tween<[^>]+>\([^)]+\))\s*\);', dummy_replacer, content)
    new_content = re.sub(r'(_animation\s*=\s*)(Tween<[^>]+>\([^)]+\))\s*\);', dummy_replacer, new_content)
    new_content = re.sub(r'(_slideAnim\s*=\s*)(Tween<[^>]+>\([^)]+\))\s*\);', dummy_replacer, new_content)
    new_content = re.sub(r'(_fadeAnim\s*=\s*)(Tween<[^>]+>\([^)]+\))\s*\);', dummy_replacer, new_content)
    
    # Also handle multiline version
    new_content = re.sub(r'(_anim\s*=\s*)(Tween<[^>]+>\([^)]+\))\s*\n\s*\);', lambda m: f"{m.group(1)}{m.group(2)}.animate({ctrl_name});", new_content)

    # Fix ImageFilter
    new_content = new_content.replace('filter: ImageFilter,', 'filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),')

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
