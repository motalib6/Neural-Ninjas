import sys

app_path = "app.py"
rep_path = "replacement.py"

with open(app_path, "r", encoding="utf-8") as f:
    lines = f.readlines()

with open(rep_path, "r", encoding="utf-8") as f:
    replacement = f.read()

start_idx = -1
end_idx = -1

for i, line in enumerate(lines):
    if line.startswith("@app.route('/scan', methods=['POST'])"):
        if start_idx == -1:
            start_idx = i

if start_idx != -1:
    for i in range(start_idx, len(lines)):
        if "for i in range(29, -1, -1)" in lines[i]:
            end_idx = i + 2
            break

if start_idx != -1 and end_idx != -1:
    new_lines = lines[:start_idx] + [replacement + "\n"] + lines[end_idx:]
    with open(app_path, "w", encoding="utf-8") as f:
        f.writelines(new_lines)
    print(f"Successfully replaced from line {start_idx+1} to {end_idx}")
else:
    print(f"Failed to find bounds. start: {start_idx}, end: {end_idx}")
