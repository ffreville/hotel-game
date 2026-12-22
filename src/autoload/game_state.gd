extends Node
## Possède la partie en cours et fait avancer la simulation en temps réel.

signal game_started

## Minutes de jeu par seconde réelle à vitesse ×1 (une journée = 5 minutes).
const BASE_MINUTES_PER_SECOND: float = 3.0

var sim: HotelSim
var paused: bool = true
var speed: float = 1.0


func new_game(seed_value: int = -1) -> void:
	if sim != null:
		sim.dispose()
	sim = Catalog.new_sim(seed_value if seed_value >= 0 else randi())
	paused = true
	game_started.emit()


func _exit_tree() -> void:
	if sim != null:
		sim.dispose()


func _process(delta: float) -> void:
	if sim == null or paused or sim.day_over:
		return
	sim.tick(delta * BASE_MINUTES_PER_SECOND * speed)
