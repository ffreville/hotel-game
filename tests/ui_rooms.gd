extends UiDriver
## Bar, salle de jeux et formation depuis la carte, avec de vrais clics.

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
	sim.rating.stars = 3
	sim.money = 1500

	print("Former depuis la carte")
	var noe := sim.cook()
	await _press_named(main.hud._cards[2], "Train")
	_check(main.menu.visible and main.selected_staff == noe and main.menu.entries.size() == 4, "« Former » ouvre les quatre formations")
	await _shot("r1_former")
	_check(_overflow(main.menu).is_empty() and _overflow(main.hud).is_empty(), "tout tient à l'écran")
	await _press_named(main.menu, "Act_train1")
	_check(noe.absent and not main.menu.visible, "Noé part en formation")
	await _finish_works()
	_check(noe.skills[1] == 1, "et revient plus rapide au ménage")

	print("Construire")
	await _key(KEY_Z)
	_check(main.zoom < 1.0, "Z dézoome")
	await _shot("r2_terrain")
	await _click(_cell(Vector2i(3, 15)))
	_check(main.shop.visible and main.shop.wing == &"bar", "clic sur le terrain, dézoomé : la boutique montre le bar")
	await _shot("r3_boutique")
	_check(_overflow(main.shop).is_empty(), "la boutique tient à l'écran")
	await _press_named(main.shop, "Buy_bar")
	await _press_named(main.shop, "Wing_games")
	await _press_named(main.shop, "Buy_games")
	_check(sim.works.sites() == 2, "deux chantiers")
	for room_name: String in ["Room101", "Room201"]:
		await _press_named(main.shop, room_name)
		_check(_overflow(main.shop).is_empty(), "la page %s tient aussi" % room_name)
	await _key(KEY_ESCAPE)
	await _shot("r4_chantier")
	await _finish_works()
	await _shot("r5_ouvert")

	print("Déplacer la carte")
	await _key(KEY_Z)
	_check(main.zoom == 1.0, "Z agrandit")
	_west()
	await _drag(Vector2(300, 120), Vector2(100, 60))
	_check(main.camera.is_equal_approx(Vector2(200, 60)) and not main.menu.visible, "glisser déplace la carte, sans cliquer (%s)" % main.camera)
	await _shot("r5b_glisse")
	await _drag(Vector2(100, 60), Vector2(470, 220))
	_check(main.camera == Vector2.ZERO, "sans jamais en sortir")
	await _click(Vector2(200, 100), MOUSE_BUTTON_WHEEL_DOWN)
	_check(main.zoom < 1.0, "la molette dézoome")

	print("Servir à boire")
	for g in sim.guests:
		g.meal = Guest.Meal.NONE
		g.checkout_minute = -1.0
		g.out_minute = -1.0
	sim.minute = 18.0 * 60.0
	var here := sim.guests.filter(func(g: Guest) -> bool: return g.state == Guest.State.IN_ROOM)
	here[0].bar_minute = sim.minute
	here[1].bar_minute = sim.minute
	here[2].games_minute = sim.minute
	var limit := 60
	while sim.leisure.waiting(sim).size() < 2 and limit > 0:
		sim.tick(1.0)
		limit -= 1
	await _frames(2)
	await _shot("r6_bar")
	main.move_camera(Vector2(999, 0))
	await _press_named(main.hud, "Alert_drink")
	var seen: Rect2 = main.to_screen(Rect2(sim.leisure.waiting(sim)[0].pos * 16.0, Vector2(16, 16)))
	_check(Rect2(0, Hud.TOP, 480, Hud.BOTTOM_Y - Hud.TOP).encloses(seen), "la notification montre le bar")
	main.selected_staff = noe
	_check(await _act(main, _cell(Vector2i(4, 14))) == "", "clic sur le comptoir : servir")
	_check(noe.queue.size() == 1 and noe.queue[0]["task"] == Staff.Task.DRINK, "Noé y va")
	var other: Guest = here[1] if noe.queue[0]["target"] == here[0] else here[0]
	await _click(_map_point(other.pos * 16.0 + Vector2(8, 6)))
	_check(main.menu.visible and main.menu.target == other, "clic sur l'autre client aussi")
	await _shot("r7_menu")
	await _press_named(main.menu, "Act_drink%d" % other.fun_spot)
	limit = 60
	while not noe.queue.is_empty() and limit > 0:
		sim.tick(1.0)
		limit -= 1
		if noe.work_left > 1.0 and limit > 0:
			await _shot("r8_service")
	_check(other.fun_left > 0.0, "tous les deux ont leur verre")

	print("Relever les pièces")
	while sim.leisure.coins == 0 and limit > -60:
		sim.tick(1.0)
		limit -= 1
	var money := sim.money
	await _frames(1)
	_check(await _act(main, _cell(Vector2i(46, 6))) == "", "clic dans la salle de jeux")
	limit = 60
	while not noe.queue.is_empty() and limit > 0:
		sim.tick(1.0)
		limit -= 1
	_check(sim.money > money and sim.leisure.coins == 0, "les pièces sont en caisse")
	await _shot("r9_fin")
	print("ui_rooms : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _drag(from: Vector2, to: Vector2) -> void:
	for step in 4:
		var e: InputEventMouse = InputEventMouseMotion.new() if step in [1, 2] else InputEventMouseButton.new()
		e.position = [from, from.lerp(to, 0.5), to, to][step]
		e.global_position = e.position
		if e is InputEventMouseButton:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = step == 0
		else:
			e.relative = (to - from) / 2.0
		get_viewport().push_input(e, true)
	await _frames(2)


func _cell(cell: Vector2i) -> Vector2:
	return _map_point(Vector2(cell * 16) + Vector2(8, 8))
