class_name HotelMap
extends RefCounted
## Plan de l'hôtel et recherche de chemin. Tout est sur un seul niveau.
## # mur   . hall   r restaurant   _ couloir   , chambre   : service
## ^ jardin   - porte de chambre   ~ porte de service   = entrée

const SIZE: Vector2i = Vector2i(52, 19)
const PLAN: Array[String] = [
	"#############################################^^^^^^^",
	"#......#,,,,#,,,,#,,,,#::::::#,,,,#,,,,#,,,,#^^^^^^^",
	"#......#,,,,#,,,,#,,,,#::::::#,,,,#,,,,#,,,,#^^^^^^^",
	"#......#,,,,#,,,,#,,,,#::::::#,,,,#,,,,#,,,,#^^^^^^^",
	"#......#-####-####-######~####-####-####-####^^^^^^^",
	"#.......____________________________________#^^^^^^^",
	"=.......____________________________________#^^^^^^^",
	"#.......____________________________________#^^^^^^^",
	"#rrrrrr#-####-####-######~####-####-####-####^^^^^^^",
	"#rrrrrr#,,,,#,,,,#,,,,#::::::#,,,,#,,,,#,,,,#^^^^^^^",
	"#rrrrrr#,,,,#,,,,#,,,,#::::::#,,,,#,,,,#,,,,#^^^^^^^",
	"#rrrrrr#,,,,#,,,,#,,,,#::::::#,,,,#,,,,#,,,,#^^^^^^^",
	"#############################################^^^^^^^",
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
]

const ENTRANCE: Vector2i = Vector2i(0, 6)
## Deux places derrière le comptoir, une par employé.
const DESK_STAFF: Array[Vector2i] = [Vector2i(4, 2), Vector2i(5, 2)]
const DESK_GUEST: Vector2i = Vector2i(4, 4)
const SHELF_SPOT: Vector2i = Vector2i(23, 2)
const WASHER_SPOT: Vector2i = Vector2i(26, 2)
const DRYER_SPOT: Vector2i = Vector2i(28, 2)
const BIN_SPOT: Vector2i = Vector2i(25, 2)
const TRASH_SPOT: Vector2i = Vector2i(27, 10)
const REST_SPOT: Vector2i = Vector2i(24, 3)
const LOBBY_SPOTS: Array[Vector2i] = [
	Vector2i(2, 7), Vector2i(4, 7), Vector2i(6, 7), Vector2i(2, 5),
	Vector2i(6, 5), Vector2i(7, 6), Vector2i(4, 6), Vector2i(2, 3),
]
const TOOLS_SPOT: Vector2i = Vector2i(28, 10)
const FUSE_SPOT: Vector2i = Vector2i(25, 2)
const TABLES: Array[Vector2i] = [Vector2i(1, 9), Vector2i(4, 9), Vector2i(1, 11), Vector2i(4, 11)]
const STOVE_SPOT: Vector2i = Vector2i(24, 10)
const PASS_SPOT: Vector2i = Vector2i(25, 10)
const COOK_REST: Vector2i = Vector2i(24, 9)
const EXTRA_REST: Vector2i = Vector2i(27, 3)
const COFFEE_SPOT: Vector2i = Vector2i(26, 10)

## Meubles hors chambres : sprite, case, taille en cases.
const FURNITURE: Array[Dictionary] = [
	{"sprite": "desk", "rect": Rect2i(3, 3, 3, 1)},
	{"sprite": "plant", "rect": Rect2i(1, 1, 1, 1)},
	{"sprite": "plant", "rect": Rect2i(6, 1, 1, 1)},
	{"sprite": "shelf", "rect": Rect2i(23, 1, 2, 1)},
	{"sprite": "washer", "rect": Rect2i(26, 1, 1, 1)},
	{"sprite": "dryer", "rect": Rect2i(28, 1, 1, 1)},
	{"sprite": "fuse_box", "rect": Rect2i(25, 0, 1, 1)},
	{"sprite": "bin", "rect": Rect2i(25, 1, 1, 1)},
	{"sprite": "trash", "rect": Rect2i(27, 11, 1, 1)},
	{"sprite": "fridge", "rect": Rect2i(23, 11, 1, 1)},
	{"sprite": "stove", "rect": Rect2i(24, 11, 1, 1)},
	{"sprite": "counter", "rect": Rect2i(25, 11, 1, 1)},
	{"sprite": "coffee", "rect": Rect2i(26, 11, 1, 1)},
]

## Places gardées aux objets de la boutique, vides ou non : l'aquarium, la radio.
const AQUARIUM: Vector2i = Vector2i(1, 3)
const RADIO: Vector2i = Vector2i(1, 8)

## Bassin, dans la pièce &"pool", et place pour traiter l'eau.
const POOL_WATER: Rect2i = Rect2i(10, 14, 9, 3)
const POOL_SPOT: Vector2i = Vector2i(20, 13)

