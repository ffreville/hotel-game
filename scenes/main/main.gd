extends Control
## Écran de jeu : relie la simulation, l'affichage et l'interface.

var view: HotelView
## Deux tailles d'affichage. Dans une fenêtre 1440 × 810, un pixel du dessin
## en fait 3 ou 2 : il reste net.
const ZOOMS: Array[float] = [2.0 / 3.0, 1.0]
## Glisser de plus que ça déplace la carte ; moins, c'est un clic.
const DRAG_FROM: float = 4.0
const ARROW_SPEED: float = 260.0

## Zoom au lancement. Les tests d'écran partent de la grande taille.
static var start_zoom: float = ZOOMS[0]

var zoom: float = start_zoom
## Point de la carte, en pixels, dans le coin haut gauche de l'écran.
var camera: Vector2 = Vector2.ZERO
## Bouton de souris enfoncé sur la carte : où, et si la carte a déjà glissé.
var _press: Vector2 = Vector2.INF
var _dragged: bool = false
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
	hud.train_pressed.connect(_show_training)
	hud.auto_pressed.connect(_toggle_auto)
	hud.refuse_pressed.connect(_refuse_selected)
	hud.zoom_pressed.connect(switch_zoom)
	hud.look_pressed.connect(look_at_cell)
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


func _new_game(hotel: HotelData = Catalog.CLASSIC) -> void:
	GameState.new_game(_seed(), hotel)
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


func _new_in_slot(slot: int, guided: bool, hotel: HotelData) -> void:
	GameState.save_path = GameState.slots[slot]
	_new_game(hotel)
	GameState.sim.guided = guided
	if guided:
		_enter()
	else:
		title.visible = false
		if hotel == Catalog.CLASSIC:
			overlay.show_intro()
		else:
			overlay.show_hotel(hotel)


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
	zoom = start_zoom
	move_camera(Vector2.ZERO)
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
		_hovered = view.pick(to_map(mouse))
	if not _panel_open():
		var arrows := Vector2(Input.get_axis(&"ui_left", &"ui_right"), Input.get_axis(&"ui_up", &"ui_down"))
		if arrows != Vector2.ZERO:
			menu.close()
			move_camera(camera + arrows * ARROW_SPEED * delta / zoom)
	view.selected_staff = selected_staff
	view.selected_guest = selected_guest
	view.hovered_room = _hovered as Room if _hovered is Room else null
	hud.show_zoom(zoom < 1.0)
	hud.show_alerts(sim, delta)
	if menu.visible:
		if _panel_open():
			menu.close()
		else:
			menu.update(ActionList.title(selected_staff, menu.target), ActionList.for_target(sim, selected_staff, menu.target))
	hud.refresh(sim, selected_staff, selected_guest, _hovered, delta)
	_check_achievements(delta)
	if sim.celebrate and GameState.playing and not _panel_open():
		sim.celebrate = false
		_was_paused = GameState.paused
		GameState.paused = true
		overlay.show_restored(sim)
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
	for hotel in GameState.achievements.progress_in(GameState.sim):
		toast.announce_hotel(hotel)
	var fresh := GameState.achievements.check(GameState.sim)
	if not fresh.is_empty():
		toast.announce(fresh)
		sounds.play(&"evening")


## Réservation à faire ou à changer, ou client à reloger.
func _can_be_placed(g: Guest) -> bool:
	return (g.state == Guest.State.LOBBY and not g.checking_out) or GameState.sim.can_be_relocated(g)


func _panel_open() -> bool:
	return overlay.visible or shop.visible or title.visible


# --- Carte ------------------------------------------------------------------------

func to_map(point: Vector2) -> Vector2:
	return (point - _world.position) / zoom


func to_screen(rect: Rect2) -> Rect2:
	return Rect2(rect.position * zoom + _world.position, rect.size * zoom)


## La carte ne sort jamais de l'écran ; plus petite que lui, elle est centrée.
func move_camera(to: Vector2) -> void:
	var seen := Vector2(480, Hud.BOTTOM_Y - Hud.TOP) / zoom
	var room := Vector2(HotelMap.SIZE * HotelView.TILE) - seen
	camera = Vector2(
		clampf(to.x, 0.0, room.x) if room.x > 0.0 else room.x / 2.0,
		clampf(to.y, 0.0, room.y) if room.y > 0.0 else room.y / 2.0)
	_world.scale = Vector2(zoom, zoom)
	_world.position = Vector2(0, Hud.TOP) - (camera * zoom * 6.0).round() / 6.0


