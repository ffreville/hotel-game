class_name FloorView
extends Node2D
## Sols, murs et portes : dessinés une seule fois.

const TILE: int = 16


func _draw() -> void:
	for y in HotelMap.SIZE.y:
		for x in HotelMap.SIZE.x:
			var at := Vector2(x, y) * TILE
			for sprite_name in _sprites_for(Vector2i(x, y)):
				draw_texture(Sprites.texture(sprite_name), at)
	draw_texture(Sprites.texture("rug"), Vector2(1.5, 8) * TILE)


func _sprites_for(cell: Vector2i) -> Array[String]:
	match HotelMap.tile(cell):
		".": return ["floor_lobby"]
		"_": return ["floor_corridor"]
		",": return ["floor_room"]
		":": return ["floor_service"]
		"-": return ["floor_room", "door_room"]
		"+": return ["door_service"]
		"=": return ["entrance"]
	# Un mur montre sa face quand la case du dessous est ouverte.
	if cell.y + 1 >= HotelMap.SIZE.y or HotelMap.tile(cell + Vector2i.DOWN) == "#":
		return ["wall_top"]
	return ["wall_face_service" if cell.x > 22 else "wall_face"]
