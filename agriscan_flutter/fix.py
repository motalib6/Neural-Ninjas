import os

path = "lib/screens/result_screen.dart"
with open(path, "r", encoding="utf-8") as f:
    lines = f.readlines()

new_lines = []
for line in lines:
    # Revert bad string replacements made by previous python scripts
    line = line.replace('''""\${''', '''\${''')
    line = line.replace('''}"''', '''}' ''') # roughly
    
    # Actually just string replace all `\${` to `${`
    line = line.replace("\\\${", "${")
    line = line.replace("\\$", "$")
    
    # The previous regex script:
    # content = re.sub(r"'([^']*)\$\{([^\}]+)\}([^']*)'", r'"\1${\2}\3"', code)
    # This might have changed 'something${var}something' to "something${var}something"
    # But it also messed up single quotes. Let's fix specific lines that broke the build.
    
    new_lines.append(line)

with open(path, "w", encoding="utf-8") as f:
    f.writelines(new_lines)