## Pièces à construire dans le jardin. `rows` remplace le plan à partir de `at`
## quand la pièce ouvre ; une espace n'y change rien.
## p bord de piscine   w eau
## b bar   g salle de jeux   d porte du bar   D porte au bout du couloir
const WINGS: Dictionary = {
	&"pool": {
		"at": Vector2i(6, 12), "inside": Rect2i(8, 13, 14, 5), "sign": Vector2i(8, 12),
		"rows": [
			"dp###############",
			" ppppppppppppppp#",
			" #ppwwwwwwwwwppp#",
			" #ppwwwwwwwwwppp#",
			" #ppwwwwwwwwwppp#",
			" #pppppppppppppp#",
			" ################",
		],
		"furniture": [
			{"sprite": "pool_pump", "rect": Rect2i(21, 13, 1, 1)},
			{"sprite": "deck_chair", "rect": Rect2i(8, 15, 1, 1)},
			{"sprite": "deck_chair", "rect": Rect2i(8, 17, 1, 1)},
			{"sprite": "parasol", "rect": Rect2i(20, 15, 1, 1)},
			{"sprite": "deck_chair", "rect": Rect2i(21, 15, 1, 1)},
			{"sprite": "deck_chair", "rect": Rect2i(21, 17, 1, 1)},
		],
	},
	&"bar": {
		"at": Vector2i(0, 12), "inside": Rect2i(1, 13, 6, 5), "sign": Vector2i(5, 12),
		"rows": [
			"######d#",
			"#bbbbbb#",
			"#bbbbbb#",
			"#bbbbbb#",
			"#bbbbbb#",
			"#bbbbbb#",
			"########",
		],
		"furniture": [
			{"sprite": "bar_counter", "rect": Rect2i(1, 14, 4, 1)},
			{"sprite": "bar_table", "rect": Rect2i(1, 17, 1, 1)},
			{"sprite": "bar_table", "rect": Rect2i(5, 17, 1, 1)},
			{"sprite": "plant", "rect": Rect2i(6, 17, 1, 1)},
		],
	},
	&"games": {
		"at": Vector2i(44, 2), "inside": Rect2i(45, 3, 6, 7), "sign": Vector2i(44, 5),
		"rows": [
			"########",
			"#gggggg#",
			"#gggggg#",
			"#gggggg#",
			"Dgggggg#",
			"#gggggg#",
			"#gggggg#",
			"#gggggg#",
			"########",
		],
		"furniture": [
			{"sprite": "arcade", "rect": Rect2i(45, 3, 1, 1)},
			{"sprite": "arcade", "rect": Rect2i(47, 3, 1, 1)},
			{"sprite": "arcade", "rect": Rect2i(49, 3, 1, 1)},
			{"sprite": "table_football", "rect": Rect2i(46, 8, 2, 1)},
		],
	},
}

## Zones cliquables du service et de l'accueil.
const CLICK_ZONES: Dictionary = {
	&"desk": Rect2i(3, 2, 3, 2),
	&"shelf": Rect2i(23, 0, 2, 2),
	&"fuse": Rect2i(25, 0, 1, 1),
	&"tools": Rect2i(28, 11, 1, 1),
	&"stove": Rect2i(24, 11, 1, 1),
	&"pass": Rect2i(25, 11, 1, 1),
	&"coffee": Rect2i(26, 11, 1, 1),
	&"bin": Rect2i(25, 1, 1, 1),
	&"trash": Rect2i(27, 11, 1, 1),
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
			if tile(Vector2i(x, y)) in ["#", "^"]:
				_astar.set_point_solid(Vector2i(x, y))
	for item in FURNITURE:
		_astar.fill_solid_region(item["rect"])
	_astar.set_point_solid(TOOLS_SPOT + Vector2i.DOWN)
	_astar.set_point_solid(AQUARIUM)
	_astar.set_point_solid(RADIO)
	for cell in TABLES:
		_astar.set_point_solid(cell)
	for room in rooms:
		add_room(room)


func open_wing(id: StringName) -> void:
	var at: Vector2i = WINGS[id]["at"]
	var rows: Array = WINGS[id]["rows"]
	for y in rows.size():
		for x in String(rows[y]).length():
			if rows[y][x] not in ["#", " "]:
				_astar.set_point_solid(at + Vector2i(x, y), false)
	for item: Dictionary in WINGS[id]["furniture"]:
		_astar.fill_solid_region(item["rect"])
	if id == &"pool":
		# On fait le tour du bassin, sauf pour s'y baigner.
		_astar.fill_weight_scale_region(POOL_WATER, 9.0)


## Pièce à cet endroit, construite ou non, ou "".
static func wing_at(cell: Vector2i) -> StringName:
	for id: StringName in WINGS:
		if (WINGS[id]["inside"] as Rect2i).has_point(cell):
			return id
	return &""


func add_room(room: Room) -> void:
	for item in room.furniture():
		_astar.fill_solid_region(item["rect"])


## Case du plan une fois ces pièces ouvertes.
static func tile_with(cell: Vector2i, open: Array[StringName]) -> String:
	for id in open:
		var local: Vector2i = cell - (WINGS[id]["at"] as Vector2i)
		var rows: Array = WINGS[id]["rows"]
		if local.y >= 0 and local.y < rows.size() and local.x >= 0 and local.x < String(rows[local.y]).length() and rows[local.y][local.x] != " ":
			return rows[local.y][local.x]
	return tile(cell)


func blocked(cell: Vector2i) -> bool:
	return _astar.is_point_solid(cell)


static func tile(cell: Vector2i) -> String:
	if not Rect2i(Vector2i.ZERO, SIZE).has_point(cell):
		return "#"
	return PLAN[cell.y][cell.x]


## Cases à parcourir, sans la case de départ. Vide si on y est déjà.
func path(from: Vector2, to: Vector2i) -> Array[Vector2i]:
	var start := Vector2i(from.round())
	# Un objet vient d'être posé là où il se tenait : il doit pouvoir en sortir.
	var stuck := _astar.is_in_boundsv(start) and _astar.is_point_solid(start)
	if stuck:
		_astar.set_point_solid(start, false)
	var cells := _astar.get_id_path(start, to)
	if stuck:
		_astar.set_point_solid(start)
	if not cells.is_empty() and Vector2(cells[0]).is_equal_approx(from):
		cells.remove_at(0)
	return cells


func reachable(from: Vector2i, to: Vector2i) -> bool:
	return from == to or not path(from, to).is_empty()
