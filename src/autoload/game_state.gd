extends Node
## Possède la partie en cours, fait avancer la simulation en temps réel et la
## sauvegarde toute seule.

signal game_started

## Minutes de jeu par seconde réelle à vitesse ×1 (une journée = 5 minutes).
const BASE_MINUTES_PER_SECOND: float = 3.0
## Secondes réelles entre deux sauvegardes pendant la journée.
const SAVE_EVERY: float = 10.0

var sim: HotelSim
var paused: bool = true
var speed: float = 1.0
## Vide : pas de sauvegarde (tests, partie lancée avec --seed).
var save_path: String = "user://partie.save"
## Faux tant que le joueur n'a pas ouvert l'hôtel : regarder l'accueil
## n'efface pas la partie précédente.
var playing: bool = false
var _since_save: float = 0.0


func new_game(seed_value: int = -1) -> void:
	_replace(Catalog.new_sim(seed_value if seed_value >= 0 else randi()))


func _replace(next: HotelSim) -> void:
	if sim != null:
		sim.dispose()
	sim = next
	paused = true
	playing = false
	_since_save = 0.0
	game_started.emit()


## Reprend la partie enregistrée. Faux s'il n'y en a pas de lisible.
func resume() -> bool:
	var data := SaveGame.read(save_path) if save_path != "" else {}
	if data.is_empty():
		return false
	_replace(SaveGame.decode(data))
	return true


func save() -> void:
	_since_save = 0.0
	if playing and save_path != "" and not SaveGame.write(save_path, sim):
		push_warning("La partie n'a pas pu être sauvegardée.")


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		save()


func _exit_tree() -> void:
	if sim != null:
		sim.dispose()


func _process(delta: float) -> void:
	if sim == null or paused or sim.day_over:
		return
	sim.tick(delta * BASE_MINUTES_PER_SECOND * speed)
	_since_save += delta
	if _since_save >= SAVE_EVERY:
		save()
