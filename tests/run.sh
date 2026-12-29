#!/bin/bash
# Draait tests naast elkaar.
#   tests/run.sh               snelle reeks, voor elke gewone wijziging
#   tests/run.sh alles         alles, voor een mijlpaal
#   tests/run.sh suds_plan ... alleen deze bestanden
# Andere Godot? GODOT=/pad/naar/godot tests/run.sh
cd "$(dirname "$0")/.." || exit 1
# Lange simulaties met de hele verdieping.
SLOW=" fight_back handyman staff_sitting cake_plan alarm_crowd suds_accident cake_accident computer_plan staff window_accident copier_accident coffee_plan suds_plan "

if [ -z "$GODOT" ]; then
	GODOT=/Applications/Godot.app/Contents/MacOS/Godot
	[ -x "$GODOT" ] || GODOT=$(command -v godot)
fi
[ -x "$GODOT" ] || { echo "Godot niet gevonden; zet GODOT=/pad/naar/godot"; exit 1; }
export GODOT
export LOGS=$(mktemp -d)
CORES=$(nproc 2>/dev/null || sysctl -n hw.ncpu)

names=()
if [ $# -gt 0 ] && [ "$1" != alles ]; then
	names=("$@")
else
	for file in tests/test_*.gd; do
		name=$(basename "$file" .gd); name=${name#test_}
		[ "$name" = case ] && continue
		[ "$1" != alles ] && [[ "$SLOW" == *" $name "* ]] && continue
		names+=("$name")
	done
fi

"$GODOT" --headless --path . --import > "$LOGS/import" 2>&1
printf '%s\n' "${names[@]}" | xargs -P "$CORES" -I{} sh -c \
	'"$GODOT" --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- test_{} > "$LOGS/{}" 2>&1'

passed=0; expected=0; bad=0
for name in "${names[@]}"; do
	count=$(sed -n 's/^\([0-9]*\) geslaagd.*/\1/p' "$LOGS/$name")
	wanted=$(grep -c '^func test_' "tests/test_$name.gd" 2>/dev/null)
	passed=$((passed + ${count:-0})); expected=$((expected + ${wanted:-0}))
	if [ -z "$count" ] || [ "$count" != "$wanted" ]; then
		bad=1; echo "== $name: ${count:-geen uitslag} van ${wanted:-0}"
		grep -A5 '^FOUT\|^SCRIPT ERROR' "$LOGS/$name" | head -30
	fi
done
echo "$passed van $expected geslaagd in ${SECONDS}s"
[ $bad = 0 ] && rm -r "$LOGS" || echo "Logboeken: $LOGS"
exit $bad
