class_name AchievementToast
extends PanelContainer
## Annonce les succès un par un, sans gêner les clics. Attend qu'aucun panneau
## ne soit ouvert, pour ne pas en cacher les boutons.

const SECONDS: float = 4.0
## Au-delà, une seule annonce les résume (partie commencée avant les succès).
const MANY: int = 3

## Un panneau est ouvert.
var hold: bool = false
var _label: Label
var _waiting: Array[String] = []
var _left: float = 0.0


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", PixelTheme.box(Pal.INK, Pal.GOLD, 5, 2))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	row.add_child(PixelTheme.icon("icon_star"))
	_label = PixelTheme.label("", Pal.GOLD)
	row.add_child(_label)


func announce(entries: Array[Dictionary]) -> void:
	if entries.size() > MANY:
		_waiting.append("%d succès débloqués ! À voir dans le menu." % entries.size())
		return
	for entry in entries:
		_waiting.append("Succès : %s" % entry["title"])


func announce_hotel(hotel: HotelData) -> void:
	_waiting.append("Nouvel hôtel : %s ! Menu, Nouvelle partie." % hotel.title)


func _process(delta: float) -> void:
	if hold:
		visible = false
		return
	visible = _left > 0.0
	_left -= delta
	if _left > 0.0:
		return
	visible = not _waiting.is_empty()
	if visible:
		_left = SECONDS
		_label.text = _waiting.pop_front()
		size = Vector2.ZERO
		var wanted := get_combined_minimum_size()
		position = Vector2(roundf((get_viewport_rect().size.x - wanted.x) / 2.0), Hud.BOTTOM_Y - wanted.y - 1.0)
