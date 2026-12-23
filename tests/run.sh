#!/usr/bin/env bash
# Lance les tests headless. Échoue aussi si Godot affiche une erreur de script,
# car une erreur d'exécution GDScript ne fait pas échouer le test toute seule.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
status=0

log="$(mktemp)"
trap 'rm -f "$log"' EXIT

run() {
	"$GODOT" --headless --path . "$@" >"$log" 2>&1 || status=1
	cat "$log"
	if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" "$log"; then
		echo "Erreurs de script détectées."
		status=1
	fi
}

"$GODOT" --headless --path . --import >/dev/null 2>&1
run --script res://tests/run_tests.gd
for screen in ui_smoke ui_clients ui_cleaning; do
	run "res://tests/$screen.tscn" --quit-after 3000
	# Sans cette ligne, le test s'est interrompu avant la fin.
	grep -q "$screen : OK" "$log" || status=1
done
exit $status
