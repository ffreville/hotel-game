class_name TitleMenu
extends ColorRect
## Menu de départ et menu de pause, par-dessus l'hôtel assombri.

## Joue la partie de cette place (numéro à partir de 0).
signal play_pressed(slot: int)
signal new_pressed(slot: int, guided: bool, hotel: HotelData)
signal resume_pressed
signal rules_pressed
signal leave_pressed

enum Page { MAIN, SLOTS, NEW, OPTIONS, PAUSE, ACHIEVEMENTS, HOTELS }

var page: Page = Page.MAIN
var sounds: SoundBox
var _box: VBoxContainer
## Page où ramène « Retour » : menu de départ ou de pause.
var _home: Page = Page.MAIN
var _new_slot: int = 0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 4)
	panel.add_child(_box)


## Un navigateur passe en plein écran, ou en sort, un peu après le clic.
func _ready() -> void:
	get_window().size_changed.connect(func() -> void:
		if visible and page == Page.OPTIONS:
			_rebuild.call_deferred())


func open(p: Page) -> void:
	page = p
	if p == Page.MAIN or p == Page.PAUSE:
		_home = p
	color = Color(Pal.INK, 0.65)
	visible = true
	_rebuild()


## Échap : revient en arrière. Le menu de départ, lui, reste ouvert.
func back() -> void:
	if page == Page.PAUSE:
		resume_pressed.emit()
	elif page == Page.NEW:
		open(Page.HOTELS)
	elif page != Page.MAIN:
		open(_home)


func _rebuild() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	match page:
		Page.MAIN: _main()
		Page.SLOTS: _slots()
		Page.NEW: _new()
		Page.OPTIONS: _options()
		Page.PAUSE: _pause()
		Page.ACHIEVEMENTS: _achievements()
		Page.HOTELS: _hotels()


# --- Pages ------------------------------------------------------------------------

func _main() -> void:
	_title("Complet ce soir", 24)
	_note("Mène ton hôtel jusqu'à cinq étoiles.")
	var last := GameState.last_slot()
	if last >= 0:
		_button("Continue", "Continuer · %s" % GameState.slot_text(last), play_pressed.emit.bind(last))
	var free := GameState.free_slot()
	if free >= 0:
		_button("New", "Nouvelle partie", _ask_new.bind(free))
	if last >= 0 or free < 0:
		_button("Slots", "Mes parties", open.bind(Page.SLOTS))
	_achievements_button()
	_button("Options", "Options", open.bind(Page.OPTIONS))
	if not OS.has_feature("web"):
		_button("Quit", "Quitter", func() -> void: get_tree().quit())


func _slots() -> void:
	_title("Mes parties")
	for slot in GameState.slots.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_box.add_child(row)
		var l := PixelTheme.label("%d.  %s" % [slot + 1, GameState.slot_text(slot)])
		l.custom_minimum_size = Vector2(150, 0)
		row.add_child(l)
		var used := GameState.slot_used(slot)
		var play := PixelTheme.button("Jouer" if used else "Nouvelle partie", play_pressed.emit.bind(slot) if used else _ask_new.bind(slot))
		play.name = "Play%d" % slot
		play.custom_minimum_size = Vector2(74, 0)
		play.disabled = used and GameState.slot_info(slot).is_empty()
		row.add_child(play)
		var erase := PixelTheme.button("Effacer", func() -> void: pass)
		erase.name = "Erase%d" % slot
		erase.custom_minimum_size = Vector2(66, 0)
		erase.pressed.connect(_ask_erase.bind(erase, slot))
		erase.disabled = not used
		row.add_child(erase)
	_back()


func _ask_new(slot: int) -> void:
	_new_slot = slot
	open(Page.HOTELS)


## Choix de l'hôtel à thème. Ceux qui sont bloqués disent comment les ouvrir.
func _hotels() -> void:
	_title("Choisis ton hôtel")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_box.add_child(row)
	for hotel in Catalog.hotels():
		row.add_child(_hotel_card(hotel))
	_back()


func _hotel_card(hotel: HotelData) -> Control:
	var free := GameState.hotel_open(hotel)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PixelTheme.box(Pal.INK, Pal.GOLD if free else Pal.PAPER_DARK, 4, 4))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	var picture := TextureRect.new()
	# Quatre cartes de front : on ne garde que le milieu de l'image.
	var part := AtlasTexture.new()
	part.atlas = Sprites.texture(hotel.picture)
	part.region = Rect2(13, 0, 99, 62)
	picture.texture = part
	picture.modulate = Color.WHITE if free else Color(0.35, 0.35, 0.4)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(picture)
	box.add_child(PixelTheme.label(hotel.title, Pal.GOLD if free else Pal.PAPER_DARK))
	var text := PixelTheme.label(hotel.text, Pal.PAPER)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(99, 40)
	box.add_child(text)
	var best := GameState.achievements.best(hotel.id)
	var state := "Pas encore joué."
	if not free:
		state = hotel.lock_text(Catalog.hotel(hotel.needs))
	elif GameState.achievements.finished.has(hotel.id):
		state = "Terminé ! %d étoile%s." % [best, "s" if best > 1 else ""]
	elif best > 0:
		state = "Ton record : %d étoile%s." % [best, "s" if best > 1 else ""]
	var status := PixelTheme.label(state, Pal.ORANGE if not free else Pal.GREEN if best > 0 else Pal.PAPER_DARK)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(99, 20)
	box.add_child(status)
	var pick := PixelTheme.button("Choisir" if free else "Bloqué", _pick_hotel.bind(hotel))
	pick.name = "Hotel_%s" % hotel.id
	pick.disabled = not free
	box.add_child(pick)
	return card


