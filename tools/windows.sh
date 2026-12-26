#!/bin/bash
# Copies the game from WSL to Windows and runs it there on the graphics card, drawn the way a phone does.
#   tools/windows.sh                         plays the game
#   tools/windows.sh test [names]            runs the game's tests, or only some, such as: test test_ship test_hud
#   tools/windows.sh apk [Name]              builds the phone app into build/. With a name it is a separate app beside
#                                            the usual one, such as: apk Ship, which makes "Chuckaway Ship"
#   tools/windows.sh <script.gd> [words]     runs a script that takes pictures, and brings them back
# A picture script gets the folder to save in as its first word. The pictures end up in .shots/windows/.
# The copy only ever goes from WSL to Windows, so nothing done in it comes back.
set -e -o pipefail
script=
case "$1" in '' | test | apk) ;; *) script=$(realpath -e "$1") ;; esac
cd "$(dirname "$0")/.."
copy=/mnt/c/code/captain-chuckaway
godot=/mnt/c/code/tools/godot-4.8/Godot_v4.8-stable_win64_console.exe
[ -x "$godot" ] || { echo "Put the official Windows Godot 4.8 in C:\\code\\tools\\godot-4.8 first." >&2; exit 1; }
[ -f project.godot ] || { echo "This is not the game's folder." >&2; exit 1; }

# Files that are gone from WSL are removed from the copy as well, so be sure that it really is the copy.
note="$copy/THIS IS ONLY A COPY.txt"
if [ -d "$copy" ] && [ ! -f "$note" ] && [ -n "$(ls -A "$copy")" ]; then
  echo "$copy has other things in it, so it was left alone." >&2; exit 1
fi
mkdir -p "$copy/.shots"
echo "The real project is in WSL. tools/windows.sh overwrites this folder, so do not edit or commit here." > "$note"
# One run at a time, because they share the copy.
mkdir -p .shots && exec 9> /tmp/captain-chuckaway-windows.lock && flock 9
# Nothing counts as ready until the whole copy has worked.
[ -f "$copy/.godot/imported.ok" ] && ready=yes || ready=no
rm -f "$copy/.godot/imported.ok"
# The chat script is the only working document that a test reads.
changed=$(rsync -rt --delete --itemize-changes --include={/working-docs/,/working-docs/crew-chats.md} --exclude='/working-docs/*' \
  --exclude={/.git,/.godot,/.claude,/.shots,/build,/prototypes} \
  --exclude={/android,/graphify-out,__pycache__,'.env*','*.keystore','*.jks','*.p12','*.log'} \
  --exclude="/$(basename "$note")" ./ "$copy/")
changed=$(grep -v '^\.d' <<< "$changed" || true)
[ -z "$changed" ] || echo "$(wc -l <<< "$changed") files changed in the copy"

cd "$copy"
if [ -n "$changed" ] || [ $ready = no ]; then
  echo "Getting the changes ready"
  "$godot" --headless --path . --import < /dev/null > .shots/import.log 2>&1 || { tail -20 .shots/import.log; exit 1; }
  grep 'ERROR' .shots/import.log >&2 || true
fi
touch .godot/imported.ok
phone=(--path . --rendering-method mobile --rendering-driver vulkan)
if [ -z "$1" ]; then
  exec "$godot" "${phone[@]}" < /dev/null 9>&-
elif [ "$1" = test ]; then
  shift
  for name; do [ -f "tests/game/$name.gd" ] || { echo "There is no test called $name." >&2; exit 1; }; done
  only=("${@/#/-gtest=res://tests/game/}")
  only=("${only[@]/%/.gd}")
  [ $# = 0 ] || only+=(-gconfig= -gexit)
  "$godot" --headless --path . -s addons/gut/gut_cmdln.gd "${only[@]}" < /dev/null 2>&1 | tee .shots/test.log
  # A test file that cannot be read is only skipped, so that has to be looked for.
  if grep -E 'could not be loaded|Could not find script|Nothing was run|Parse Error' .shots/test.log \
    || ! grep -q 'Passing Tests' .shots/test.log; then
    echo "Not every test was run." >&2; exit 1
  fi
  exit
elif [ "$1" = apk ]; then
  app=captain-chuckaway-dev
  if [ -n "$2" ]; then
    app=chuckaway-${2,,}
    sed -i "s/captainchuckaway\"/captainchuckaway.${2,,}\"/; s/\"Captain Chuckaway\"/\"Chuckaway $2\"/" export_presets.cfg
  fi
  rm -f .shots/app.apk
  failed=
  "$godot" --headless --path . --export-debug "Android Development" .shots/app.apk < /dev/null > .shots/apk.log 2>&1 || failed=yes
  cp -p "$OLDPWD/export_presets.cfg" .
  [ -z "$failed" ] && [ -f .shots/app.apk ] || { tail -20 .shots/apk.log; exit 1; }
  mkdir -p "$OLDPWD/build" && cp .shots/app.apk "$OLDPWD/build/$app.apk"
  echo "The app is build/$app.apk"
  exit
fi
rm -rf .shots/new && mkdir -p .shots/new
cp "$script" .shots/run.gd
"$godot" "${phone[@]}" -s .shots/run.gd -- 'C:/code/captain-chuckaway/.shots/new/' "${@:2}" < /dev/null
[ -n "$(ls -A .shots/new)" ] || { echo "The script saved no pictures." >&2; exit 1; }
mkdir -p "$OLDPWD/.shots/windows" && cp -r .shots/new/. "$OLDPWD/.shots/windows/"
echo "The pictures are in .shots/windows/"
