class_name FloorView
extends Node2D
## Sols, murs et portes : redessinés seulement quand une pièce ouvre.

const TILE: int = 16

var _open: Array[StringName] = []


func _process(_delta: float) -> void:
	var now: Array[StringName] = []
	for id: StringName in HotelMap.WINGS:
		if GameState.sim != null and GameState.sim.shop.has(id):
			now.append(id)
	if now != _open:
		_open = now
		queue_redraw()


func _draw() -> void:
	for y in HotelMap.SIZE.y:
		for x in HotelMap.SIZE.x:
			var at := Vector2(x, y) * TILE
			for sprite_name in _sprites_for(Vector2i(x, y)):
				draw_texture(Sprites.texture(sprite_name), at)


func _sprites_for(cell: Vector2i) -> Array[String]:
	match HotelMap.tile_with(cell, _open):
		".": return ["floor_lobby"]
		"r": return ["floor_restaurant"]
		"_": return ["floor_corridor"]
		",": return ["floor_room"]
		":": return ["floor_service"]
		"b": return ["floor_bar"]
		"g": return ["floor_games"]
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
