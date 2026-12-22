class_name Walker
extends RefCounted
## Ce qui se déplace case par case : employés et clients.

var pos: Vector2 = Vector2.ZERO
var path: Array[Vector2i] = []
var facing: Vector2 = Vector2.DOWN


func moving() -> bool:
	return not path.is_empty()


func teleport(cell: Vector2i) -> void:
	pos = Vector2(cell)
	path = []


## Avance d'au plus `tiles` cases sur le chemin.
func advance(tiles: float) -> void:
	while tiles > 0.0 and not path.is_empty():
		var target := Vector2(path[0])
		var gap := target - pos
		if gap.length() > 0.0:
			facing = gap.normalized()
		if gap.length() <= tiles:
			tiles -= gap.length()
			pos = target
			path.remove_at(0)
		else:
			pos += gap.normalized() * tiles
			tiles = 0.0
