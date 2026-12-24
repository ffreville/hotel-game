#!/usr/bin/env bash
# Lance tous les bots d'équilibrage en parallèle, puis affiche un seul tableau.
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
i=0
for bot in "passif" "sans lessive" "chambres au hasard" "sans cuisine" "sans réparer" "soigneux" "investisseur" "tout acheter" "bâtisseur" "sans pause" "formateur" "recruteur" "grand hôtel" "soigneux à deux" "hôtelier" "entraide" "seul" "seul puis deux"; do
	"$GODOT" --headless --path . --script res://tools/balance.gd -- "${1:-60}" "$bot" "${2:-7}" >"$tmp/$i" 2>&1 &
	i=$((i + 1))
done
wait
grep -h "réput\." "$tmp/0"
grep -hE "^(passif|sans|chambres|soigneux|investisseur|tout|bâtisseur|formateur|recruteur|grand|hôtelier|seul|entraide) " "$tmp"/*
grep -hE "SCRIPT ERROR|Parse Error" "$tmp"/* && exit 1
exit 0
