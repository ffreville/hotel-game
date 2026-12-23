class_name Room
extends RefCounted
## Une chambre. `guest` est le groupe qui l'occupe ou à qui elle est attribuée.

enum State { READY, OCCUPIED, DIRTY }

var index: int
var number: int
var type: RoomTypeData
## Coin haut gauche de l'intérieur (4 × 3 cases).
var origin: Vector2i
var state: State = State.READY
var guest: Guest = null
## Client en séjour sorti pour la journée : la chambre peut être rafraîchie.
var needs_refresh: bool = false
## Employé en train d'y travailler, et avancement de 0 à 1.
var worker: Staff = null
var progress: float = 0.0
var incident: Incident = null


func _init(p_index: int, p_type: RoomTypeData) -> void:
	index = p_index
	type = p_type
	number = 101 + p_index
	@warning_ignore("integer_division")
	origin = Vector2i(8 + 5 * (p_index % 3), 1 if p_index < 3 else 9)


func rect() -> Rect2i:
	return Rect2i(origin, Vector2i(4, 3))


func work_spot() -> Vector2i:
	return origin + Vector2i(1, 1)


func stay_spot() -> Vector2i:
	return origin + Vector2i(1, 2)


func door() -> Vector2i:
	return Vector2i(origin.x, 4 if index < 3 else 8)


## Chambres mitoyennes : même rangée, juste à côté.
func shares_wall_with(other: Room) -> bool:
	@warning_ignore("integer_division")
	return index / 3 == other.index / 3 and absi(index - other.index) == 1


## Inhabitable tant que la panne n'est pas réparée.
func blocked() -> bool:
	return incident != null and incident.data.blocks_room


func can_be_cleaned() -> bool:
	return state == State.DIRTY or needs_refresh


func furniture() -> Array[Dictionary]:
	var wardrobe := origin if index < 3 else origin + Vector2i(0, 2)
	var items: Array[Dictionary] = [{"sprite": "wardrobe", "rect": Rect2i(wardrobe, Vector2i.ONE)}]
	match type.id:
		&"single":
			items.append({"sprite": "bed_single", "rect": Rect2i(origin + Vector2i(3, 0), Vector2i(1, 2))})
		&"family":
			items.append({"sprite": "bed_single", "rect": Rect2i(origin + Vector2i(2, 0), Vector2i(1, 2))})
			items.append({"sprite": "bed_single", "rect": Rect2i(origin + Vector2i(3, 0), Vector2i(1, 2))})
		&"suite":
			items.append({"sprite": "bed_suite", "rect": Rect2i(origin + Vector2i(2, 0), Vector2i(2, 2))})
		_:
			items.append({"sprite": "bed_double", "rect": Rect2i(origin + Vector2i(2, 0), Vector2i(2, 2))})
	return items
