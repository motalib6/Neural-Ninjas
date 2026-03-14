import os
import codecs

# Fix drone_pipeline_service.py
drone_file = r"c:\Users\91720\gecwp\HYPERSPACE-INNOVATION-HACKATHON-2026-hackthon\backend\services\drone_pipeline_service.py"
with open(drone_file, 'r', encoding='utf-8') as f:
    lines = f.readlines()

new_lines = []
in_try = False
try_start_line = 104 # 0-indexed, so line 105
try_end_line = 224 # 0-indexed, so line 225

for i, line in enumerate(lines):
    if i == try_start_line and line.strip() == "try:":
        new_lines.append(line)
        in_try = True
    elif in_try and i <= try_end_line:
        # Check if the line is not empty
        if line.strip():
            # Add 4 spaces of indentation
            new_lines.append("    " + line)
        else:
            new_lines.append(line)
    elif i > try_end_line and in_try:
        in_try = False
        new_lines.append(line)
    else:
        new_lines.append(line)
        
with open(drone_file, 'w', encoding='utf-8') as f:
    f.writelines(new_lines)

# Fix main.dart text encoding
dart_file = r"c:\Users\91720\gecwp\HYPERSPACE-INNOVATION-HACKATHON-2026-hackthon\agriscan_flutter\lib\main.dart"
with codecs.open(dart_file, 'r', encoding='utf-16le') as f:
    content = f.read()

# Try to clean up null bytes if interpreted as normal text 
# (though reading as utf-16le should have fixed it unless it was double encoded)
content = content.replace('\x00', '')

with codecs.open(dart_file, 'w', encoding='utf-8') as f:
    f.write(content)

print("Files fixed.")
