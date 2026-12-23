class_name Incident
extends Walker
## Une panne en cours. Seule la souris se déplace (d'où Walker).

var data: IncidentData
var room: Room = null
var worker: Staff = null


func _init(p_data: IncidentData) -> void:
	data = p_data


## Où se placer pour s'en occuper.
func spot() -> Vector2i:
	match data.target:
		IncidentData.Target.ROOM: return room.work_spot()
		IncidentData.Target.WASHER: return HotelMap.WASHER_SPOT
		IncidentData.Target.DRYER: return HotelMap.DRYER_SPOT
		IncidentData.Target.STOVE: return HotelMap.STOVE_SPOT
		IncidentData.Target.FUSE: return HotelMap.FUSE_SPOT
	return Vector2i(pos.round())


func label() -> String:
	return "%s (%d)" % [data.title, room.number] if room != null else data.title
