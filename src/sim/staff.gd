class_name Staff
extends Walker
## Un employé et sa file d'ordres. Sans ordre, il retourne à son poste.

enum Task { CLEAN, WASHER, DRYER, DESK }

const QUEUE_MAX: int = 6

var id: StringName
var name: String
var home: Vector2i
## File : {"task": Task, "room": Room ou null}. La première entrée est en cours.
var queue: Array[Dictionary] = []
var clean_linen: int = 0
var dirty_linen: int = 0
## Travail sur place en cours.
var work_left: float = 0.0
var work_total: float = 0.0
var status: String = ""


func _init(p_id: StringName, p_name: String, p_home: Vector2i) -> void:
	id = p_id
	name = p_name
	home = p_home
	teleport(p_home)


func at(cell: Vector2i) -> bool:
	return path.is_empty() and pos.is_equal_approx(Vector2(cell))


func at_desk() -> bool:
	return at(HotelMap.DESK_STAFF)


func has_order(task: Task, room: Room = null) -> bool:
	for order in queue:
		if order["task"] == task and order["room"] == room:
			return true
	return false
