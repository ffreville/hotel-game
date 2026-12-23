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
var selected_staff: Staff
var selected_guest: Guest
var _hovered: Variant = null
## Écrans du soir encore à montrer, entre le bilan et la boutique.
var _screens: Array[Callable] = []
## La partie était en pause avant l'écran des objectifs.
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
	hud.staff_picked.connect(func(who: Staff) -> void: selected_staff = who)
	hud.refuse_pressed.connect(_refuse_selected)
	hud.level_pressed.connect(switch_level)
	hud.sound_pressed.connect(sounds.toggle)
	hud.goals_pressed.connect(_show_goals)
	overlay = Overlay.new()
	overlay.confirmed.connect(_on_overlay_confirmed)
	overlay.restart_pressed.connect(_new_game)
	add_child(overlay)
	shop = ShopPanel.new()
	shop.closed.connect(_next_day)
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
	GameState.sim.cue.connect(sounds.play)
	hud.setup(GameState.sim)


func _process(delta: float) -> void:
	var sim := GameState.sim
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
	hud.refresh(sim, selected_staff, selected_guest, _hovered, delta)


## Réservation à faire ou à changer, ou client à reloger.
func _can_be_placed(g: Guest) -> bool:
	return (g.state == Guest.State.LOBBY and not g.checking_out) or GameState.sim.can_be_relocated(g)


func _panel_open() -> bool:
	return overlay.visible or shop.visible


func show_level(value: int) -> void:
	level = value
	_world.position = Vector2(0, Hud.TOP - level * HotelMap.FLOOR_ROWS * HotelView.TILE)


func switch_level() -> void:
	show_level(1 - level)


func _over_map(point: Vector2) -> bool:
	return point.y >= Hud.TOP and point.y < Hud.BOTTOM_Y


func _unhandled_input(event: InputEvent) -> void:
	if _panel_open():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			selected_guest = null
			var target: Variant = view.pick(event.position - _world.position) if _over_map(event.position) else null
			if target is Room:
				target = (target as Room).guest
			if target is Guest and _can_be_placed(target as Guest):
				selected_guest = target
		elif event.button_index == MOUSE_BUTTON_LEFT and _over_map(event.position):
			_click(view.pick(event.position - _world.position))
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
		KEY_O:
			_show_goals()
		KEY_M:
			sounds.toggle()
		KEY_ESCAPE:
			selected_guest = null
		KEY_TAB:
			var all := GameState.sim.staff
			selected_staff = all[(all.find(selected_staff) + 1) % all.size()]


func _click(target: Variant) -> void:
	var sim := GameState.sim
	var error := ""
	if target is Guest:
		var g := target as Guest
		if Restaurant.can_be_fed(g):
			selected_guest = null
			error = sim.order(selected_staff, Staff.Task.FEED, g)
		elif g.state == Guest.State.AT_TABLE:
			error = "Ce client est en train de manger."
		elif g.state != Guest.State.LOBBY:
			error = "Ce client est déjà au comptoir."
		elif g != selected_guest and sim.can_be_served(g):
			selected_guest = null
			error = sim.order(selected_staff, Staff.Task.SERVE, g)
		else:
			selected_guest = null if g == selected_guest else g
	elif target is Staff:
		selected_staff = target
	elif target is Room:
		if selected_guest != null:
			if selected_guest.state == Guest.State.IN_ROOM:
				error = sim.relocate(selected_guest, target as Room)
			else:
				error = sim.assign(selected_guest, target as Room)
			if error == "":
				selected_guest = null
		else:
			error = _click_room(target as Room)
	elif target is Incident:
		error = sim.order(selected_staff, Staff.Task.REPAIR, target as Incident)
	elif target is DiningTable:
		error = sim.order(selected_staff, Staff.Task.CLEAR, target as DiningTable)
	elif target is StringName:
		var incident := Hud.zone_incident(target)
		var tasks := {&"desk": Staff.Task.DESK, &"shelf": Staff.Task.TAKE, &"bin": Staff.Task.DROP, &"tools": Staff.Task.TOOLS,
			&"stove": Staff.Task.COOK, &"pass": Staff.Task.PLATES, &"washer": Staff.Task.WASHER, &"dryer": Staff.Task.DRYER, &"coffee": Staff.Task.BREAK}
		if incident != null:
			error = sim.order(selected_staff, Staff.Task.REPAIR, incident)
		elif target == &"stairs":
			switch_level()
		elif target == &"lot":
			error = "Ici, on construit le soir, à la boutique."
		elif target == &"fuse":
			error = "Le courant marche très bien."
		else:
			error = sim.order(selected_staff, tasks[target])
	else:
		selected_guest = null
		return
	sounds.play(&"click" if error == "" else &"error")
	if error != "":
		hud.show_message(error, true)


## Le plus urgent d'abord : room service, puis panne, puis ménage.
func _click_room(room: Room) -> String:
	var sim := GameState.sim
	if room.guest != null and room.guest.meal_in_room and Restaurant.can_be_fed(room.guest) and not selected_staff.has_tools:
		return sim.order(selected_staff, Staff.Task.FEED, room.guest)
	if room.incident != null:
		return sim.order(selected_staff, Staff.Task.REPAIR, room.incident)
	return sim.order(selected_staff, Staff.Task.CLEAN, room)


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
		shop.open(sim)
		return
	GameState.paused = _was_paused
	_was_paused = false
	GameState.save()


func _next_day() -> void:
	shop.visible = false
	GameState.sim.start_next_day()
	hud.show_team(GameState.sim)
	if not GameState.sim.staff.has(selected_staff):
		selected_staff = GameState.sim.housekeeper()
	GameState.paused = false
	GameState.save()
