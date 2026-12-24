class_name SaveGame
## Écrit et relit une partie en cours, à n'importe quel moment de la journée.
## Toutes les variables de la simulation sont copiées automatiquement : un
## nouveau champ est sauvegardé sans rien ajouter ici. Chaque objet reçoit un
## numéro, car chambres, clients et employés se référencent en boucle.

## À augmenter si une ancienne sauvegarde ne peut plus être relue.
const VERSION: int = 5
## Versions encore lisibles (voir decode).
const READABLE: Array[int] = [1, 2, 3, 4, 5]
## Ce qui vient du catalogue ou se reconstruit : jamais dans le fichier.
const SKIPPED: Dictionary = {
	&"HotelSim": ["rules", "guest_types", "map"],
	&"Shop": ["types", "buildable"],
	&"Incidents": ["types"],
	&"Team": ["pool"],
	&"Rating": ["levels"],
}


# --- Fichier ----------------------------------------------------------------------

static func write(path: String, sim: HotelSim) -> bool:
	# D'abord à côté : une écriture coupée n'abîme pas la sauvegarde précédente.
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_var(encode(sim))
	file.close()
	return ok and DirAccess.rename_absolute(temp, path) == OK


## Contenu du fichier, ou un dictionnaire vide s'il manque ou est illisible.
static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	# store_var écrit la taille avant les données.
	if file == null or file.get_length() < 8 or file.get_32() != file.get_length() - 4:
		return {}
	file.seek(0)
	var data: Variant = file.get_var()
	if not data is Dictionary or not data.get("version") in READABLE or not data.get("objects") is Array:
		return {}
	return data


# --- Écrire -----------------------------------------------------------------------

static func encode(sim: HotelSim) -> Dictionary:
	var rules := {}
	for field in _fields(sim.rules):
		if sim.rules.get(field) != sim.hotel.rules.get(field):
			rules[field] = sim.rules.get(field)
	var objects: Array[Dictionary] = []
	_encode_object(sim, {}, objects)
	return {
		"version": VERSION, "objects": objects, "rules": rules,
		"day": sim.day, "minute": sim.minute, "money": sim.money, "stars": sim.rating.stars,
		"hotel": sim.hotel.id,
	}


static func _fields(object: Object) -> Array[StringName]:
	var out: Array[StringName] = []
	for property: Dictionary in object.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.append(property["name"])
	return out


static func _class(object: Object) -> StringName:
	return (object.get_script() as Script).get_global_name()


static func _encode_object(object: Object, ids: Dictionary, objects: Array[Dictionary]) -> int:
	if ids.has(object):
		return ids[object]
	var id := objects.size()
	ids[object] = id
	var entry := {"class": _class(object), "fields": {}}
	objects.append(entry)
	for field in _fields(object):
		if not String(field) in SKIPPED.get(entry["class"], []):
			entry["fields"][field] = _encode(object.get(field), ids, objects)
	return id


static func _encode(value: Variant, ids: Dictionary, objects: Array[Dictionary]) -> Variant:
	if value is Array:
		return (value as Array).map(func(v: Variant) -> Variant: return _encode(v, ids, objects))
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = _encode(value[key], ids, objects)
		return out
	if value is RandomNumberGenerator:
		return {"@rng": [value.seed, value.state]}
	if value is Resource:
		return {"@file": (value as Resource).resource_path}
	if value is Object:
		return {"@object": _encode_object(value, ids, objects)}
	return value


# --- Relire -----------------------------------------------------------------------

## Reconstruit la partie, prête à reprendre.
static func decode(data: Dictionary) -> HotelSim:
	var sim := Catalog.build_sim(0, Catalog.hotel(data.get("hotel", &"classic")))
	if data["version"] == 1:
		# Les salaires de l'équipe de départ étaient dans les charges de base.
		sim.rules.daily_costs = 240
	for field: StringName in data["rules"]:
		sim.rules.set(field, data["rules"][field])
	# D'abord tous les objets, vides, puis leur contenu : l'ordre ne compte plus.
	var made: Array[Object] = []
	for entry: Dictionary in data["objects"]:
		made.append(_make(entry["class"], sim))
	for i in made.size():
		var fields: Dictionary = data["objects"][i]["fields"]
		for field: StringName in fields:
			_fill(made[i], field, _decode(fields[field], made))
	if data["version"] == 1 and sim.record("hired") > 0:
		sim.records["crew"] = 4
	if data["version"] < 3:
		# Les postes ont disparu : chacun retrouve sa spécialité.
		for who in sim.staff:
			for known: StaffData in Catalog.crew() + Catalog.candidates():
				if known.id == who.id:
					who.specialty = known.specialty
	for room in sim.rooms:
		room.origin = Room.origin_for(room.index)
	sim.map = HotelMap.new(sim.rooms)
	for wing: StringName in HotelMap.WINGS:
		if sim.shop.has(wing):
			sim.map.open_wing(wing)
	if data["version"] < 4:
		_leave_the_old_building(sim)
	if data["version"] < 5:
		for who in sim.staff.slice(1):
			who.auto = true
	sim.step_aside()
	return sim