## Montre cette case au milieu de l'écran.
func look_at_cell(cell: Vector2) -> void:
	menu.close()
	move_camera(cell * HotelView.TILE + Vector2(8, 8) - Vector2(480, Hud.BOTTOM_Y - Hud.TOP) / zoom / 2.0)


## Change de taille en gardant ce qui est sous `point` à sa place.
func set_zoom(value: float, point: Vector2) -> void:
	if value == zoom:
		return
	menu.close()
	var under := to_map(point)
	zoom = value
	move_camera(under - (point - Vector2(0, Hud.TOP)) / zoom)


func switch_zoom() -> void:
	set_zoom(ZOOMS[1] if zoom == ZOOMS[0] else ZOOMS[0], Vector2(240, 122))


## Glisser, molette et gestes du pavé tactile. Vrai si l'événement est traité.
func _moves_map(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and _press != Vector2.INF:
		if not _dragged and _press.distance_to(event.position) > DRAG_FROM:
			_dragged = true
		if _dragged:
			move_camera(camera - event.relative / zoom)
		return true
	if event is InputEventPanGesture:
		menu.close()
		move_camera(camera + event.delta * 12.0 / zoom)
		return true
	if event is InputEventMagnifyGesture:
		if absf(event.factor - 1.0) > 0.02:
			set_zoom(ZOOMS[1] if event.factor > 1.0 else ZOOMS[0], event.position)
		return true
	if not event is InputEventMouseButton:
		return false
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed and _over_map(event.position):
			set_zoom(ZOOMS[1] if event.button_index == MOUSE_BUTTON_WHEEL_UP else ZOOMS[0], event.position)
		return true
	if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _press != Vector2.INF and not _dragged:
			_click(view.pick(to_map(_press)), _press)
		_press = Vector2.INF
		return true
	return false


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
	if _moves_map(event):
		return
	if event is InputEventMouseButton and event.pressed:
		menu.close()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			selected_guest = null
			var target: Variant = view.pick(to_map(event.position)) if _over_map(event.position) else null
			if target is Room:
				target = (target as Room).guest
			if target is Guest and _can_be_placed(target as Guest):
				selected_guest = target
		elif event.button_index == MOUSE_BUTTON_LEFT and _over_map(event.position):
			_press = event.position
			_dragged = false
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event.keycode)


func _key(key: Key) -> void:
	match key:
		KEY_SPACE:
			GameState.paused = not GameState.paused
		KEY_1, KEY_2, KEY_3:
			hud.set_speed(key - KEY_0)
		KEY_Z:
			switch_zoom()
		KEY_B:
			_open_shop()
		KEY_O:
			_show_goals()
		KEY_A:
			_toggle_auto(selected_staff)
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


## Autonome ou non : enchaîne seul ses tâches, ou attend les clics.
func _toggle_auto(who: Staff) -> void:
	GameState.sim.set_auto(who, not who.auto)
	hud.show_message("%s enchaîne ses tâches sans attendre." % who.name if who.auto else "%s attend tes ordres." % who.name, false)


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
	elif target is StringName and target == &"lot":
		_open_shop(view.lot_at(to_map(at)))
	elif target is StringName and String(target).begins_with("no_"):
		_open_shop(-1, StringName(String(target).trim_prefix("no_")))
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


func _pick_staff(who: Staff) -> void:
	selected_staff = who


func _show_training(who: Staff) -> void:
	selected_staff = who
	menu.open(get_viewport().get_mouse_position(), who, ActionList.title(who, who), ActionList.for_target(GameState.sim, who, who))


func _on_action(entry: Dictionary) -> void:
	var sim := GameState.sim
	var target: RefCounted = entry["target"]
	var error := ""
	menu.close()
	if entry["task"] >= 0:
		error = sim.ask(selected_staff, entry["task"], target)
	elif entry["id"] == &"choose":
		if _can_be_placed(target as Guest):
			selected_guest = target
	elif entry["id"] == &"movecat":
		sim.move_cat()
	elif entry["id"] == &"refuse":
		sim.refuse(target as Guest)
	elif target is Staff:
		error = sim.team.train(sim, target as Staff, String(entry["id"]).trim_prefix("train").to_int() as Staff.Skill)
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


## Le jeu attend pendant les achats. `lot` : emplacement à montrer, ou -1 ;
## `wing` : pièce à montrer.
func _open_shop(lot: int = -1, wing: StringName = &"") -> void:
	if _panel_open():
		return
	_was_paused = GameState.paused
	GameState.paused = true
	shop.open(GameState.sim, lot, wing)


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
