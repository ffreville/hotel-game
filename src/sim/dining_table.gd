class_name DiningTable
extends RefCounted
## Une table du restaurant. Le groupe s'installe à droite de la table.

var index: int
var cell: Vector2i
var guest: Guest = null
## À débarrasser avant d'y asseoir quelqu'un d'autre.
var dirty: bool = false


func _init(p_index: int, p_cell: Vector2i) -> void:
	index = p_index
	cell = p_cell


func seat() -> Vector2i:
	return cell + Vector2i(1, 0)


func serve_spot() -> Vector2i:
	return cell + Vector2i(2, 0)


func available() -> bool:
	return guest == null and not dirty
