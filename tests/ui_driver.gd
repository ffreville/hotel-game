class_name UiDriver
extends Node
## Base des tests d'écran : vrais clics, vraies touches, captures.
## `-- --shots=<dossier>` (sans --headless) enregistre les images.

var _failures: int = 0
var _shots: String = ""


func _init() -> void:
	# Ne touche jamais à la partie du joueur.
	GameState.save_path = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.get_slice("=", 1)


## À l'écran, quand son étage est affiché.
func _room_point(room: Room) -> Vector2:
	return Vector2(room.origin * 16) + Vector2(12, 24 + Hud.TOP - room.level() * HotelMap.FLOOR_ROWS * 16)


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
