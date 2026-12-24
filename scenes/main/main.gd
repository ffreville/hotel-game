extends Control
## Écran de jeu : relie la simulation, l'affichage et l'interface.

var view: HotelView
## Niveau affiché. 0 : rez-de-chaussée, 1 : étage.
var level: int = 0
var sounds: SoundBox
var _world: Node2D
var hud: Hud
var overlay: Overlay
var shop: ShopPanel
var menu: ActionMenu
var selected_staff: Staff
var selected_guest: Guest
var _hovered: Variant = null
## Écrans du matin encore à montrer après le bilan.
var _screens: Array[Callable] = []
## La partie était en pause avant l'écran des objectifs ou la boutique.
var _was_paused: bool = false


func _ready() -> void:
	theme = PixelTheme.build()
	RenderingServer.set_default_clear_color(Pal.INK)
	sounds = SoundBox.new()
	add_child(sounds)
	_world = Node2D.new()
	add_child(_world)
	_world.add_child(FloorView.new())
	view = HotelView.new()
	_world.add_child(view)
	hud = Hud.new()
	add_child(hud)
	hud.staff_picked.connect(_pick_staff)
	hud.post_pressed.connect(func(who: Staff) -> void:
		selected_staff = who
		_show_posts(who))
	hud.refuse_pressed.connect(_refuse_selected)
	hud.level_pressed.connect(switch_level)
	hud.sound_pressed.connect(sounds.toggle)
	hud.goals_pressed.connect(_show_goals)
	hud.shop_pressed.connect(_open_shop)
	menu = ActionMenu.new()
	menu.chosen.connect(_on_action)
	add_child(menu)
	overlay = Overlay.new()
	overlay.confirmed.connect(_on_overlay_confirmed)
	overlay.restart_pressed.connect(_new_game)
	add_child(overlay)
	shop = ShopPanel.new()
	shop.closed.connect(_close_shop)
	shop.changed.connect(GameState.save)
	add_child(shop)
	if _seed() < 0 and GameState.resume():
		_attach()
		overlay.show_resume(GameState.sim)
	else:
		_new_game()


## Graine demandée avec `-- --seed=12`, ou -1.
func _seed() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			return arg.get_slice("=", 1).to_int()
	return -1


func _new_game() -> void:
	# Une partie de test ne remplace pas celle du joueur.
	if _seed() >= 0:
		GameState.save_path = ""
	GameState.new_game(_seed())
	_attach()
	overlay.show_intro()


## Branche l'écran sur la partie qui vient de commencer ou d'être relue.
func _attach() -> void:
	selected_guest = null
	_hovered = null
	_was_paused = false
	_screens.clear()
	show_level(0)
	selected_staff = GameState.sim.housekeeper()
	GameState.sim.day_ended.connect(_on_day_ended)
	GameState.sim.night_started.connect(_on_night_started)
	GameState.sim.night_call.connect(_on_night_call)
	GameState.sim.cue.connect(sounds.play)
	hud.setup(GameState.sim)


func _process(delta: float) -> void:
	var sim := GameState.sim
	if not sim.staff.has(selected_staff):
		selected_staff = sim.housekeeper()
	if selected_guest != null and not _can_be_placed(selected_guest):
		selected_guest = null
	_hovered = null
	var mouse := get_viewport().get_mouse_position()
	if not _panel_open() and _over_map(mouse):
		_hovered = view.pick(mouse - _world.position)
	view.selected_staff = selected_staff
	view.selected_guest = selected_guest
	view.hovered_room = _hovered as Room if _hovered is Room else null
	hud.show_level(sim, level)
	hud.show_sound(sounds.enabled)
	if menu.visible:
		if _panel_open():
			menu.close()
		else:
			menu.update(ActionList.title(selected_staff, menu.target), ActionList.for_target(sim, selected_staff, menu.target))
	hud.refresh(sim, selected_staff, selected_guest, _hovered, delta)


## Réservation à faire ou à changer, ou client à reloger.
func _can_be_placed(g: Guest) -> bool:
	return (g.state == Guest.State.LOBBY and not g.checking_out) or GameState.sim.can_be_relocated(g)


func _panel_open() -> bool:
	return overlay.visible or shop.visible


func show_level(value: int) -> void:
	menu.close()
	level = value
	_world.position = Vector2(0, Hud.TOP - level * HotelMap.FLOOR_ROWS * HotelView.TILE)


func switch_level() -> void:
	show_level(1 - level)


func _over_map(point: Vector2) -> bool:
	return point.y >= Hud.TOP and point.y < Hud.BOTTOM_Y


func _unhandled_input(event: InputEvent) -> void:
	if _panel_open():
		if shop.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_B, KEY_ESCAPE]:
			_close_shop()
		return
	if event is InputEventMouseButton and event.pressed:
		menu.close()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			selected_guest = null
			var target: Variant = view.pick(event.position - _world.position) if _over_map(event.position) else null
			if target is Room:
				target = (target as Room).guest
			if target is Guest and _can_be_placed(target as Guest):
				selected_guest = target
		elif event.button_index == MOUSE_BUTTON_LEFT and _over_map(event.position):
			_click(view.pick(event.position - _world.position), event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event.keycode)


