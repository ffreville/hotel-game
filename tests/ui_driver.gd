class_name UiDriver
extends Node
## Base des tests d'écran : vrais clics, vraies touches, captures.
## `-- --shots=<dossier>` (sans --headless) enregistre les images.

var _failures: int = 0
var _shots: String = ""


func _init() -> void:
	# Ne touche jamais à la partie du joueur.
	GameState.slots.clear()
	GameState.save_path = ""
	GameState.achievements = Achievements.new()
	# Grande taille, coin ouest : les tests cliquent des endroits fixes.
	load("res://scenes/main/main.gd").start_zoom = 1.0
	# Un hôtel déjà lancé, sauf pour les tests du départ.
	GameState.maker = StartedHotel.make
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.get_slice("=", 1)


## À l'écran. Déplace la carte jusqu'aux chambres de l'aile est.
func _room_point(room: Room) -> Vector2:
	return _map_point(Vector2(room.origin * 16) + Vector2(12, 24))


func _map_point(at: Vector2) -> Vector2:
	var main: Control = get("main")
	var on_screen: Vector2 = main.to_screen(Rect2(at, Vector2.ZERO)).position
	if not Rect2(20, Hud.TOP, 440, Hud.BOTTOM_Y - Hud.TOP - 16).has_point(on_screen):
		main.look_at_cell(at / 16.0)
		on_screen = main.to_screen(Rect2(at, Vector2.ZERO)).position
	return on_screen


## Retour au coin ouest.
func _west() -> void:
	(get("main") as Control).call("move_camera", Vector2.ZERO)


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


## Clique le bouton qui porte ce nom.
func _press_named(root: Node, button_name: String) -> void:
	await _frames(2)
	var found := root.find_children(button_name, "Button", true, false)
	if found.is_empty():
		_check(false, "bouton %s introuvable" % button_name)
		return
	await _click((found[0] as Button).get_global_rect().get_center())
	await _frames(2)


## Joue jusqu'au bilan du matin, le passe, met le jeu en pause avec cette somme
## en caisse, puis ouvre la boutique.
func _morning_shop(main: Control, money: int) -> void:
	var sim := GameState.sim
	while not sim.day_over:
		sim.tick(30.0)
	await _frames(2)
	while main.overlay.visible:
		await _press(main.overlay)
	GameState.paused = true
	sim.incidents.planned.clear()
	sim.money = money
	await _key(KEY_B)
	await _frames(1)


## Termine tout ce qui est commandé.
func _finish_works() -> void:
	var sim := GameState.sim
	while not sim.works.jobs.is_empty():
		sim.works.step(sim, 60.0)
	await _frames(2)


func _shot(shot_name: String) -> void:
	if _shots == "":
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_width() == 480:
		img.resize(1440, 810, Image.INTERPOLATE_NEAREST)
	img.save_png(_shots.path_join(shot_name + ".png"))


func _key(key: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	get_viewport().push_input(e)
	await _frames(1)


## Clique un endroit, puis l'action du menu (la première par défaut). Renvoie
## la raison si elle est grisée, ou "aucun menu".
func _act(main: Control, pos: Vector2, id: String = "") -> String:
	await _click(pos)
	var menu: ActionMenu = main.menu
	if not menu.visible:
		return "aucun menu"
	var entry: Dictionary = {}
	for e in menu.entries:
		if id == "" or e["id"] == StringName(id):
			entry = e
			break
	if entry.is_empty():
		await _key(KEY_ESCAPE)
		return "pas dans le menu"
	var button: Button = menu.find_child("Act_%s" % entry["id"], true, false)
	await _click(button.get_global_rect().get_center())
	if menu.visible:
		await _key(KEY_ESCAPE)
	return entry["reason"]


func _act_guest(main: Control, g: Guest, id: String = "") -> String:
	return await _act(main, _guest_point(g), id)


func _guest_point(g: Guest) -> Vector2:
	return g.pos * 16.0 + Vector2(8, Hud.TOP + 6)


func _click_guest(g: Guest, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _click(g.pos * 16.0 + Vector2(8, Hud.TOP + 6), button)


func _click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		get_viewport().push_input(e, true)
	# Appui et relâchement dans la même image : avec une vraie fenêtre, la
	# souris de l'ordinateur pourrait sinon quitter le bouton entre les deux.
	await _frames(2)