## Avant la version 4, l'hôtel avait un étage et une seule salle de service :
## chambres et personnes reprennent place dans le nouveau plan.
static func _leave_the_old_building(sim: HotelSim) -> void:
	var upstairs := 12.5
	for g in sim.guests:
		if g.state in [Guest.State.EXPECTED, Guest.State.OUT, Guest.State.GONE]:
			continue
		if not g.moving():
			if g.pos.y > upstairs:
				g.teleport(g.room.stay_spot())
			continue
		var goal := g.path[-1]
		if goal.y > upstairs and g.room != null:
			goal = g.room.stay_spot()
		# En haut, ou sur l'ancien escalier devenu un mur.
		if g.pos.y > upstairs or sim.map.blocked(Vector2i(g.pos.round())):
			g.teleport(Vector2i(8, 6))
		g.path = sim.map.path(g.pos, goal)
	for i in sim.staff.size():
		var who := sim.staff[i]
		if not HotelMap.DESK_STAFF.has(who.home):
			who.home = [HotelMap.REST_SPOT, HotelMap.COOK_REST, HotelMap.EXTRA_REST][(i + 2) % 3]
		who.path = []
		if who.pos.y > upstairs or sim.map.blocked(Vector2i(who.pos.round())):
			who.teleport(who.home)
			# L'ordre en cours reprend depuis le début.
			who.work_left = 0.0
	if sim.cat != null:
		sim.cat.path = []


static func _make(type: StringName, sim: HotelSim) -> Object:
	match type:
		&"HotelSim": return sim
		&"Restaurant": return sim.restaurant
		&"Incidents": return sim.incidents
		&"Shop": return sim.shop
		&"Team": return sim.team
		&"Rating": return sim.rating
		&"Works": return sim.works
		&"Leisure": return sim.leisure
		&"Filth": return sim.filth
		&"Mess": return Mess.new()
		&"Kids": return sim.kids
		&"Kid": return Kid.new()
		&"Regulars": return sim.regulars
		&"Regular": return Regular.new()
		&"Requests": return sim.requests
		&"Request": return Request.new()
		&"HotelCat": return HotelCat.new()
		&"Job": return Job.new()
		&"Machine": return Machine.new()
		&"Room": return Room.new(0, null)
		&"Guest": return Guest.new(null)
		&"Staff": return Staff.new(&"", "", Vector2i.ZERO)
		&"Incident": return Incident.new(null)
		&"DiningTable": return DiningTable.new(0, Vector2i.ZERO)
	push_error("Sauvegarde : classe inconnue %s" % type)
	return null


static func _fill(object: Object, field: StringName, value: Variant) -> void:
	var current: Variant = object.get(field)
	if current is Array:
		# Garde le type du tableau. Copie : il peut être partagé avec le catalogue.
		var copy := (current as Array).duplicate()
		copy.assign(value)
		object.set(field, copy)
	elif current is RandomNumberGenerator:
		current.seed = value[0]
		current.state = value[1]
	elif field in object:
		object.set(field, value)


static func _decode(value: Variant, made: Array[Object]) -> Variant:
	if value is Array:
		return (value as Array).map(func(v: Variant) -> Variant: return _decode(v, made))
	if value is Dictionary:
		if value.has("@object"):
			return made[value["@object"]]
		if value.has("@rng"):
			return value["@rng"]
		if value.has("@file"):
			# Uniquement les données du jeu, quoi que dise le fichier.
			var path: String = value["@file"]
			return load(path) if path.begins_with("res://data/") else null
		var out := {}
		for key: Variant in value:
			out[key] = _decode(value[key], made)
		return out
	return value
