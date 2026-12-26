"""Windows ignores wrong capital letters in a file name, but the phone does not, so look for them here."""

import re
import subprocess
import unittest
from pathlib import Path

_ROOT = Path(__file__).resolve().parent.parent


class FileNamesTest(unittest.TestCase):
    def test_every_file_the_game_names_exists_with_the_same_capitals(self) -> None:
        listed = subprocess.run(
            ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
            cwd=_ROOT, capture_output=True, text=True, check=True,
        ).stdout.split("\0")
        names = {name for name in listed if name and (_ROOT / name).exists()}
        lower = {name.lower(): name for name in names}
        wrong = []
        for name in sorted(names):
            if not name.endswith((".gd", ".tscn", ".tres", ".gdshader", ".godot")) or name.startswith("addons/"):
                continue
            for path in re.findall(r'"\*?res://([^"%]+\.\w+)"', (_ROOT / name).read_text()):
                if path not in names and path.lower() in lower:
                    wrong.append(f"{name} says {path}, but the file is {lower[path.lower()]}")
        self.assertEqual(wrong, [])


if __name__ == "__main__":
    unittest.main()
