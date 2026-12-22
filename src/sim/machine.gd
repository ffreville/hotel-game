class_name Machine
extends RefCounted
## Lave-linge ou sèche-linge.

var load_count: int = 0
var minutes_left: float = 0.0
var duration: float = 1.0


func start(count: int, minutes: float) -> void:
	load_count = count
	minutes_left = minutes
	duration = minutes


func tick(dt: float) -> bool:
	if minutes_left <= 0.0:
		return false
	minutes_left = maxf(0.0, minutes_left - dt)
	return minutes_left == 0.0


func empty() -> bool:
	return load_count == 0


func running() -> bool:
	return minutes_left > 0.0


func done() -> bool:
	return load_count > 0 and not running()
