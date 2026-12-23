class_name Walker
extends RefCounted
## Ce qui se déplace case par case : employés et clients.

var pos: Vector2 = Vector2.ZERO
var path: Array[Vector2i] = []
## Temps de montée ou de descente, en cases de marche.
const STAIRS_TILES: float = 4.0

var facing: Vector2 = Vector2.DOWN
var _climbed: float = 0.0


func moving() -> bool:
	return not path.is_empty()


func teleport(cell: Vector2i) -> void:
	pos = Vector2(cell)
	path = []
	_climbed = 0.0


## Avance d'au plus `tiles` cases sur le chemin.
func advance(tiles: float) -> void:
	while tiles > 0.0 and not path.is_empty():
		var target := Vector2(path[0])
		var gap := target - pos
		# Les deux bouts d'un escalier : on change d'étage après un délai.
		if HotelMap.floor_of(target) != HotelMap.floor_of(pos):
			_climbed += tiles
			if _climbed < STAIRS_TILES:
				return
			tiles = _climbed - STAIRS_TILES
			_climbed = 0.0
			pos = target
			path.remove_at(0)
			continue
		if gap.length() > 0.0:
			facing = gap.normalized()
		if gap.length() <= tiles:
			tiles -= gap.length()
			pos = target
			path.remove_at(0)
		else:
			pos += gap.normalized() * tiles
			tiles = 0.0
