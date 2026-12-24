extends UiDriver
## Provoque chaque panne et la règle avec de vrais clics.

const TOOLS: Vector2 = Vector2(28.5 * 16, Hud.TOP + 11.5 * 16)
const FUSE: Vector2 = Vector2(25.5 * 16, Hud.TOP + 10)
const WASHER: Vector2 = Vector2(26.5 * 16, Hud.TOP + 14)
const STOVE: Vector2 = Vector2(24.5 * 16, Hud.TOP + 11.5 * 16)

var main: Control
var sim: HotelSim
var lou: Staff
var said: String = ""


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	lou = sim.housekeeper()
	# Sans poste, Lou peut réparer.
	sim.set_post(lou, Staff.Post.NONE)
	sim.message.connect(func(text: String, _important: bool) -> void: said = text)
	sim.incidents.planned.clear()
	await _press(main.overlay)
	GameState.paused = true
	# Les trois clients du matin restent dans leur chambre.
	sim.guests = sim.guests.filter(func(g: Guest) -> bool: return g.state == Guest.State.IN_ROOM)
	for g in sim.guests:
		g.meal = Guest.Meal.NONE
		g.checkout_minute = -1.0

	await _leak()
	await _bulb()
	await _washer()
	await _blackout()
	await _mouse()
	await _return_tools()
	await _all_at_once()
	print("ui_incidents : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _start(id: String, room: Room = null) -> Incident:
	var incident := sim.incidents.start(sim, load("res://data/incidents/%s.tres" % id), room)
	await _frames(2)
	return incident


## Clique, puis choisit l'action du menu. Une action grisée dit pourquoi.
func _do(pos: Vector2, id: String = "") -> void:
	var reason := await _act(main, pos, id)
	if reason != "":
		said = reason


func _finish(limit: float = 150.0) -> void:
	while not lou.queue.is_empty() and limit > 0.0:
		sim.tick(1.0)
		limit -= 1.0
	await _frames(2)


func _leak() -> void:
	print("Fuite, client à reloger")
	var room := sim.rooms[0]
	var g := room.guest
	var leak := await _start("leak", room)
	_check(said.contains("101"), "le joueur est prévenu : « %s »" % said)
	await _shot("p1_fuite")
	await _do(_room_point(room))
	await _finish()
	_check(sim.incidents.active.has(leak), "sans outils : « %s »" % said)
	await _click(_room_point(room), MOUSE_BUTTON_RIGHT)
	_check(main.selected_guest == g, "clic droit sur la chambre : client à reloger")
	_check(main.hud._info_text.text.contains("reloger"), "le panneau explique quoi faire")
	await _shot("p2_reloger")
	await _click(_room_point(sim.rooms[1]))
	_check(g.room == room, "pas dans une chambre occupée")
	await _click(_room_point(sim.rooms[3]))
	_check(g.room == sim.rooms[3] and main.selected_guest == null, "relogé dans la 104")
	await _do(TOOLS)
	await _do(_room_point(room))
	await _finish()
	_check(room.incident == null and lou.has_tools, "Lou prend les outils et répare")
	_check(room.state == Room.State.DIRTY, "la 101 est à refaire")
	_check(g.state == Guest.State.IN_ROOM, "le client est installé dans la 104")


func _bulb() -> void:
	print("Lumière en panne")
	var room := sim.rooms[1]
	await _start("bulb", room)
	await _shot("p3_lumiere")
	await _do(_room_point(room))
	await _finish()
	_check(room.incident == null and room.state == Room.State.OCCUPIED, "réparée sans déranger la réservation")


func _washer() -> void:
	print("Lave-linge en panne")
	await _start("washer")
	await _do(WASHER)
	_check(lou.queue[0]["task"] == Staff.Task.REPAIR, "clic sur la machine : réparer, pas laver")
	await _shot("p4_lave_linge")
	await _finish()
	_check(sim.incidents.active.is_empty(), "réparé")
	await _start("stove")
	await _do(STOVE)
	await _finish()
	_check(sim.incidents.active.is_empty(), "le fourneau aussi")


func _blackout() -> void:
	print("Coupure de courant")
	await _do(FUSE)
	_check(lou.queue.is_empty(), "sans coupure, rien à faire au tableau")
	await _start("blackout")
	await _shot("p5_coupure")
	await _do(FUSE)
	await _finish()
	_check(not sim.incidents.power_out(), "courant rétabli")


func _mouse() -> void:
	print("Souris")
	var mouse := await _start("mouse")
	sim.tick(20.0)
	await _frames(2)
	await _shot("p6_souris")
	await _do(mouse.pos * 16.0 + Vector2(8, Hud.TOP + 8))
	_check(lou.has_order(Staff.Task.REPAIR, mouse), "clic sur la souris : on la poursuit")
	await _finish()
	_check(not sim.incidents.active.has(mouse), "attrapée")


func _return_tools() -> void:
	print("Reposer les outils")
	await _do(TOOLS)
	await _finish()
	_check(not lou.has_tools and sim.tools_available(), "la caisse est de retour")


func _all_at_once() -> void:
	print("Tout en même temps")
	for id: String in ["washer", "dryer", "stove", "mouse"]:
		await _start(id)
	await _start("leak", sim.rooms[2])
	await _start("bulb", sim.rooms[5])
	sim.critic_today = true
	# Le bilan le plus long possible.
	sim.today["lost"] = 3
	for i in 6:
		sim.today["reviews"].append({"title": "CRITIQUE", "stars": 2, "notes": ["repas jamais servi", "fuite dans la chambre"]})
	_check(sim.incidents.active.size() == 6, "six problèmes en cours")
	await _shot("p7_tout")
	while not sim.day_over:
		sim.tick(30.0)
	await _frames(2)
	_check(sim.day_over and main.overlay.visible, "le bilan s'affiche quand même")
	await _shot("p8_bilan")
	var rect: Rect2 = main.overlay.find_children("*", "PanelContainer", true, false)[0].get_global_rect()
	_check(Rect2(0, 0, 480, 270).encloses(rect), "il tient à l'écran")
