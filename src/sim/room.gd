class_name Room
extends RefCounted
## Une chambre. `guest` est le groupe qui l'occupe ou à qui elle est attribuée.

const MAX_STANDING: int = 3
## Six emplacements par étage : 101 à 106, puis 201 à 206.
const PER_FLOOR: int = 6
const LOTS: int = 12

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
## Fermée pour travaux.
var closed: bool = false
var upgrades: Array[UpgradeData] = []
## La dernière nuit a été gâchée par un voisin bruyant.
var bad_night: bool = false
## Bonus laissé par un ménage soigné, pour le prochain client.
var care: float = 0.0


func _init(p_index: int, p_type: RoomTypeData) -> void:
	index = p_index
	type = p_type
	number = number_for(p_index)
	origin = origin_for(p_index)


static func number_for(lot: int) -> int:
	@warning_ignore("integer_division")
	return 101 + 100 * (lot / PER_FLOOR) + lot % PER_FLOOR


static func origin_for(lot: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(8 + 5 * (lot % 3), (1 if lot % PER_FLOOR < 3 else 9) + HotelMap.FLOOR_ROWS * (lot / PER_FLOOR))


## 0 : rez-de-chaussée, 1 : étage.
func level() -> int:
	@warning_ignore("integer_division")
	return index / PER_FLOOR


func rect() -> Rect2i:
	return Rect2i(origin, Vector2i(4, 3))


func work_spot() -> Vector2i:
	return origin + Vector2i(1, 1)


func stay_spot() -> Vector2i:
	return origin + Vector2i(1, 2)


func door() -> Vector2i:
	return origin + Vector2i(0, 3 if index % PER_FLOOR < 3 else -1)


## Chambres mitoyennes : même rangée, juste à côté.
func shares_wall_with(other: Room) -> bool:
	@warning_ignore("integer_division")
	return index / 3 == other.index / 3 and absi(index - other.index) == 1


## Le bruit passe si aucune des deux chambres n'est isolée.
func hears(other: Room) -> bool:
	return shares_wall_with(other) and not soundproof() and not other.soundproof()


func soundproof() -> bool:
	return upgrades.any(func(u: UpgradeData) -> bool: return u.soundproof)


func has(id: StringName) -> bool:
	return upgrades.any(func(u: UpgradeData) -> bool: return u.id == id)


func standing() -> int:
	return mini(MAX_STANDING, upgrades.reduce(func(sum: int, u: UpgradeData) -> int: return sum + u.standing, type.standing))


## Supplément par nuit dû aux améliorations.
func night_fee() -> int:
	return upgrades.reduce(func(sum: int, u: UpgradeData) -> int: return sum + u.night_fee, 0)


func price() -> int:
	return type.price + night_fee()


## Inhabitable : en travaux, ou panne pas encore réparée.
func blocked() -> bool:
	return closed or incident != null and incident.data.blocks_room


func can_be_cleaned() -> bool:
	return state == State.DIRTY or needs_refresh


func furniture() -> Array[Dictionary]:
	var wardrobe := origin if index % PER_FLOOR < 3 else origin + Vector2i(0, 2)
	var items: Array[Dictionary] = [{"sprite": "wardrobe", "rect": Rect2i(wardrobe, Vector2i.ONE)}]
	var plus := "_plus" if has(&"bed") else ""
	if has(&"bath"):
		items.append({"sprite": "bath", "rect": Rect2i(origin + Vector2i(3, 2), Vector2i.ONE)})
	match type.id:
		&"single":
			items.append({"sprite": "bed_single" + plus, "rect": Rect2i(origin + Vector2i(3, 0), Vector2i(1, 2))})
		&"family":
			items.append({"sprite": "bed_single" + plus, "rect": Rect2i(origin + Vector2i(2, 0), Vector2i(1, 2))})
			items.append({"sprite": "bed_single" + plus, "rect": Rect2i(origin + Vector2i(3, 0), Vector2i(1, 2))})
		&"suite":
			items.append({"sprite": "bed_suite", "rect": Rect2i(origin + Vector2i(2, 0), Vector2i(2, 2))})
		_:
			items.append({"sprite": "bed_double" + plus, "rect": Rect2i(origin + Vector2i(2, 0), Vector2i(2, 2))})
	return items
