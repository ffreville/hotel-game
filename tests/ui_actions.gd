extends UiDriver
## Choix de la personne, menu d'actions et poubelle avec de vrais clics.

const TRASH: Vector2 = Vector2(27.5 * 16, Hud.TOP + 11.5 * 16)
const STOVE: Vector2 = Vector2(24.5 * 16, Hud.TOP + 11.5 * 16)
const SHELF: Vector2 = Vector2(23.5 * 16, Hud.TOP + 12)

var main: Control
var sim: HotelSim


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	sim.incidents.planned.clear()
	await _press(main.overlay)
	GameState.paused = true
	var lou := sim.housekeeper()
	var noe := sim.cook()

	print("Choisir quelqu'un")
	for i in 2:
		await _click(main.hud._cards[2].get_global_rect().position + Vector2(40, 6))
		_check(main.selected_staff == noe and not main.menu.visible, "un clic choisit Noé, sans menu")
	await _shot("q1_cartes")
	_check(_overflow(main.hud).is_empty(), "les cartes tiennent")

	print("Menu d'actions")
	_check(await _act(main, SHELF) == "" and noe.has_order(Staff.Task.TAKE), "Noé peut prendre des draps")
	sim.cancel_order(noe, 0)
	await _click(SHELF)
	await _shot("q2_grise")
	await _key(KEY_TAB)
	await _key(KEY_TAB)
	await _frames(1)
	_check(main.selected_staff == lou and main.menu.entries[0]["reason"] == "", "Tab : le menu suit l'employé choisi")
	await _shot("q3_permis")
	await _click(STOVE)
	_check(main.menu.visible and main.menu.target == &"stove" and lou.queue.is_empty(), "un clic ailleurs ouvre l'autre menu")
	_check(_inside(), "en bas à droite aussi")
	await _click(Vector2(16 * 12, Hud.TOP + 6 * 16))
	_check(not main.menu.visible, "un clic dans le vide le ferme")

	print("Poubelle")
	main.selected_staff = noe
	noe.plates = 2
	await _frames(1)
	await _click(TRASH)
	await _shot("q4_poubelle")
	await _press_named(main.menu, "Act_trash")
	sim.tick(20.0)
	await _frames(2)
	_check(noe.plates == 0 and not main.hud._cards[2]._carried[4].visible, "les assiettes ont disparu de ses mains et de sa carte")
	sim.dirty_bin = 4
	await _shot("q5_apres")

	print("Client")
	while sim.guests.filter(func(g: Guest) -> bool: return sim.can_be_served(g) and not g.moving()).is_empty():
		sim.tick(1.0)
	var g: Guest = sim.guests.filter(func(o: Guest) -> bool: return sim.can_be_served(o) and not o.moving())[0]
	await _frames(1)
	await _click_guest(g)
	await _shot("q6_client")
	_check(main.menu.entries[0]["reason"] == "", "Noé peut encaisser")
	sim.guests.erase(g)
	g.state = Guest.State.GONE
	await _frames(2)
	_check(not main.menu.visible, "le menu se ferme quand le client est parti")

	print("Au matin")
	await _click(STOVE)
	while not sim.day_over:
		sim.tick(30.0)
	await _frames(2)
	_check(not main.menu.visible and main.overlay.visible, "le menu se ferme pour le bilan")
	print("ui_actions : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _inside() -> bool:
	return Rect2(0, 0, 480, 270).encloses(main.menu.get_global_rect())
