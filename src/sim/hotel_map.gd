class_name HotelMap
extends RefCounted
## Plan fixe du prototype (30 × 13 cases) et recherche de chemin.
## # mur   . hall   r restaurant   _ couloir   , chambre   : service
## - porte de chambre   + porte de service   = entrée

const SIZE: Vector2i = Vector2i(30, 13)
const PLAN: Array[String] = [
	"##############################",
	"#......#,,,,#,,,,#,,,,#::::::#",
	"#......#,,,,#,,,,#,,,,#::::::#",
	"#......#,,,,#,,,,#,,,,#::::::#",
	"#......#-####-####-####::::::#",
	"#.......______________#::::::#",
	"=.......______________+::::::#",
	"#.......______________#::::::#",
	"#rrrrrr#-####-####-####::::::#",
	"#rrrrrr#,,,,#,,,,#,,,,#::::::#",
	"#rrrrrr#,,,,#,,,,#,,,,#::::::#",
	"#rrrrrr#,,,,#,,,,#,,,,#::::::#",
	"##############################",
]

const ENTRANCE: Vector2i = Vector2i(0, 6)
## Deux places derrière le comptoir, une par employé.
const DESK_STAFF: Array[Vector2i] = [Vector2i(4, 2), Vector2i(5, 2)]
const DESK_GUEST: Vector2i = Vector2i(4, 4)
const SHELF_SPOT: Vector2i = Vector2i(23, 2)
const WASHER_SPOT: Vector2i = Vector2i(26, 2)
const DRYER_SPOT: Vector2i = Vector2i(28, 2)
const BIN_SPOT: Vector2i = Vector2i(27, 10)
const REST_SPOT: Vector2i = Vector2i(25, 7)
const LOBBY_SPOTS: Array[Vector2i] = [
	Vector2i(2, 7), Vector2i(4, 7), Vector2i(6, 7), Vector2i(2, 5),
	Vector2i(6, 5), Vector2i(7, 6), Vector2i(4, 6), Vector2i(2, 3),
]
const TOOLS_SPOT: Vector2i = Vector2i(28, 10)
const FUSE_SPOT: Vector2i = Vector2i(25, 1)
const TABLES: Array[Vector2i] = [Vector2i(1, 9), Vector2i(4, 9), Vector2i(1, 11), Vector2i(4, 11)]
const STOVE_SPOT: Vector2i = Vector2i(24, 10)
const PASS_SPOT: Vector2i = Vector2i(25, 10)
const COOK_REST: Vector2i = Vector2i(24, 9)

## Meubles hors chambres : sprite, case, taille en cases.
const FURNITURE: Array[Dictionary] = [
	{"sprite": "desk", "rect": Rect2i(3, 3, 3, 1)},
	{"sprite": "plant", "rect": Rect2i(1, 1, 1, 1)},
	{"sprite": "plant", "rect": Rect2i(6, 1, 1, 1)},
	{"sprite": "shelf", "rect": Rect2i(23, 1, 2, 1)},
	{"sprite": "washer", "rect": Rect2i(26, 1, 1, 1)},
	{"sprite": "dryer", "rect": Rect2i(28, 1, 1, 1)},
	{"sprite": "fuse_box", "rect": Rect2i(25, 0, 1, 1)},
	{"sprite": "bin", "rect": Rect2i(27, 11, 1, 1)},
	{"sprite": "fridge", "rect": Rect2i(23, 11, 1, 1)},
	{"sprite": "stove", "rect": Rect2i(24, 11, 1, 1)},
	{"sprite": "counter", "rect": Rect2i(25, 11, 1, 1)},
]

## Zones cliquables du service et de l'accueil.
const CLICK_ZONES: Dictionary = {
	&"desk": Rect2i(3, 2, 3, 2),
	&"shelf": Rect2i(23, 0, 2, 2),
	&"fuse": Rect2i(25, 0, 1, 1),
	&"tools": Rect2i(28, 11, 1, 1),
	&"stove": Rect2i(24, 11, 1, 1),
	&"pass": Rect2i(25, 11, 1, 1),
	&"bin": Rect2i(27, 11, 1, 1),
	&"washer": Rect2i(26, 0, 1, 2),
	&"dryer": Rect2i(28, 0, 1, 2),
}

var _astar: AStarGrid2D = AStarGrid2D.new()


func _init(rooms: Array[Room]) -> void:
	_astar.region = Rect2i(Vector2i.ZERO, SIZE)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	_astar.update()
	for y in SIZE.y:
		for x in SIZE.x:
			if tile(Vector2i(x, y)) == "#":
				_astar.set_point_solid(Vector2i(x, y))
	for item in FURNITURE:
		_astar.fill_solid_region(item["rect"])
	_astar.set_point_solid(TOOLS_SPOT + Vector2i.DOWN)
	for cell in TABLES:
		_astar.set_point_solid(cell)
	for room in rooms:
		for item in room.furniture():
			_astar.fill_solid_region(item["rect"])


static func tile(cell: Vector2i) -> String:
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(cell):
		return "#"
	return PLAN[cell.y][cell.x]


## Cases à parcourir, sans la case de départ. Vide si on y est déjà.
func path(from: Vector2, to: Vector2i) -> Array[Vector2i]:
	var cells := _astar.get_id_path(Vector2i(from.round()), to)
	if not cells.is_empty() and Vector2(cells[0]).is_equal_approx(from):
		cells.remove_at(0)
	return cells


func reachable(from: Vector2i, to: Vector2i) -> bool:
	return not _astar.get_id_path(from, to).is_empty()
