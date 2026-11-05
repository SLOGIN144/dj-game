#!/bin/bash
# The four checks to pass before opening Studio or committing, for this Windows machine (Git Bash):
# the Rojo build, the specs, lint and formatting. tools/cloud/check.sh is the fuller Linux version.
# Without Lune the specs are reported as NOT RUN, never as passed.
# Usage: tools/check.sh
cd "$(dirname "$0")/.." || exit 1
export PATH="$PATH:$HOME/.rokit/bin"
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
failed=0

echo "== rojo build"
if rojo build default.project.json -o "$OUT/game.rbxl" >"$OUT/rojo.log" 2>&1; then
	echo ok
else
	cat "$OUT/rojo.log"
	failed=1
fi

echo "== specs"
specs_ran=1
if command -v lune >/dev/null 2>&1; then
	rojo sourcemap tagger.project.json -o "$OUT/sourcemap-tagger.json" >/dev/null 2>&1
	lune run tools/cloud/runspecs.luau "$PWD" "$OUT/sourcemap-tagger.json" || failed=1
else
	echo "NOT RUN: Lune is not installed. Run the specs in Studio (see docs/traps.md)."
	specs_ran=0
fi

echo "== selene"
selene --display-style quiet src tools tests || failed=1

echo "== stylua"
stylua --check src tools tests && echo ok || failed=1

echo
if [ "$failed" -ne 0 ]; then
	echo "FAILED"
	exit 1
elif [ "$specs_ran" -eq 0 ]; then
	echo "3 of 4 checks passed. The specs did NOT run."
else
	echo "All 4 checks passed."
fi