func _key(key: Key) -> void:
	match key:
		KEY_SPACE:
			GameState.paused = not GameState.paused
		KEY_1, KEY_2, KEY_3:
			hud.set_speed(key - KEY_0)
		KEY_E:
			switch_level()
		KEY_B:
			_open_shop()
		KEY_O:
			_show_goals()
		KEY_M:
			sounds.toggle()
		KEY_ESCAPE:
			if menu.visible:
				menu.close()
			else:
				selected_guest = null
		KEY_TAB:
			var all := GameState.sim.staff
			selected_staff = all[(all.find(selected_staff) + 1) % all.size()]


## Clic sur la carte : choisit un employé, attribue une chambre au client
## sélectionné, ou ouvre le menu des actions possibles à cet endroit.
func _click(target: Variant, at: Vector2) -> void:
	var sim := GameState.sim
	var error := ""
	if target is Staff:
		_pick_staff(target as Staff)
	elif target is Room and selected_guest != null:
		if selected_guest.state == Guest.State.IN_ROOM:
			error = sim.relocate(selected_guest, target as Room)
		else:
			error = sim.assign(selected_guest, target as Room)
		if error == "":
			selected_guest = null
	elif target is StringName and target == &"stairs":
		switch_level()
	elif target is StringName and target == &"lot":
		_open_shop(view.lot_at(at - _world.position))
	else:
		selected_guest = null
		if target == null:
			return
		var actions := ActionList.for_target(sim, selected_staff, target)
		if actions.is_empty():
			error = ActionList.nothing(target)
		else:
			menu.open(at, target, ActionList.title(selected_staff, target), actions)
	_answer(error)


func _answer(error: String) -> void:
	sounds.play(&"click" if error == "" else &"error")
	if error != "":
		hud.show_message(error, true)


## Un premier clic choisit l'employé, un second ouvre le choix du poste.
func _pick_staff(who: Staff) -> void:
	if who == selected_staff:
		_show_posts(who)
	selected_staff = who


func _show_posts(who: Staff) -> void:
	menu.open(get_viewport().get_mouse_position(), who, ActionList.title(who, who), ActionList.for_target(GameState.sim, who, who))


func _on_action(entry: Dictionary) -> void:
	var sim := GameState.sim
	var target: RefCounted = entry["target"]
	var error := ""
	menu.close()
	if entry["task"] >= 0:
		error = sim.order(selected_staff, entry["task"], target)
	elif entry["id"] == &"choose":
		if _can_be_placed(target as Guest):
			selected_guest = target
	elif entry["id"] == &"refuse":
		sim.refuse(target as Guest)
	elif target is Staff:
		error = sim.set_post(target as Staff, String(entry["id"]).trim_prefix("post").to_int() as Staff.Post)
	_answer(error)


func _refuse_selected() -> void:
	if selected_guest != null:
		GameState.sim.refuse(selected_guest)
		selected_guest = null


func _on_day_ended(report: Dictionary) -> void:
	selected_guest = null
	GameState.save()
	var sim := GameState.sim
	_screens.clear()
	if report["promoted"]:
		_screens.append(overlay.show_star.bind(sim))
	if sim.week_over():
		_screens.append(overlay.show_week.bind(sim))
	overlay.show_report(report)


func _show_goals() -> void:
	if _panel_open():
		return
	_was_paused = GameState.paused
	GameState.paused = true
	overlay.show_goals(GameState.sim)


func _on_overlay_confirmed() -> void:
	var sim := GameState.sim
	if not _screens.is_empty():
		(_screens.pop_front() as Callable).call()
		return
	GameState.playing = true
	overlay.visible = false
	if sim.day_over:
		_next_day()
		return
	GameState.paused = _was_paused
	_was_paused = false
	GameState.save()


func _next_day() -> void:
	GameState.sim.start_next_day()
	GameState.speed = 1.0
	GameState.paused = false
	GameState.save()


## Le jeu attend pendant les achats. `lot` : emplacement à montrer, ou -1.
func _open_shop(lot: int = -1) -> void:
	if _panel_open():
		return
	_was_paused = GameState.paused
	GameState.paused = true
	shop.open(GameState.sim, lot)


func _close_shop() -> void:
	shop.visible = false
	GameState.paused = _was_paused
	_was_paused = false
	GameState.save()


func _on_night_started() -> void:
	selected_guest = null
	GameState.speed = 1.0
	hud.show_message("La nuit tombe. ×20 pour l'accélérer.", true)


## Fin de l'accéléré : il se passe quelque chose.
func _on_night_call() -> void:
	GameState.speed = 1.0
