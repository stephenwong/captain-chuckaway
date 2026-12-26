#!/bin/bash
# Quick checks to run before the game's tests. Changes nothing, and takes a second or two.
#   1. Ruff looks for mistakes in the Python scripts. ruff.toml has its rules.
#   2. The linter in GDQuest's GDScript Formatter does the same for the game's scripts.
#   3. The document checks look at the decision records, file names and backlog.
# Needs uv, Python 3, curl and unzip, on 64-bit Linux or WSL. The first run downloads the first two tools.
cd "$(dirname "$0")/.." || exit 1
ruff=0.17.8
gdscript=0.28.0
gdscript_sum=c59a96c0de55f98568945eb60c91de6d20e994545cb36145425ec1558174de04
failed=

echo "== Python"
uvx "ruff@$ruff" check --quiet --no-cache . && echo "Fine" || failed=yes

echo "== GDScript"
# Fetched once, and only used if it is exactly the file that was tried for this project.
linter="${XDG_CACHE_HOME:-$HOME/.cache}/captain-chuckaway/gdscript-formatter-$gdscript"
if [ ! -x "$linter" ]; then
  new=$(mktemp -d)
  name=gdscript-formatter-$gdscript-linux-x86_64
  curl -fsSL -o "$new/tool.zip" "https://github.com/GDQuest/GDScript-formatter/releases/download/$gdscript/$name.zip" \
    && echo "$gdscript_sum  $new/tool.zip" | sha256sum --check --quiet \
    && unzip -q "$new/tool.zip" -d "$new" && chmod +x "$new/$name" \
    && mkdir -p "$(dirname "$linter")" && mv "$new/$name" "$linter"
  rm -r "$new"
fi
# A class may set up its own new object, and tests look inside the game, so private-access is off.
"$linter" lint --max-line-length 140 --disable private-access game tests tools && echo "Fine" || failed=yes

echo "== Documents"
python3 -m unittest discover -s tests 2>&1 | tail -n 20
[ "${PIPESTATUS[0]}" = 0 ] || failed=yes

[ -z "$failed" ] || { echo; echo "Something needs fixing."; exit 1; }
