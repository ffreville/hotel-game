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
var title: TitleMenu
var guide: Guide
var toast: AchievementToast
var _check_in: float = 0.0
var selected_staff: Staff
var selected_guest: Guest
var _hovered: Variant = null
## Écrans du matin encore à montrer après le bilan.
var _screens: Array[Callable] = []
## La partie était en pause avant l'écran des objectifs, la boutique ou le menu.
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
	hud.menu_pressed.connect(_open_pause)
	hud.goals_pressed.connect(_show_goals)
	hud.shop_pressed.connect(_open_shop)
	guide = Guide.new()
	add_child(guide)
	menu = ActionMenu.new()
	menu.chosen.connect(_on_action)
	add_child(menu)
	overlay = Overlay.new()
	overlay.confirmed.connect(_on_overlay_confirmed)
	add_child(overlay)
	shop = ShopPanel.new()
	shop.closed.connect(_close_shop)
	shop.changed.connect(GameState.save)
	add_child(shop)
	title = TitleMenu.new()
	title.sounds = sounds
	title.play_pressed.connect(_play_slot)
	title.new_pressed.connect(_new_in_slot)
	title.resume_pressed.connect(_close_pause)
	title.rules_pressed.connect(_show_rules)
	title.leave_pressed.connect(_leave)
	add_child(title)
	toast = AchievementToast.new()
	add_child(toast)
	Settings.apply()
	if _seed() >= 0 or GameState.slots.is_empty():
		# Partie jetable : on joue tout de suite, rien n'est enregistré.
		GameState.save_path = ""
		GameState.achievements = Achievements.new()
		_new_game()
		overlay.show_intro()
	else:
		_show_title()


## Graine demandée avec `-- --seed=12`, ou -1.
func _seed() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			return arg.get_slice("=", 1).to_int()
	return -1


func _new_game() -> void:
	GameState.new_game(_seed())
	_attach()


# --- Menus ------------------------------------------------------------------------

## Menu de départ, avec la dernière partie jouée (ou un hôtel neuf) en décor.
func _show_title() -> void:
	overlay.visible = false
	var last := GameState.last_slot()
	if last >= 0 and _load(last):
		pass
	else:
		_new_game()
	title.open(TitleMenu.Page.MAIN)


func _load(slot: int) -> bool:
	GameState.save_path = GameState.slots[slot]
	if not GameState.resume():
		return false
	_attach()
	return true


func _play_slot(slot: int) -> void:
	if _load(slot):
		_enter()


func _new_in_slot(slot: int, guided: bool) -> void:
	GameState.save_path = GameState.slots[slot]
	_new_game()
	GameState.sim.guided = guided
	if guided:
		_enter()
	else:
		title.visible = false
		overlay.show_intro()


## Entre dans la partie : à partir d'ici, elle est enregistrée.
func _enter() -> void:
	title.visible = false
	overlay.visible = false
	GameState.playing = true
	if GameState.sim.day_over:
		_next_day()
		return
	GameState.paused = false
	GameState.save()


func _open_pause() -> void:
	if _panel_open():
		return
	menu.close()
	GameState.save()
	_was_paused = GameState.paused
	GameState.paused = true
	title.open(TitleMenu.Page.PAUSE)


func _close_pause() -> void:
	title.visible = false
	GameState.paused = _was_paused
	_was_paused = false


func _show_rules() -> void:
	title.visible = false
	overlay.show_intro(true)


func _leave() -> void:
	GameState.save()
	GameState.playing = false
	if GameState.slots.is_empty():
		title.visible = false
		_new_game()
		overlay.show_intro()
	else:
		_show_title()


## Branche l'écran sur la partie qui vient de commencer ou d'être relue.
func _attach() -> void:
	selected_guest = null
	_hovered = null
	_was_paused = false
	_screens.clear()
	guide.reset()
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
	if menu.visible:
		if _panel_open():
			menu.close()
		else:
			menu.update(ActionList.title(selected_staff, menu.target), ActionList.for_target(sim, selected_staff, menu.target))
	hud.refresh(sim, selected_staff, selected_guest, _hovered, delta)
	_check_achievements(delta)
	toast.hold = _panel_open()
	if _panel_open():
		guide.visible = false
	else:
		guide.refresh(self, delta)


## Deux fois par seconde. Le décor du menu de départ ne compte pas.
func _check_achievements(delta: float) -> void:
	_check_in -= delta
	if _check_in > 0.0 or not GameState.playing or title.visible:
		return
	_check_in = 0.5
	var fresh := GameState.achievements.check(GameState.sim)
	if not fresh.is_empty():
		toast.announce(fresh)
		sounds.play(&"evening")


## Réservation à faire ou à changer, ou client à reloger.
func _can_be_placed(g: Guest) -> bool:
	return (g.state == Guest.State.LOBBY and not g.checking_out) or GameState.sim.can_be_relocated(g)


func _panel_open() -> bool:
	return overlay.visible or shop.visible or title.visible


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
		elif title.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			title.back()
		elif overlay.visible and overlay.closable and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_O, KEY_ESCAPE]:
			_on_overlay_confirmed()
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
			elif selected_guest != null:
				selected_guest = null
			else:
				_open_pause()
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
	var place: Variant = menu.target
	menu.close()
	if entry["task"] >= 0:
		error = sim.order(selected_staff, entry["task"], target)
	elif entry["id"] == &"choose":
		if _can_be_placed(target as Guest):
			selected_guest = target
	elif entry["id"] == &"movecat":
		sim.move_cat()
	elif entry["id"] == &"refuse":
		sim.refuse(target as Guest)
	elif target is Staff:
		error = sim.set_post(target as Staff, String(entry["id"]).trim_prefix("post").to_int() as Staff.Post)
		if error == "" and not place is Staff:
			# Poste changé pour agir ici : l'action est de nouveau proposée.
			# Après le clic en cours, qui le refermerait.
			_reopen_menu.call_deferred(menu.at, place)
	_answer(error)


func _reopen_menu(at: Vector2, place: Variant) -> void:
	menu.open(at, place, ActionList.title(selected_staff, place), ActionList.for_target(GameState.sim, selected_staff, place))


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
