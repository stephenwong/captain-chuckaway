#!/bin/bash
# Runs one of the art scripts in Blender on Windows, where it is about twice as quick as in WSL (ADR 029).
#   tools/blender.sh tools/ship/bridge.py draft out=/tmp/bridge     a quick rough picture, saved elsewhere
#   tools/blender.sh tools/ship/bridge.py                           the real pictures, saved over the finished art
# The words after the script are its own, and the top of each script explains them. Nothing is copied: Windows opens the
# project where it is in WSL, and saves there too. tools/blender_guard.py stops a script that uses too much memory.
# Needs uv on Windows. The first run downloads Python and Blender, which is about 400 MB.
set -e
cd "$(dirname "$0")/.."
script=$1
case "$script" in tools/*.py) ;; *) echo "Name one of the art scripts, such as tools/ship/bridge.py." >&2; exit 1 ;; esac
[ -f "$script" ] || { echo "There is no $script." >&2; exit 1; }
command -v uv.exe > /dev/null || { echo "Install uv on Windows first: https://docs.astral.sh/uv/" >&2; exit 1; }
shift

# Windows needs its own form of every path, whether it stands alone or follows a name, as in out=/tmp/bridge.
words=()
for word; do
  name=; value=$word
  case "$word" in *=*) name=${word%%=*}=; value=${word#*=} ;; esac
  case "$name:$value" in
    out=:* | sheet=:* | raw=:* | *:*/* | *.png | *.glb)
      path=$(wslpath -w "$(realpath -m -- "$value")")
      case "$value" in */) path+=\\ ;; esac
      value=$path ;;
  esac
  words+=("$name$value")
done

# One at a time, because one character can use over 4 GB.
exec 9> /tmp/captain-chuckaway-blender.lock
flock -n 9 || { echo "Waiting for another drawing job to finish"; flock 9; }
export PYTHONUTF8=1 PYTHONDONTWRITEBYTECODE=1 WSLENV="PYTHONUTF8:PYTHONDONTWRITEBYTECODE:$WSLENV"
# The same versions as the finished art was made with. The input stays open until this ends, which is how the guard
# notices that a job was cancelled.
uv.exe run --no-project --python 3.11 --with bpy==5.0.1 --with numpy==1.26.4 --with scipy==1.17.1 --with pillow==13.0.0 \
  python 'tools\blender_guard.py' "$(wslpath -w "$PWD/$script")" "${words[@]}" < <(exec tail --pid=$$ -f /dev/null 9>&-) 9>&-
