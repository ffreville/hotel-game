#!/usr/bin/env bash
# Lance les tests headless : la simulation et les parcours d'écran, en
# parallèle. Échoue aussi si Godot affiche une erreur de script, car une
# erreur d'exécution GDScript ne fait pas échouer le test toute seule.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT
screens="ui_smoke ui_clients ui_regulars ui_care ui_cleaning ui_meals ui_incidents ui_shop ui_floor ui_sound ui_staff ui_stars ui_actions ui_rooms ui_title ui_guide ui_inn ui_city ui_resort"

"$GODOT" --headless --path . --import >/dev/null 2>&1

pids=()
"$GODOT" --headless --path . --script res://tests/run_tests.gd >"$logs/sim" 2>&1 &
pids+=($!)
for screen in $screens; do
	"$GODOT" --headless --path . "res://tests/$screen.tscn" --quit-after 3000 >"$logs/$screen" 2>&1 &
	pids+=($!)
done

# Un test bloqué dans une boucle ne s'arrête pas seul.
( sleep 90; kill "${pids[@]}" 2>/dev/null ) >/dev/null 2>&1 &
guard=$!

status=0
for pid in "${pids[@]}"; do
	wait "$pid" || status=1
done
kill "$guard" 2>/dev/null
cat "$logs"/*
for screen in $screens; do
	# Sans cette ligne, le test s'est interrompu avant la fin.
	grep -q "$screen : OK" "$logs/$screen" || { echo "$screen : pas terminé ou en échec."; status=1; }
done
if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script" "$logs"/*; then
	echo "Erreurs de script détectées."
	status=1
fi
exit $status
