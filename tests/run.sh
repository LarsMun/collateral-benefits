#!/bin/bash
# Runs tests side by side.
#   tests/run.sh               quick set, for every ordinary change
#   tests/run.sh all           everything, for a milestone ("alles" works too)
#   tests/run.sh suds_plan ... only these files
# Another Godot? GODOT=/path/to/godot tests/run.sh
# As on a smaller machine: CORES=2 tests/run.sh alles
cd "$(dirname "$0")/.." || exit 1
# Long simulations with the whole floor.
SLOW=" fight_back handyman staff_sitting cake_plan alarm_crowd suds_accident cake_accident computer_plan staff window_accident copier_accident coffee_plan suds_plan furniture_lookup day_plan "

if [ -z "$GODOT" ]; then
	GODOT=/Applications/Godot.app/Contents/MacOS/Godot
	[ -x "$GODOT" ] || GODOT=$(command -v godot)
fi
[ -x "$GODOT" ] || { echo "Godot not found; set GODOT=/path/to/godot"; exit 1; }
export GODOT
export LOGS=$(mktemp -d)
# By default at most half the cores, at low priority, so the machine stays usable.
CORES=${CORES:-$(( $(nproc 2>/dev/null || sysctl -n hw.ncpu) / 2 ))}
[ "$CORES" -ge 1 ] || CORES=1

[ "$1" = alles ] && set -- all "${@:2}"
names=()
if [ $# -gt 0 ] && [ "$1" != all ]; then
	names=("$@")
else
	# Slow files first, so no core is left with one at the end.
	[ "$1" = all ] && for name in $SLOW; do
		[ -f "tests/test_$name.gd" ] && names+=("$name")
	done
	for file in tests/test_*.gd; do
		name=$(basename "$file" .gd); name=${name#test_}
		[ "$name" = case ] && continue
		[[ "$SLOW" == *" $name "* ]] && continue
		names+=("$name")
	done
fi

nice -n 10 "$GODOT" --headless --path . --import > "$LOGS/import" 2>&1
# One Godot per core, each with its share of the files: starting Godot and loading
# the office once per file cost more than most files take. The slow ones come
# first in the list and are dealt out back and forth, so they end up apart.
CORES=$((CORES < ${#names[@]} ? CORES : ${#names[@]}))
shares=()
for i in "${!names[@]}"; do
	slot=$((i % CORES))
	[ $((i / CORES % 2)) = 1 ] && slot=$((CORES - 1 - slot))
	shares[$slot]+=" test_${names[$i]}"
done
for slot in "${!shares[@]}"; do
	# shellcheck disable=SC2086
	nice -n 10 "$GODOT" --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- ${shares[$slot]} > "$LOGS/share_$slot" 2>&1 &
done
wait

passed=0; expected=0; bad=0
for slot in "${!shares[@]}"; do
	if ! grep -q '^[0-9]* passed' "$LOGS/share_$slot"; then
		bad=1; echo "== Godot stopped early with:${shares[$slot]}"
		grep -A5 '^SCRIPT ERROR\|^ERROR' "$LOGS/share_$slot" | head -30
	fi
done
cat "$LOGS"/share_* > "$LOGS/all"
for name in "${names[@]}"; do
	count=$(grep -c "^OK  *test_$name\.test_" "$LOGS/all")
	wanted=$(grep -c '^func test_' "tests/test_$name.gd" 2>/dev/null)
	passed=$((passed + count)); expected=$((expected + ${wanted:-0}))
	if [ "$count" != "$wanted" ]; then
		bad=1; echo "== $name: $count of ${wanted:-0}"
		grep -A5 "^FAIL  *test_$name[. ]" "$LOGS/all" | head -30
	fi
done
echo "$passed of $expected passed in ${SECONDS}s"
[ $bad = 0 ] && rm -r "$LOGS" || echo "Logs: $LOGS"
exit $bad
