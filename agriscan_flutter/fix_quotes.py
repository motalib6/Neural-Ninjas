import re

path = "lib/screens/result_screen.dart"
with open(path, "r", encoding="utf-8") as f:
    code = f.read()

# Fix string interpolations that use map indexing
code = re.sub(r"'([^']*)\$\{([^\}]+)\}([^']*)'", r'"\1${\2}\3"', code)

with open(path, "w", encoding="utf-8") as f:
    f.write(code)
