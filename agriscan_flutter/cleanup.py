import os
import re

def process_file(filepath):
    with open(filepath, 'r', encoding='utf-8', errors='ignore') as f:
        content = f.read()

    # REMOVE imports
    import_removals = [
        r"import 'package:flutter_animate/flutter_animate.dart';",
        r"import 'package:animate_do/animate_do.dart';",
        r"import 'package:shimmer/shimmer.dart';",
        r"import 'package:lottie/lottie.dart';",
        r"import 'package:google_fonts/google_fonts.dart';",
        r"import '../theme/app_colors.dart';",
        r"import '../theme/app_text.dart';",
        r"import '../theme/app_theme.dart';",
        r"import '../widgets/glass_card.dart';",
        r"import '../widgets/animated_ring.dart';",
        r"import '../widgets/gradient_button.dart';",
        r"import '../widgets/shimmer_card.dart';",
        r"import '../widgets/live_badge.dart';",
        r"import '../widgets/counting_number.dart';",
        r"import '../utils/app_routes.dart';",
        r"import '../../theme/app_colors.dart';",
        r"import '../../theme/app_text.dart';",
        r"import '../../theme/app_theme.dart';",
        r"import '../../widgets/glass_card.dart';",
        r"import '../../widgets/animated_ring.dart';",
        r"import '../../widgets/gradient_button.dart';",
        r"import '../../widgets/shimmer_card.dart';",
        r"import '../../widgets/live_badge.dart';",
        r"import '../../widgets/counting_number.dart';",
        r"import '../../utils/app_routes.dart';"
    ]

    for imp in import_removals:
        content = content.replace(imp + '\n', '')
        content = content.replace(imp, '')

    # REPLACE widgets
    content = content.replace('GlassCard', 'Card')
    
    # GradientButton(label: X, onPressed: ...) -> ElevatedButton(onPressed: ..., child: Text(X))
    # Basic textual match for GradientButton
    content = re.sub(r'GradientButton\(\s*label:\s*([^,]+)(,\s*onPressed:\s*([^)]+))?\)', r'ElevatedButton(onPressed: \3, child: Text(\1))', content)
    # the reverse
    content = re.sub(r'GradientButton\(\s*onPressed:\s*([^,]+),\s*label:\s*([^)]+)\)', r'ElevatedButton(onPressed: \1, child: Text(\2))', content)

    # AnimatedRing
    content = re.sub(r'AnimatedRing\(\s*score:\s*([^,)]+)[^)]*\)', r'CircularProgressIndicator(value: (\1)/100)', content)
    
    content = content.replace('ShimmerCard()', 'CircularProgressIndicator()')
    content = content.replace('LiveBadge()', "Container(color: Colors.red, child: Text('LIVE'))")
    content = re.sub(r"CountingNumber\(\s*target:\s*([^,)\s]+)[^)]*\)", r"Text('\1')", content)

    # REPLACE colors
    replacements = {
        'AppColors.bgSurface': 'Colors.white',
        'AppColors.bgCard': 'Colors.white',
        'AppColors.bgDeep': 'Colors.white',
        'AppColors.bgCardAlt': 'Colors.white',
        'AppColors.green800': 'const Color(0xFF1B5E20)',
        'AppColors.green700': 'const Color(0xFF2E7D32)',
        'AppColors.gold': 'Colors.amber',
        'AppColors.greenLime': 'Colors.lightGreen',
        'AppColors.textPrimary': 'Colors.black',
        'AppColors.textSecondary': 'Colors.grey',
        'AppColors.textMuted': 'Colors.grey',
        'AppColors.glassBorder': 'Colors.grey.shade300',
        'AppColors.danger': 'Colors.red',
        'AppColors.success': 'Colors.green',
        'AppColors.warning': 'Colors.orange',
    }
    for k, v in replacements.items():
        content = content.replace(k, v)

    # REMOVE animation chains
    removals = [r'\.animate\([^)]*\)', r'\.animate\(\)', 
                r'\.fadeIn\([^)]*\)', r'\.fadeIn\(\)', 
                r'\.slideY\([^)]*\)', r'\.slideY\(\)',
                r'\.slideX\([^)]*\)', r'\.slideX\(\)',
                r'\.scale\([^)]*\)', r'\.scale\(\)',
                r'\.shimmer\([^)]*\)', r'\.shimmer\(\)',
                r'\.blur\([^)]*\)', r'\.blur\(\)',
                r'\.fade\([^)]*\)', r'\.fade\(\)']
    for rm in removals:
        content = re.sub(rm, '', content)

    # REPLACE text styles
    text_styles = {
        'AppText.displayXL': 'const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)',
        'AppText.headingXL': 'const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)',
        'AppText.headingL': 'const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)',
        'AppText.headingM': 'const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)',
        'AppText.bodyL': 'const TextStyle(fontSize: 16)',
        'AppText.bodyM': 'const TextStyle(fontSize: 14)',
        'AppText.bodyS': 'const TextStyle(fontSize: 12, color: Colors.grey)',
        'AppText.numXL': 'const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)',
        'AppText.numL': 'const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)',
        'AppText.numM': 'const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)',
        'AppText.label': 'const TextStyle(fontSize: 11, color: Colors.grey)',
    }
    for k, v in text_styles.items():
        content = content.replace(k, v)

    # Replace GoogleFonts.something(...) with TextStyle(...)
    content = re.sub(r'GoogleFonts\.[a-zA-Z]+\(', 'TextStyle(', content)
    # Remove any trailing .animate() ... etc
    # To be safe, run removals again just in case
    for rm in removals:
        content = re.sub(rm, '', content)

    with open(filepath, 'w', encoding='utf-8') as f:
        f.write(content)

for root, _, files in os.walk('lib'):
    for file in files:
        if file.endswith('.dart'):
            process_file(os.path.join(root, file))
