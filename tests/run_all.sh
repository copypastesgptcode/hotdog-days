#!/bin/bash
# Runs every test at the same time and prints the results. Usage: tests/run_all.sh
cd "$(dirname "$0")/.."
G="${GODOT:-/c/Users/Dave/Godot/Godot_v4.8-stable_win64_console.exe}"
out=$(mktemp -d)
run() { name="$1_$2"; timeout 100 "$G" --headless --fixed-fps 60 --path . -s "tests/test_$1.gd" -- $2 > "$out/$name.txt" 2>&1; }
run cart & run throws & run round & run machine & run sound & run opening & run menu &
for part in hiding dodging careful bold ignores dodges human; do run searchlight $part & done
wait
for f in "$out"/*.txt; do
	echo "== $(basename "$f" .txt): $(grep RESULT "$f" || echo 'DID NOT FINISH')"
	grep -E "FAIL|ERROR|per round" "$f" | grep -v "still in use at exit"   # sounds cut off by quitting
done
rm -rf "$out"