## Le tutoriel montre l'hôtel classique : ailleurs, on connaît déjà le métier.
func _pick_hotel(hotel: HotelData) -> void:
	if hotel == Catalog.CLASSIC:
		open(Page.NEW)
	else:
		new_pressed.emit(_new_slot, false, hotel)


func _new() -> void:
	_title(Catalog.CLASSIC.title)
	_note("Le tutoriel montre chaque geste au bon moment, le premier jour.")
	_button("Guided", "Avec le tutoriel", func() -> void: new_pressed.emit(_new_slot, true, Catalog.CLASSIC))
	_button("Unguided", "Passer le tutoriel", func() -> void: new_pressed.emit(_new_slot, false, Catalog.CLASSIC))
	_back()


func _pause() -> void:
	_title("Pause")
	_button("Resume", "Reprendre", resume_pressed.emit)
	_button("Rules", "Règles du jeu", rules_pressed.emit)
	_achievements_button()
	_button("Options", "Options", open.bind(Page.OPTIONS))
	_button("Leave", "Menu principal", leave_pressed.emit)
	if GameState.save_path != "":
		_note("La partie est enregistrée toute seule.")


func _achievements_button() -> void:
	_button("Achievements", "Succès : %d / %d" % [GameState.achievements.unlocked.size(), Achievements.LIST.size()], open.bind(Page.ACHIEVEMENTS))


func _achievements() -> void:
	_title("Succès")
	# Sans partie commencée, l'hôtel affiché n'est qu'un décor.
	var counting := GameState.playing or GameState.last_slot() >= 0
	if counting:
		_note("Les compteurs sont ceux de la partie ouverte : jour %d." % GameState.sim.day)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 0)
	_box.add_child(grid)
	for entry in Achievements.LIST:
		var done := GameState.achievements.unlocked.has(entry["id"])
		var row := HBoxContainer.new()
		row.name = "Row_%s" % entry["id"]
		row.add_theme_constant_override("separation", 4)
		row.add_child(PixelTheme.icon("icon_star" if done else "icon_star_empty"))
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", -2)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := HBoxContainer.new()
		var name_label := PixelTheme.label(entry["title"], Pal.GOLD if done else Pal.PAPER)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_label)
		var count := PixelTheme.label("" if done or not counting else Achievements.progress_text(GameState.sim, entry), Pal.GOLD)
		count.name = "Count"
		head.add_child(count)
		texts.add_child(head)
		texts.add_child(PixelTheme.label(entry["text"], Pal.PAPER_DARK))
		row.add_child(texts)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(row)
	_back()


func _options() -> void:
	_title("Options")
	_option("Son", "Sound", "Oui" if sounds.enabled else "Non", sounds.toggle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_box.add_child(row)
	var l := PixelTheme.label("Volume")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for step: int in [-1, 1]:
		var b := PixelTheme.button("-" if step < 0 else "+", func() -> void:
			Settings.set_volume(Settings.volume() + step)
			sounds.play(&"coin")
			_rebuild())
		b.name = "VolumeDown" if step < 0 else "VolumeUp"
		b.custom_minimum_size = Vector2(18, 0)
		if step > 0:
			var value := PixelTheme.label("%d %%" % (Settings.volume() * 100 / float(Settings.VOLUME_MAX)))
			value.custom_minimum_size = Vector2(26, 0)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(value)
		row.add_child(b)
	_option("Plein écran", "Fullscreen", "Oui" if Settings.fullscreen() else "Non", func() -> void: Settings.set_fullscreen(not Settings.fullscreen()))
	_back()


# --- Éléments ---------------------------------------------------------------------

func _title(text: String, font_size: int = 16) -> void:
	var l := PixelTheme.label(text, Pal.GOLD, font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)


func _note(text: String) -> void:
	var l := PixelTheme.label(text, Pal.PAPER_DARK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)


func _button(id: String, text: String, action: Callable) -> void:
	var b := PixelTheme.button(text, action)
	b.name = id
	b.custom_minimum_size = Vector2(180, 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(b)


func _back() -> void:
	_button("Back", "Retour", back)


func _option(text: String, id: String, value: String, action: Callable) -> void:
	var row := HBoxContainer.new()
	_box.add_child(row)
	var l := PixelTheme.label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := PixelTheme.button(value, func() -> void:
		action.call()
		_rebuild())
	b.name = id
	b.custom_minimum_size = Vector2(70, 0)
	row.add_child(b)


## Deux clics : le second efface pour de bon.
func _ask_erase(button: Button, slot: int) -> void:
	if button.has_meta("sure"):
		GameState.erase_slot(slot)
		_rebuild()
		return
	button.set_meta("sure", true)
	button.text = "Vraiment ?"
	button.add_theme_color_override("font_color", Pal.RED)
	button.add_theme_color_override("font_hover_color", Pal.RED)
