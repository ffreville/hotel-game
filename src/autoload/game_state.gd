extends Node
## Possède la partie en cours, fait avancer la simulation en temps réel et la
## sauvegarde toute seule.

signal game_started

## Minutes de jeu par seconde réelle à vitesse ×1 (une journée = 5 minutes).
const BASE_MINUTES_PER_SECOND: float = 3.0
## Secondes réelles entre deux sauvegardes pendant la journée.
const SAVE_EVERY: float = 10.0

var sim: HotelSim
## Fabrique une partie neuve à partir d'une graine (les tests d'écran la changent).
var maker: Callable = Catalog.new_sim
var paused: bool = true
var speed: float = 1.0
## Un fichier par place. Vide : ni menu de départ ni sauvegarde (tests, --seed).
var slots: Array[String] = ["user://partie.save", "user://partie_2.save", "user://partie_3.save"]
## Fichier de la partie en cours, ou vide.
var save_path: String = ""
## Faux tant que le joueur n'a pas ouvert l'hôtel : regarder l'accueil
## n'efface pas la partie précédente.
var playing: bool = false
## Communs à toutes les parties.
var achievements: Achievements = Achievements.new("user://succes.cfg")
var _since_save: float = 0.0


func new_game(seed_value: int = -1) -> void:
	_replace(maker.call(seed_value if seed_value >= 0 else randi()))


func _replace(next: HotelSim) -> void:
	if sim != null:
		sim.dispose()
	sim = next
	paused = true
	playing = false
	_since_save = 0.0
	game_started.emit()


# --- Places -----------------------------------------------------------------------

func slot_used(slot: int) -> bool:
	return FileAccess.file_exists(slots[slot])


## {"day", "minute", "money", "stars"...}, ou vide si la place est libre ou illisible.
func slot_info(slot: int) -> Dictionary:
	return SaveGame.read(slots[slot])


func slot_text(slot: int) -> String:
	if not slot_used(slot):
		return "Place libre"
	var info := slot_info(slot)
	if info.is_empty():
		return "Sauvegarde illisible"
	return "Jour %d · %d étoile%s · %d €" % [info["day"], info["stars"], "s" if info["stars"] > 1 else "", info["money"]]


## Première place libre, ou -1.
func free_slot() -> int:
	for slot in slots.size():
		if not slot_used(slot):
			return slot
	return -1


## Dernière partie jouée, ou -1.
func last_slot() -> int:
	var best := -1
	for slot in slots.size():
		if slot_info(slot).is_empty():
			continue
		if best < 0 or FileAccess.get_modified_time(slots[slot]) > FileAccess.get_modified_time(slots[best]):
			best = slot
	return best


func erase_slot(slot: int) -> void:
	if slots[slot] == save_path:
		playing = false
	DirAccess.remove_absolute(slots[slot])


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
