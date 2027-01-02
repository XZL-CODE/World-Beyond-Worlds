#!/bin/bash
# tools/release/build.sh OUT      makes both packages from what lies here: OUT/World-Beyond-Worlds-macOS.zip and ...-Windows.exe
# Needs Godot (GODOT, else `godot`) and its export templates. Works on Linux and on a Mac. GitHub runs this for every release.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT=${1:?where to}; GODOT=${GODOT:-godot}
mkdir -p "$OUT" export; OUT=$(cd "$OUT" && pwd)
python3 tools/release/release.py check
"$GODOT" --headless --path . --import > "$OUT/import.log" 2>&1 || { tail -40 "$OUT/import.log"; exit 1; }
for what in macOS Windows; do
	"$GODOT" --headless --path . --export-release $what > "$OUT/$what.log" 2>&1 || { tail -40 "$OUT/$what.log"; exit 1; }
	# the engine also ends well when something could not be read
	if grep -nE "^(SCRIPT |SHADER )?ERROR" "$OUT/$what.log"; then echo "$what: errors, see above"; exit 1; fi
done
mv "export/World Beyond Worlds.zip" "$OUT/World-Beyond-Worlds-macOS.zip"
mv "export/World Beyond Worlds.exe" "$OUT/World-Beyond-Worlds-Windows.exe"
python3 -c 'import sys, zipfile; z = zipfile.ZipFile(sys.argv[1]); assert z.testzip() is None; n = z.namelist(); assert any(x.endswith(".app/Contents/Info.plist") for x in n) and any(x.endswith(".pck") for x in n), n' "$OUT/World-Beyond-Worlds-macOS.zip"
[ "$(head -c 2 "$OUT/World-Beyond-Worlds-Windows.exe")" = MZ ]
for f in "$OUT"/World-Beyond-Worlds-*; do
	size=$(wc -c < "$f"); echo "$size  $f"
	[ "$size" -gt 150000000 ] || { echo "too small: something is missing"; exit 1; }
done
