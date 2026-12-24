extends UiDriver
## Joue toutes les actions possibles sur les clients, avec de vrais clics.

const FAMILY: GuestTypeData = preload("res://data/guests/family.tres")
const NEWLYWEDS: GuestTypeData = preload("res://data/guests/newlyweds.tres")
const SALESMAN: GuestTypeData = preload("res://data/guests/salesman.tres")
const TRUCKER: GuestTypeData = preload("res://data/guests/trucker.tres")

var main: Control
var sim: HotelSim


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	await _press(main.overlay)
	GameState.paused = true
	main.selected_staff = sim.receptionist()
	sim.incidents.planned.clear()
	# On remplace les arrivées tirées au sort par les nôtres.
	sim.guests = sim.guests.filter(func(g: Guest) -> bool: return g.state != Guest.State.EXPECTED)

	await _checkout()
	await _reserve_and_key()
	await _dirty_room()
	await _change_room()
	await _refuse()
	await _too_long()

	print("ui_clients : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _arrive(type: GuestTypeData) -> Guest:
	var g := Guest.new(type)
	g.satisfaction = sim.rules.base_satisfaction
	g.arrival_minute = sim.minute
	sim.guests.append(g)
	sim.tick(1.0)
	while g.moving():
		sim.tick(0.5)
	await _frames(2)
	return g


func _checkout() -> void:
	print("Encaisser un départ")
	var g := sim.rooms[0].guest
	while g.state != Guest.State.LOBBY or g.moving():
		sim.tick(1.0)
	await _frames(2)
	await _shot("c1_depart")
	var reviews: int = sim.totals["reviews"]
	var money := sim.money
	var bill := g.bill
	await _act_guest(main, g, "serve")
	sim.tick(25.0)
	_check(g.state == Guest.State.LEAVING or g.state == Guest.State.GONE, "le client est encaissé et s'en va")
	_check(bill > 0 and sim.money >= money + bill, "sa note de %d € est encaissée" % bill)
	await _shot("c1_paye")
	_check(g.stars > 0 and sim.totals["reviews"] > reviews, "il laisse un avis (%d étoiles)" % g.stars)
	_check(sim.rooms[0].state == Room.State.DIRTY, "sa chambre est à refaire")


func _reserve_and_key() -> void:
	print("Réserver, puis remettre la clé")
	var g := await _arrive(NEWLYWEDS)
	await _act_guest(main, g, "choose")
	_check(main.selected_guest == g, "client sélectionné")
	await _shot("c2_reserver")
	await _click(_room_point(sim.rooms[3]))
	_check(g.room == null, "la 104, trop petite, est refusée")
	_check(main.selected_guest == g, "le client reste sélectionné après le refus")
	await _click(_room_point(sim.rooms[5]))
	_check(g.room == sim.rooms[5], "la 106 est réservée")
	await _shot("c3_cle")
	await _act_guest(main, g, "serve")
	sim.tick(40.0)
	_check(g.state == Guest.State.IN_ROOM and sim.rooms[5].state == Room.State.OCCUPIED, "clé remise, client installé")


func _dirty_room() -> void:
	print("Réserver une chambre encore sale")
	var g := await _arrive(SALESMAN)
	await _act_guest(main, g, "choose")
	await _click(_room_point(sim.rooms[0]))
	_check(g.room == sim.rooms[0], "la 101 sale peut être réservée")
	_check(await _act_guest(main, g, "serve") == "chambre pas prête", "la clé est grisée dans le menu")
	_check(sim.receptionist().queue.is_empty(), "pas de clé tant qu'elle est sale")
	await _shot("c4_chambre_sale")
	await _key(KEY_ESCAPE)
	sim.order(sim.housekeeper(), Staff.Task.TAKE)
	sim.order(sim.housekeeper(), Staff.Task.CLEAN, sim.rooms[0])
	while sim.rooms[0].state == Room.State.DIRTY and g.state == Guest.State.LOBBY:
		sim.tick(1.0)
	await _frames(2)
	await _act_guest(main, g, "serve")
	sim.tick(40.0)
	_check(g.state == Guest.State.IN_ROOM, "chambre faite, clé remise, client installé")


func _change_room() -> void:
	print("Changer la chambre")
	var g := await _arrive(TRUCKER)
	await _act_guest(main, g, "choose")
	await _click(_room_point(sim.rooms[3]))
	await _click_guest(g, MOUSE_BUTTON_RIGHT)
	_check(main.selected_guest == g, "clic droit : le client est resélectionné")
	await _shot("c5_changer")
	await _click(_room_point(sim.rooms[4]))
	_check(g.room == sim.rooms[4] and sim.rooms[3].guest == null, "il passe de la 104 à la 105, la 104 est libérée")


func _refuse() -> void:
	print("Refuser un client")
	var g := await _arrive(FAMILY)
	await _act_guest(main, g, "choose")
	await _shot("c6_refuser")
	var button: Button = main.hud._refuse
	_check(button.is_visible_in_tree(), "le bouton Refuser est visible")
	await _click(button.get_global_rect().get_center())
	_check(g.state == Guest.State.LEAVING and sim.totals["refused"] == 1, "le client refusé s'en va")
	_check(main.selected_guest == null, "plus personne n'est sélectionné")
	# Refuser un client qui avait déjà une réservation libère la chambre.
	var trucker := sim.rooms[4].guest
	await _click_guest(trucker, MOUSE_BUTTON_RIGHT)
	await _frames(2)
	await _click(button.get_global_rect().get_center())
	_check(sim.rooms[4].guest == null, "refuser un client déjà placé libère sa chambre")


func _too_long() -> void:
	print("Laisser attendre")
	var g := await _arrive(SALESMAN)
	var lost: int = sim.totals["lost"]
	var before := sim.reputation
	sim.tick(SALESMAN.patience * 0.8)
	await _shot("c7_attente")
	_check(g.state == Guest.State.LOBBY and g.patience_left() < 0.3, "sa barre est presque vide")
	sim.tick(SALESMAN.patience * 0.3)
	_check(g.state == Guest.State.LEAVING or g.state == Guest.State.GONE, "il part de lui-même")
	_check(sim.totals["lost"] > lost and sim.reputation < before, "client perdu, réputation en baisse")
