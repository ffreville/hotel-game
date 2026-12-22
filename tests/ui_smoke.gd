extends Node
## Test de fumée de l'écran de jeu : vrais clics sur la vraie scène, et on
## vérifie que les ordres arrivent jusqu'à la simulation. Avec
## `-- --shots=<dossier>` (sans --headless), enregistre aussi des captures.

var _failures: int = 0
var _shots: String = ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.get_slice("=", 1)
	var main: Control = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	var hud: Hud = main.hud
	var overlay: Overlay = main.overlay
	var sim := GameState.sim
	sim.rng.seed = 7
	_check(overlay.visible and GameState.paused, "l'intro s'affiche, le temps est arrêté")
	await _shot("1_intro")
	await _press(overlay)
	_check(not overlay.visible and not GameState.paused, "la partie démarre")
	GameState.paused = true

	var room := sim.rooms[0]
	var leaving := room.guest
	while leaving.state != Guest.State.LOBBY or leaving.moving():
		sim.tick(1.0)
	await _frames(2)
	await _key(KEY_TAB)
	await _click(leaving.pos * 16.0 + Vector2(8, Hud.TOP + 6))
	_check(sim.receptionist().has_order(Staff.Task.SERVE, null, leaving), "clic sur un départ : ordre d'encaisser")
	await _shot("2_depart")
	await _key(KEY_TAB)
	while sim.rooms[1].state != Room.State.DIRTY:
		sim.tick(1.0)
	await _frames(2)
	_check(room.state == Room.State.DIRTY, "la 101 est à faire après le départ")
	await _click(Vector2(23.5 * 16, Hud.TOP + 12))
	_check(sim.housekeeper().has_order(Staff.Task.TAKE), "clic sur l'étagère : prendre des draps")
	await _click(_room_point(room))
	_check(sim.housekeeper().has_order(Staff.Task.CLEAN, room), "clic sur la chambre : ordre de ménage")
	await _click(Vector2(27.5 * 16, Hud.TOP + 11.5 * 16))
	_check(sim.housekeeper().has_order(Staff.Task.DROP), "clic sur le bac : déposer le linge")
	await _click(Vector2(26.5 * 16, Hud.TOP + 20))
	_check(sim.housekeeper().has_order(Staff.Task.WASHER), "clic sur le lave-linge : ordre de lessive")
	await _key(KEY_TAB)
	_check(main.selected_staff == sim.receptionist(), "Tab change d'employé")
	await _click(_room_point(sim.rooms[1]))
	_check(sim.receptionist().has_order(Staff.Task.CLEAN, sim.rooms[1]), "l'accueil peut aider au ménage")
	sim.tick(32.0)
	await _shot("2_menage")

	while sim.unassigned_guests().is_empty() and not sim.day_over:
		sim.tick(1.0)
	sim.tick(8.0)
	var g := sim.unassigned_guests()[0]
	await _click(g.pos * 16.0 + Vector2(8, Hud.TOP + 6))
	_check(main.selected_guest == g, "clic sur un client : sélection")
	await _shot("3_attribution")
	var target: Room = null
	for r in sim.rooms:
		if r.guest == null and r.type.capacity >= g.type.party_size:
			target = r
	await _click(_room_point(target))
	_check(g.room == target and main.selected_guest == null, "clic sur une chambre : attribution")

	await _shot("4_reserve")
	await _click(g.pos * 16.0 + Vector2(8, Hud.TOP + 6))
	_check(sim.receptionist().has_order(Staff.Task.SERVE, null, g), "second clic sur le client : remettre la clé")
	sim.tick(60.0)
	_check(g.state == Guest.State.IN_ROOM, "le client est dans sa chambre")
	await _shot("4_apres_midi")
	while not sim.day_over:
		sim.tick(5.0)
		if sim.minute > 20.8 * 60.0 and sim.minute < 20.9 * 60.0:
			await _shot("5_soir")
	await _frames(2)
	_check(overlay.visible, "le bilan s'affiche le soir")
	await _shot("6_bilan")
	await _press(overlay)
	_check(sim.day == 2 and not overlay.visible, "jour suivant")
	while not sim.finished:
		sim.tick(60.0)
		if sim.day_over:
			await _press(overlay)
	_check(overlay.visible, "écran de fin")
	await _shot("7_fin")
	await _press(overlay)
	_check(GameState.sim != sim and GameState.sim.day == 1, "rejouer lance une nouvelle partie")

	_check(_overflow(hud).is_empty(), "rien ne dépasse de l'écran : %s" % [_overflow(hud)])
	print("ui_smoke : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _room_point(room: Room) -> Vector2:
	return Vector2(room.origin * 16) + Vector2(12, 24 + Hud.TOP)


func _overflow(root: Control) -> Array[String]:
	var out: Array[String] = []
	for c: Control in root.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and not Rect2(0, 0, 480, 270).encloses(c.get_global_rect()):
			out.append("%s %s" % [c, c.get_global_rect()])
	return out


func _check(condition: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if condition else "ÉCHEC", what])
	if not condition:
		_failures += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _press(root: Node) -> void:
	await _frames(2)
	var buttons := root.find_children("*", "Button", true, false)
	await _click((buttons[0] as Button).get_global_rect().get_center())
	await _frames(2)


func _shot(shot_name: String) -> void:
	if _shots == "":
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	img.save_png(_shots.path_join(shot_name + ".png"))


func _key(key: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	get_viewport().push_input(e)
	await _frames(1)


func _click(pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		get_viewport().push_input(e, true)
		await _frames(1)
