extends UiDriver
## Joue toutes les actions de ménage et de linge, avec de vrais clics.

const SALESMAN: GuestTypeData = preload("res://data/guests/salesman.tres")
const SHELF: Vector2 = Vector2(23.5 * 16, Hud.TOP + 12)
const BIN: Vector2 = Vector2(25.5 * 16, Hud.TOP + 1.7 * 16)
const WASHER: Vector2 = Vector2(26.5 * 16, Hud.TOP + 14)
const DRYER: Vector2 = Vector2(28.5 * 16, Hud.TOP + 14)

var main: Control
var sim: HotelSim
var lou: Staff
var linen: int
## Dernier message affiché au joueur.
var said: String = ""


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	lou = sim.housekeeper()
	linen = sim.linen_total()
	sim.incidents.planned.clear()
	sim.message.connect(func(text: String, _important: bool) -> void: said = text)
	await _press(main.overlay)
	GameState.paused = true
	# Hôtel vide avec quatre chambres à faire, sans clients pour gêner.
	for room in sim.rooms:
		room.guest = null
		room.state = Room.State.DIRTY if room.index < 4 else Room.State.READY
	sim.guests.clear()
	await _frames(2)

	await _without_linen()
	await _take()
	await _clean()
	await _hands_full()
	await _drop()
	await _laundry()
	await _out_of_linen()
	await _refresh()
	_check(sim.linen_total() == linen, "aucune parure perdue en route (%d)" % linen)

	print("ui_cleaning : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Clique, puis choisit l'action du menu. Une action grisée dit pourquoi.
func _do(pos: Vector2, id: String = "") -> void:
	var reason := await _act(main, pos, id)
	if reason != "":
		said = reason


## Avance jusqu'à ce que Lou n'ait plus d'ordre.
func _finish(limit: float = 300.0) -> void:
	while not lou.queue.is_empty() and limit > 0.0:
		sim.tick(1.0)
		limit -= 1.0
	await _frames(2)


func _without_linen() -> void:
	print("Faire une chambre sans draps")
	await _do(_room_point(sim.rooms[0]))
	await _finish()
	_check(sim.rooms[0].state == Room.State.DIRTY, "la chambre reste à faire")
	_check(said.contains("draps"), "Lou explique quoi faire : « %s »" % said)


func _take() -> void:
	print("Prendre des draps")
	await _do(SHELF)
	await _finish()
	_check(lou.clean_linen == 2 and sim.shelf == 1, "deux parures en main, une sur l'étagère")
	await _shot("m1_draps")
	await _click(SHELF)
	await _shot("m1_menu")
	await _key(KEY_ESCAPE)
	_check(not main.menu.visible, "Échap ferme le menu")
	await _do(SHELF)
	await _finish()
	_check(lou.clean_linen == 2 and sim.shelf == 1, "pas plus de deux : « %s »" % said)


func _clean() -> void:
	print("Faire deux chambres à la suite")
	await _do(_room_point(sim.rooms[0]))
	await _do(_room_point(sim.rooms[1]))
	_check(lou.queue.size() == 2, "deux ordres dans la file")
	await _do(_room_point(sim.rooms[0]))
	_check(lou.queue.size() == 2, "la même chambre n'est pas ajoutée deux fois")
	while lou.work_left == 0.0:
		sim.tick(1.0)
	sim.tick(20.0)
	_check(sim.rooms[0].progress > 0.0, "le ménage avance (%d %%)" % roundi(sim.rooms[0].progress * 100))
	await _shot("m2_menage")
	await _finish()
	_check(sim.rooms[0].state == Room.State.READY and sim.rooms[1].state == Room.State.READY, "101 et 102 prêtes")
	_check(lou.clean_linen == 0 and lou.dirty_linen == 2, "deux parures sales en main")


func _hands_full() -> void:
	print("Trop de linge sale en main")
	await _do(SHELF)
	await _do(_room_point(sim.rooms[2]))
	await _finish()
	_check(sim.rooms[2].state == Room.State.READY and lou.dirty_linen == 3, "103 prête, trois parures sales en main")
	# On lui donne une parure propre pour ne tester que la limite de linge sale.
	sim.rooms[4].state = Room.State.DIRTY
	lou.clean_linen += 1
	linen += 1
	await _do(_room_point(sim.rooms[4]))
	await _finish()
	_check(sim.rooms[4].state == Room.State.DIRTY and said.contains("linge sale"), "la quatrième est refusée : « %s »" % said)
	await _shot("m3_mains_pleines")


func _drop() -> void:
	print("Déposer le linge sale")
	await _do(BIN)
	await _finish()
	_check(lou.dirty_linen == 0 and sim.dirty_bin == 3, "trois parures au bac")
	await _shot("m4_bac")
	await _do(BIN)
	await _finish()
	_check(sim.dirty_bin == 3, "rien à déposer : « %s »" % said)


func _laundry() -> void:
	print("Lessive complète")
	var money := sim.money
	await _do(DRYER)
	await _finish()
	_check(sim.dryer.empty(), "sèche-linge vide : « %s »" % said)
	await _do(WASHER)
	await _finish()
	_check(sim.washer.running() and sim.washer.load_count == 3 and sim.dirty_bin == 0, "le lave-linge tourne avec trois parures")
	_check(sim.money == money - sim.rules.wash_cost, "la lessive coûte %d €" % sim.rules.wash_cost)
	await _shot("m5_lavage")
	await _do(WASHER)
	await _finish()
	_check(sim.washer.running(), "trop tôt : « %s »" % said)
	while sim.washer.running():
		sim.tick(1.0)
	await _shot("m6_lave")
	await _do(WASHER)
	await _finish()
	_check(sim.washer.empty() and sim.dryer.load_count == 3, "le linge passe au sèche-linge")
	while sim.dryer.running():
		sim.tick(1.0)
	await _shot("m7_sec")
	var before := sim.shelf
	await _do(DRYER)
	await _finish()
	_check(sim.shelf == before + 3 and sim.dryer.empty(), "trois parures propres de retour sur l'étagère")


func _out_of_linen() -> void:
	print("Panne de draps")
	var stock := sim.shelf
	sim.shelf = 0
	lou.clean_linen = 0
	linen -= 1
	await _do(SHELF)
	await _finish()
	_check(lou.clean_linen == 0, "étagère vide : « %s »" % said)
	await _shot("m8_panne")
	sim.shelf = stock


func _refresh() -> void:
	print("Rafraîchir une chambre occupée")
	var guest := Guest.new(SALESMAN)
	sim._settle(guest, sim.rooms[5])
	guest.nights_left = 1
	await _frames(2)
	await _do(_room_point(sim.rooms[5]))
	_check(lou.queue.is_empty(), "client présent : rien à faire")
	guest.out_minute = sim.minute
	guest.back_minute = sim.minute + 400.0
	while guest.state != Guest.State.OUT:
		sim.tick(1.0)
	await _frames(2)
	await _shot("m9_sorti")
	var before := guest.satisfaction
	await _do(SHELF)
	await _do(_room_point(sim.rooms[5]))
	await _finish()
	_check(not sim.rooms[5].needs_refresh and sim.rooms[5].state == Room.State.OCCUPIED, "chambre rafraîchie, toujours occupée")
	_check(guest.satisfaction > before, "le client est plus content (+%d)" % roundi(guest.satisfaction - before))
	guest.back_minute = sim.minute
	sim.tick(40.0)
	_check(guest.state == Guest.State.IN_ROOM, "le client est rentré")
	await _shot("m10_rentre")
