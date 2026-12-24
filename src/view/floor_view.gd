class_name FloorView
extends Node2D
## Sols, murs et portes : redessinés seulement quand une pièce ouvre.

const TILE: int = 16

## Sols et murs qui changent d'un hôtel à l'autre.
const THEMED: Array[String] = ["floor_lobby", "floor_corridor", "floor_restaurant", "wall_face"]

var _open: Array[StringName] = []
var _theme: String = ""


func _process(_delta: float) -> void:
	var now: Array[StringName] = []
	for id: StringName in HotelMap.WINGS:
		if GameState.sim != null and GameState.sim.shop.has(id):
			now.append(id)
	var theme := GameState.sim.hotel.theme if GameState.sim != null else ""
	if now != _open or theme != _theme:
		_open = now
		_theme = theme
		queue_redraw()


func _draw() -> void:
	for y in HotelMap.SIZE.y:
		for x in HotelMap.SIZE.x:
			var at := Vector2(x, y) * TILE
			for sprite_name in _sprites_for(Vector2i(x, y)):
				draw_texture(Sprites.texture(sprite_name + _theme if sprite_name in THEMED else sprite_name), at)


func _sprites_for(cell: Vector2i) -> Array[String]:
	match HotelMap.tile_with(cell, _open):
		".": return ["floor_lobby"]
		"r": return ["floor_restaurant"]
		"_": return ["floor_corridor"]
		",": return ["floor_room"]
		":": return ["floor_service"]
		"b": return ["floor_bar"]
		"g": return ["floor_games"]
		"p", "w": return ["floor_pool"]
		"-": return ["floor_room", "door_room"]
		"~": return ["floor_service", "door_room"]
		"d": return ["floor_bar", "door_room"]
		"D": return ["floor_corridor", "door_side"]
		"^": return ["garden"]
		"=": return ["entrance"]
	# Un mur montre sa face quand la case du dessous est ouverte.
	var below := HotelMap.tile_with(cell + Vector2i.DOWN, _open)
	if below in ["#", "^"]:
		return ["wall_top"]
	if below == "g":
		return ["wall_face_games"]
	return ["wall_face_service" if below == ":" else "wall_face"]
