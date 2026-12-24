class_name HotelView
extends Node2D
## Dessine tout ce qui vit dans l'hôtel : meubles, gens, états des chambres.
## Lit la simulation à chaque image et ne la modifie jamais.

const TILE: int = 16
## Salle du restaurant.
const DINING: Rect2i = Rect2i(1, 8, 6, 4)
const WING_ICONS: Dictionary = {&"bar": "icon_drink", &"games": "icon_games", &"pool": "icon_pool"}
const WALK_FPS: float = 8.0
const SOLO_OFFSETS: Array[Vector2] = [Vector2.ZERO]
const PARTY_OFFSETS: Array[Vector2] = [Vector2(-5, 0), Vector2(6, -2), Vector2(1, 4)]

var selected_staff: Staff
var selected_guest: Guest
var hovered_room: Room

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var sim := GameState.sim
	if sim == null:
		return
	for lot in Room.LOTS:
		if sim.room_at(lot) == null:
			_draw_lot(lot, sim.hotel.ruined())
	for id: StringName in HotelMap.WINGS:
		if sim.shop.offers(id) and not sim.shop.has(id):
			_draw_free_ground(id)
	for room in sim.rooms:
		_draw_room_floor(room)
	_draw_flat_decor(sim)
	for mess in sim.filth.active:
		draw_texture(Sprites.texture(Mess.SPRITES[mess.kind]), Vector2(mess.cell * TILE))

	# Tout ce qui a une hauteur, trié du fond vers l'avant.
	var items: Array[Dictionary] = []
	for item in HotelMap.FURNITURE:
		items.append(_furniture_item(_upgraded(sim, item), 0))
	for room in sim.rooms:
		var messy := 1 if room.state == Room.State.DIRTY or room.needs_refresh else 0
		for item in room.furniture():
			items.append(_furniture_item(item, messy))
	for id: StringName in HotelMap.WINGS:
		if sim.shop.has(id):
			for item: Dictionary in HotelMap.WINGS[id]["furniture"]:
				items.append(_furniture_item(item, 0 if GameState.paused or item["sprite"] != "arcade" else int(_time * 2.0 + item["rect"].position.x * 0.5) % 2))
	for table in sim.restaurant.tables:
		items.append(_furniture_item({"sprite": "dining_table", "rect": Rect2i(table.cell, Vector2i.ONE)}, 1 if table.dirty else 0))
	for s in sim.staff:
		if s.absent:
			continue
		items.append({"y": s.pos.y * TILE + 16.0, "draw": _draw_staff.bind(s)})
	if sim.shop.has(&"aquarium"):
		items.append(_furniture_item({"sprite": "aquarium", "rect": Rect2i(HotelMap.AQUARIUM, Vector2i.ONE)}, 0 if GameState.paused else int(_time * 1.5) % 2))
	if sim.shop.has(&"radio"):
		items.append(_furniture_item({"sprite": "radio", "rect": Rect2i(HotelMap.RADIO, Vector2i.ONE)}, 0))
	if sim.shop.has(&"tip_jar"):
		# Posé sur le comptoir, juste devant lui dans l'ordre du dessin.
		items.append({"y": 4.0 * TILE + 0.5, "draw": draw_texture.bind(Sprites.texture("tip_jar"), Vector2(49, 37))})
	if sim.tools_available():
		items.append(_furniture_item({"sprite": "toolbox", "rect": Rect2i(28, 11, 1, 1)}, 0))
	for incident in sim.incidents.active:
		if incident.data.target == IncidentData.Target.LOBBY:
			items.append({"y": incident.pos.y * TILE + 14.0, "draw": _draw_mouse.bind(incident)})
	for kid in sim.kids.active:
		items.append({"y": kid.pos.y * TILE + 15.0, "draw": _draw_person.bind("family_2", (kid.pos * TILE + Vector2(8, 15)).round(), kid, kid.state == Kid.State.BUSY)})
	if sim.cat != null:
		items.append({"y": sim.cat.pos.y * TILE + 14.0, "draw": _draw_cat.bind(sim.cat)})
	for g in sim.guests:
		if g.state != Guest.State.EXPECTED and g.state != Guest.State.OUT and g.state != Guest.State.GONE:
			items.append({"y": g.pos.y * TILE + 15.0, "draw": _draw_guest.bind(g)})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["y"] < b["y"])
	for item in items:
		(item["draw"] as Callable).call()

	_draw_neglect(sim)
	_draw_linen(sim)
	_draw_plates(sim)
	if sim.leisure.coins > 0:
		_draw_pop(Vector2(48 * TILE, 7 * TILE - 2 - (2 if sim.leisure.full(sim) and int(_time * 3.0) % 2 == 0 and not GameState.paused else 0)), "icon_coin")
	_draw_night(sim)
	for room in sim.rooms:
		_draw_room_signs(sim, room)
	_draw_works(sim)
	_draw_incidents(sim)
	for g in sim.guests:
		_draw_guest_bubble(g)
	for kid in sim.kids.active:
		_draw_kid_bubble(sim, kid)
	for r in sim.requests.active:
		_draw_request(sim, r)
	if sim.cat != null and not sim.cat.fed:
		_draw_pop((sim.cat.pos * TILE + Vector2(8, 3)).round(), "icon_bowl")


## Rouge : la bêtise approche.
func _draw_kid_bubble(sim: HotelSim, kid: Kid) -> void:
	if not kid.stoppable():
		return
	var top := (kid.pos * TILE + Vector2(8, -5)).round()
	_draw_bar(top + Vector2(-8, 0), 16, 1.0 - kid.left / sim.rules.kid_minutes, Pal.RED)
	_draw_pop(top + Vector2(0, -1 - (2 if int(_time * 4.0) % 2 == 0 and not GameState.paused else 0)), "icon_kid")


## L'eau verdit à mesure qu'elle se salit. À 100 : fermée, pleine de mousse.
func _draw_pool(sim: HotelSim) -> void:
	var r := Rect2(Vector2(HotelMap.POOL_WATER.position * TILE), Vector2(HotelMap.POOL_WATER.size * TILE))
	var dirt := sim.leisure.pool_dirt / 100.0
	draw_rect(r.grow(2.0), Pal.PAPER)
	draw_rect(r, Color("6fb8d9").lerp(Color("7f9a4a"), dirt))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), Color("3f7f9f").lerp(Color("56692f"), dirt))
	var drift := 0.0 if GameState.paused else roundf(sin(_time * 1.5) * 2.0)
	for i in 14:
		draw_rect(Rect2(r.position + Vector2(6 + (i * 41) % 130 + drift, 7 + (i * 17) % 38), Vector2(6, 1)), Color(Pal.PAPER, 0.6 - 0.4 * dirt))
	if dirt >= 1.0:
		for i in 24:
			draw_circle(r.position + Vector2(5 + (i * 37) % 134, 5 + (i * 23) % 38), 3.0 + i % 3, Color(Pal.PAPER, 0.9))


## Dégât d'une bêtise : terre et tessons, ou gribouillis au mur.
func _draw_damage(incident: Incident) -> void:
	var at := (incident.pos * TILE).round()
	draw_texture(Sprites.texture("damage_%s" % incident.data.id), at - Vector2(0, 0 if incident.data.id == &"broken" else TILE))


# --- Meubles ----------------------------------------------------------------------

## Objets sans épaisseur : au sol et au mur.
func _draw_flat_decor(sim: HotelSim) -> void:
	if sim.shop.has(&"pool"):
		_draw_pool(sim)
	for incident in sim.incidents.active:
		if incident.data.target == IncidentData.Target.PLACE:
			_draw_damage(incident)
	if sim.shop.has(&"rug"):
		draw_texture(Sprites.texture("rug"), Vector2(2 * TILE, 5 * TILE + 4))
	if sim.shop.has(&"painting"):
		draw_texture(Sprites.texture("painting"), Vector2(3 * TILE + 12, 1))
	if sim.shop.has(&"bar"):
		draw_texture(Sprites.texture("bar_shelf"), Vector2(TILE, 12 * TILE + 1))
	for id: StringName in HotelMap.WINGS:
		if sim.shop.has(id):
			# Enseigne sur le couloir, au-dessus de la porte.
			var board := Rect2(Vector2((HotelMap.WINGS[id]["sign"] as Vector2i) * TILE) + Vector2(2, 3), Vector2(12, 12))
			draw_rect(board, Pal.GOLD)
			draw_rect(board.grow(-1.0), Pal.INK)
			draw_texture(Sprites.texture(WING_ICONS[id]), board.position + Vector2.ONE)


## Terrain où une pièce peut être construite, et son chantier.
func _draw_free_ground(id: StringName) -> void:
	var inside: Rect2i = HotelMap.WINGS[id]["inside"]
	var r := Rect2(Vector2(inside.position * TILE), Vector2(inside.size * TILE))
	draw_rect(r, Color(Pal.NIGHT, 0.6))
	draw_rect(r.grow(-3.0), Pal.GOLD, false, 1.0)
	_draw_pop(r.get_center() + Vector2(0, 4), WING_ICONS[id])
	var text := "Bar" if id == &"bar" else "Jeux"
	_text(r.get_center() + Vector2(-8, 16), text, Pal.PAPER)


## Le même meuble dans sa version achetée à la boutique.
func _upgraded(sim: HotelSim, item: Dictionary) -> Dictionary:
	var needed := {"stove": &"stove", "washer": &"machines", "dryer": &"machines"}
	if needed.has(item["sprite"]) and sim.shop.has(needed[item["sprite"]]):
		return {"sprite": item["sprite"] + "_plus", "rect": item["rect"]}
	return item


func _furniture_item(item: Dictionary, frame: int) -> Dictionary:
	var rect: Rect2i = item["rect"]
	var bottom := float(rect.end.y * TILE)
	return {"y": bottom, "draw": _draw_furniture.bind(String(item["sprite"]), rect, frame)}


func _draw_furniture(sprite_name: String, rect: Rect2i, frame: int) -> void:
	var tex := Sprites.texture(sprite_name)
	var width := float(rect.size.x * TILE)
	var at := Vector2(rect.position.x * TILE, rect.end.y * TILE - tex.get_height())
	var source_x := width * frame if tex.get_width() > width else 0.0
	draw_texture_rect_region(tex, Rect2(at, Vector2(width, tex.get_height())), Rect2(source_x, 0, width, tex.get_height()))


## Le stock de linge se lit directement dans le décor.
func _draw_linen(sim: HotelSim) -> void:
	for i in mini(sim.shelf, 9):
		@warning_ignore("integer_division")
		draw_texture(Sprites.texture("icon_linen_clean"), Vector2(23 * TILE + 1 + (i % 3) * 10, 21 - (i / 3) * 9 + 1))
	for i in mini(sim.dirty_bin, 4):
		@warning_ignore("integer_division")
		draw_texture(Sprites.texture("icon_linen_dirty"), Vector2(25 * TILE - 1 + (i % 2) * 8, TILE - (i / 2) * 4))
	if sim.incidents.on_target(IncidentData.Target.WASHER) == null:
		_draw_machine(sim.washer, Vector2(26 * TILE, 0), Pal.BLUE)
	if sim.incidents.on_target(IncidentData.Target.DRYER) == null:
		_draw_machine(sim.dryer, Vector2(28 * TILE, 0), Pal.ORANGE)


## Assiettes prêtes sur le passe, et tables à débarrasser.
func _draw_plates(sim: HotelSim) -> void:
	for i in sim.restaurant.plates:
		@warning_ignore("integer_division")
		draw_texture(Sprites.texture("icon_plate"), Vector2(25 * TILE - 2 + (i % 2) * 9, 11 * TILE - 2 - (i / 2) * 6))
	for table in sim.restaurant.tables:
		if table.dirty:
			_draw_pop(Vector2(table.cell * TILE) + Vector2(8, 0), "icon_dishes")


func _draw_mouse(mouse: Incident) -> void:
	var at := (mouse.pos * TILE + Vector2(1, 6)).round()
	var size := Vector2(14, 8)
	if mouse.facing.x < 0.0:
		draw_texture_rect(Sprites.texture("mouse"), Rect2(at, Vector2(-size.x, size.y)), false)
	else:
		draw_texture(Sprites.texture("mouse"), at)


## Assis, en marche ou roulé en boule. L'image regarde à droite.
func _draw_cat(cat: HotelCat) -> void:
	var frame := 0
	if cat.moving():
		frame = 1 if GameState.paused else 1 + int(_time * WALK_FPS) % 2
	elif GameState.sim.night or cat.nap > 40.0:
		frame = 3
	var at := (cat.pos * TILE + Vector2(1, 3)).round()
	var flip := cat.facing.x < 0.0
	draw_texture_rect_region(Sprites.texture("cat"), Rect2(at, Vector2(-14 if flip else 14, 12)), Rect2(frame * 14, 0, 14, 12))


## Demande d'un client : la bulle ne saute que si c'est le moment.
func _draw_request(sim: HotelSim, r: Request) -> void:
	var due := r.open(sim.minute)
	var hop := Vector2(0, -2 if due and int(_time * 3.0) % 2 == 0 and not GameState.paused else 0)
	var at := (r.guest.pos * TILE + Vector2(-6, 4)).round()
	if r.guest.room != null and r.guest.state != Guest.State.LOBBY:
		at = Vector2(r.guest.room.origin * TILE) + Vector2(8, 46)
	_draw_pop(at + hop, r.icon())
	if not due:
		draw_rect(Rect2(at + Vector2(-7, -14), Vector2(14, 13)), Color(Pal.INK, 0.25))


## Bulle qui saute au-dessus de chaque problème pour attirer l'œil.
func _draw_incidents(sim: HotelSim) -> void:
	var hop := Vector2(0, -2 if int(_time * 3.0) % 2 == 0 and not GameState.paused else 0)
	for incident in sim.incidents.active:
		if incident.worker != null and incident.worker.work_left > 0.0:
			continue
		var at := Vector2.ZERO
		match incident.data.target:
			IncidentData.Target.ROOM:
				at = Vector2(incident.room.origin * TILE) + Vector2(50, 46)
			IncidentData.Target.WASHER:
				at = Vector2(26 * TILE + 8, 18)
			IncidentData.Target.DRYER:
				at = Vector2(28 * TILE + 8, 18)
			IncidentData.Target.STOVE:
				at = Vector2(24 * TILE + 8, 11 * TILE + 4)
			IncidentData.Target.FUSE:
				at = Vector2(25 * TILE + 8, 18)
			IncidentData.Target.LOBBY:
				at = (incident.pos * TILE).round() + Vector2(8, 4)
			IncidentData.Target.PLACE:
				at = (incident.pos * TILE).round() + Vector2(8, 2)
		_draw_pop(at + hop, incident.data.icon)


func _draw_machine(machine: Machine, at: Vector2, color: Color) -> void:
	if machine.empty():
		return
	if machine.running():
		var center := at + Vector2(8, 21)
		var sim := GameState.sim
		var stopped := sim.incidents.power_out() or sim.works.closing(IncidentData.Target.WASHER if machine == sim.washer else IncidentData.Target.DRYER) != null
		var spin := 0.0 if stopped else _time * 6.0
		draw_line(center, center + Vector2.from_angle(spin) * 4.0, Pal.PAPER)
		_draw_bar(at + Vector2(0, 2), 16, 1.0 - machine.minutes_left / machine.duration, color)
	else:
		_draw_pop(at + Vector2(8, 16), "icon_linen_clean")


# --- Personnes --------------------------------------------------------------------

func _draw_staff(s: Staff) -> void:
	var feet := (s.pos * TILE + Vector2(8, 15)).round()
	if s == selected_staff:
		draw_rect(Rect2(feet + Vector2(-8, -3), Vector2(16, 5)), Pal.GOLD, false, 1.0)
	_draw_person(String(s.id), feet, s, s.work_left > 0.0)
	var carried := feet + Vector2(4, -10)
	for i in s.clean_linen:
		draw_texture(Sprites.texture("icon_linen_clean"), carried - Vector2(0, i * 4))
	for i in s.dirty_linen:
		draw_texture(Sprites.texture("icon_linen_dirty"), carried + Vector2(-16, -i * 4))
	for i in s.plates:
		draw_texture(Sprites.texture("icon_plate"), feet + Vector2(-5, -11 - i * 5))
	if s.has_tools:
		draw_texture(Sprites.texture("icon_wrench"), feet + Vector2(-13, -20))
	if s.tired(GameState.sim.rules) and s.work_left <= 0.0:
		_draw_pop(feet + Vector2(0, -30), "icon_coffee")
	if s.work_left > 0.0:
		_draw_bar(feet + Vector2(-8, -29), 16, 1.0 - s.work_left / s.work_total, Pal.GREEN)


func _draw_guest(g: Guest) -> void:
	var sheets := Sprites.party(g.type)
	var offsets := SOLO_OFFSETS if sheets.size() == 1 else PARTY_OFFSETS
	var feet := (g.pos * TILE + Vector2(8, 15)).round()
	if g == selected_guest:
		draw_rect(Rect2(feet + Vector2(-13, -3), Vector2(26, 8)), Pal.GOLD, false, 1.0)
	for i: int in ([1, 0, 2] if sheets.size() == 3 else range(sheets.size() - 1, -1, -1)):
		# L'enfant échappé n'est plus avec eux.
		if i < 2 or GameState.sim.kids.of(g) == null:
			_draw_person(sheets[i], feet + offsets[i], g, false)


func _draw_person(sheet: String, feet: Vector2, who: Walker, busy: bool) -> void:
	var animated := (who.moving() or busy) and not GameState.paused
	var frame := 0
	if animated:
		frame = [1, 0, 2, 0][int(_time * WALK_FPS) % 4]
	if who.facing.y < -0.5 or busy:
		frame += 3
	var size := Vector2(Sprites.PERSON_SIZE)
	if GameState.sim.shop.has(&"pool") and HotelMap.POOL_WATER.has_point(Vector2i(who.pos.round())):
		# Dans l'eau jusqu'aux épaules.
		size.y = 14.0
		draw_rect(Rect2(feet - Vector2(8, 5), Vector2(16, 2)), Color(Pal.PAPER, 0.7))
		feet.y += 4.0
	draw_texture_rect_region(Sprites.texture(sheet), Rect2(feet - Vector2(8, 22), size), Rect2(Vector2(frame * 16, 0), size))


## Repas : barre d'attente ou de progression, en salle comme en chambre.
func _draw_meal(g: Guest) -> void:
	var at := (g.pos * TILE + Vector2(8, -9)).round()
	var rules := GameState.sim.rules
	if Restaurant.can_be_fed(g):
		_draw_bar(at + Vector2(-8, 0), 16, 1.0 - g.meal_waited / rules.meal_patience, _wait_color(1.0 - g.meal_waited / rules.meal_patience))
		_draw_pop(at + Vector2(0, -1), "icon_bell" if g.meal_in_room else "icon_plate")
	elif g.meal == Guest.Meal.EATING:
		_draw_bar(at + Vector2(-8, 0), 16, 1.0 - g.meal_left / rules.eat_minutes, Pal.BLUE)
	elif Leisure.waits_for_drink(g):
		var left := 1.0 - g.fun_waited / rules.drink_patience
		_draw_bar(at + Vector2(-8, 0), 16, left, _wait_color(left))
		_draw_pop(at + Vector2(0, -1), "icon_drink")
	elif g.state == Guest.State.AT_FUN:
		_draw_bar(at + Vector2(-8, 0), 16, 1.0 - g.fun_left / (rules.sip_minutes if g.fun_place == &"bar" else rules.swim_minutes if g.fun_place == &"pool" else rules.play_minutes), Pal.BLUE)


static func _wait_color(left: float) -> Color:
	return Pal.GREEN if left > 0.6 else (Pal.ORANGE if left > 0.3 else Pal.RED)


func _draw_guest_bubble(g: Guest) -> void:
	_draw_meal(g)
	if g.regular != null and g.state != Guest.State.OUT and g.state != Guest.State.EXPECTED:
		draw_texture(Sprites.texture("icon_heart"), (g.pos * TILE + Vector2(17, -4)).round())
	if g.state != Guest.State.LOBBY and g.state != Guest.State.AT_DESK:
		return
	var top := (g.pos * TILE + Vector2(8, -9)).round()
	var left := g.patience_left()
	_draw_bar(top + Vector2(-8, 0), 16, left, _wait_color(left))
	if g.checking_out:
		_draw_pop(top + Vector2(0, -1), "icon_coin")
	elif g.room == null:
		_draw_pop(top + Vector2(0, -1), "icon_question")
	else:
		# Doré : la chambre est prête, il n'attend plus que sa clé.
		_draw_tag(top + Vector2(0, -1), str(g.room.number), Pal.GOLD if g.room.state == Room.State.READY else Pal.PAPER)


# --- Chambres ---------------------------------------------------------------------

## Emplacement vide de l'aile est : chantier avec son numéro.
func _draw_lot(lot: int, ruin: bool) -> void:
	var r := Rect2(Vector2(Room.origin_for(lot) * TILE), Vector2(64, 48))
	if ruin:
		draw_texture(Sprites.texture("ruin"), r.position)
		_draw_tag(r.position + Vector2(32, 32), str(Room.number_for(lot)), Pal.PAPER_DARK)
		return
	draw_rect(r, Color(Pal.NIGHT, 0.75))
	draw_rect(r.grow(-3.0), Pal.GOLD, false, 1.0)
	_draw_pop(r.position + Vector2(32, 26), "icon_wrench")
	_text(r.position + Vector2(25, 38), str(Room.number_for(lot)), Pal.PAPER)


## Ce qui rappelle les grands travaux pas encore faits.
func _draw_neglect(sim: HotelSim) -> void:
	if not sim.serves_meals():
		var r := Rect2(Vector2(DINING.position * TILE), Vector2(DINING.size * TILE))
		draw_rect(r, Color(Pal.NIGHT, 0.55))
		for at: Vector2 in [Vector2(1, 8), Vector2(5, 10), Vector2(24, 11)]:
			draw_texture(Sprites.texture("cobweb"), at * TILE)
		_draw_pop(r.get_center() + Vector2(0, 6), "icon_wrench")
	if not Restoration.done(sim, &"roof"):
		for at: Vector2 in [Vector2(15, 5), Vector2(35, 5)]:
			draw_texture(Sprites.texture("bucket"), at * TILE)
	if not Restoration.done(sim, &"facade"):
		for at: Vector2 in [Vector2(1, 0), Vector2(5, 0)]:
			draw_texture(Sprites.texture("ivy"), at * TILE)


## Bâche, outil et avancement sur tout ce qui est en travaux.
func _draw_works(sim: HotelSim) -> void:
	for job in sim.works.jobs:
		if job.room != null or job.kind == Job.Kind.BUILD:
			var origin := job.room.origin if job.room != null else Room.origin_for(job.lot)
			var r := Rect2(Vector2(origin * TILE), Vector2(64, 48))
			if job.room != null:
				draw_rect(r, Color(Pal.NIGHT, 0.55))
				draw_rect(r.grow(-1.0), Pal.GOLD, false, 1.0)
				_draw_pop(r.position + Vector2(32, 26), "icon_wrench")
			_draw_bar(r.position + Vector2(12, 40), 40, job.progress(), Pal.GOLD)
		elif job.kind == Job.Kind.UPGRADE and job.upgrade.wing:
			var inside: Rect2i = HotelMap.WINGS[job.upgrade.id]["inside"]
			var center := Vector2(inside.position * TILE) + Vector2(inside.size * TILE) / 2.0
			_draw_pop(center + Vector2(0, -14), "icon_wrench")
			_draw_bar(center + Vector2(-20, 26), 40, job.progress(), Pal.GOLD)
		elif job.kind == Job.Kind.UPGRADE:
			for target: int in job.upgrade.closes:
				var at := Vector2(24 * TILE, 11 * TILE - 10)
				if target != IncidentData.Target.STOVE:
					at = Vector2((26 if target == IncidentData.Target.WASHER else 28) * TILE, 18)
				_draw_pop(at + Vector2(8, 14), "icon_wrench")
				_draw_bar(at + Vector2(0, 14), 16, job.progress(), Pal.GOLD)


func _draw_room_floor(room: Room) -> void:
	var r := Rect2(Vector2(room.origin * TILE), Vector2(64, 48))
	if room.soundproof():
		for x: float in [0.0, 61.0]:
			draw_rect(Rect2(r.position + Vector2(x, 0), Vector2(3, 48)), Pal.PAPER_DARK)
	if room.incident != null and room.incident.data.blocks_room:
		draw_rect(Rect2(r.position + Vector2(14, 20), Vector2(36, 22)), Pal.BLUE)
		draw_rect(Rect2(r.position + Vector2(18, 23), Vector2(14, 2)), Pal.PAPER)
	elif room.incident != null and not room.incident.data.noise:
		draw_rect(r, Color(Pal.NIGHT, 0.6))
	if selected_guest != null:
		var color := fit_color(selected_guest, room)
		draw_rect(r, Color(color, 0.45))
		draw_rect(r.grow(-1.0), color, false, 1.0)
	elif room == hovered_room:
		draw_rect(r, Color(Pal.PAPER, 0.25))


## Vert : convient. Orange : possible, mais il y aura des plaintes. Rouge : impossible.
static func fit_color(g: Guest, room: Room) -> Color:
	if (room.guest != null and room.guest != g) or room.type.capacity < g.type.party_size or room.blocked():
		return Pal.RED
	# Un client à reloger veut une chambre prête tout de suite.
	if g.state == Guest.State.IN_ROOM and room.state != Room.State.READY:
		return Pal.RED
	if room.standing() < g.type.standing or noise_conflict(g, room):
		return Pal.ORANGE
	if g.regular != null and g.regular.wish == Regular.Wish.ROOM and not g.wants(room):
		return Pal.ORANGE
	return Pal.GREEN


static func noise_conflict(g: Guest, room: Room) -> bool:
	for other in GameState.sim.rooms:
		if other.guest == null or other.guest == g or not room.hears(other):
			continue
		if (g.type.noisy and other.guest.needs_quiet()) or (g.needs_quiet() and other.guest.type.noisy):
			return true
	return false


func _draw_room_signs(sim: HotelSim, room: Room) -> void:
	# Plaque sur le mur, avec un voyant d'état.
	var plate := Vector2((room.door() + Vector2i(1, 0)) * TILE) + Vector2(2, 4)
	draw_rect(Rect2(plate, Vector2(24, 9)), Pal.INK)
	var light := Pal.GREEN
	if room.state == Room.State.DIRTY:
		light = Pal.RED
	elif room.guest != null:
		light = Pal.BLUE
	draw_rect(Rect2(plate + Vector2(2, 3), Vector2(3, 3)), light)
	_text(plate + Vector2(8, 8), str(room.number), Pal.PAPER)

	var center := Vector2(room.origin * TILE) + Vector2(32, 26)
	if room.worker == null and room.can_be_cleaned() and not room.closed:
		_draw_pop(center, "icon_broom")
		if sim.staff.any(func(s: Staff) -> bool: return s.has_order(Staff.Task.CLEAN, room)):
			_draw_pop(center + Vector2(15, 0), "icon_clock")
	if room.guest != null:
		if room.guest.type.noisy:
			draw_texture(Sprites.texture("icon_noise"), plate + Vector2(26, -1))
		elif room.guest.needs_quiet():
			draw_texture(Sprites.texture("icon_light_sleep"), plate + Vector2(26, -1))


# --- Petits éléments --------------------------------------------------------------

func _draw_night(sim: HotelSim) -> void:
	# Tombe dès 19 h, se lève à partir de 5 h.
	var dark := clampf((sim.minute - 19.0 * 60.0) / 150.0, 0.0, 1.0) * clampf((31.5 * 60.0 - sim.minute) / 150.0, 0.0, 1.0)
	if sim.incidents.power_out():
		dark = maxf(dark, 0.9)
	if dark > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(HotelMap.SIZE * TILE)), Color(Pal.NIGHT, (0.55 if sim.night else 0.42) * dark))
	if sim.night:
		for g in sim.guests:
			if g.state == Guest.State.IN_ROOM and g.meal == Guest.Meal.NONE and g.room.incident == null:
				var rise := fmod(_time * 4.0 + g.room.index * 3.0, 8.0)
				_text((g.pos * TILE + Vector2(12, -8.0 - rise)).round(), "z", Pal.PAPER)


func _draw_bar(at: Vector2, width: int, value: float, color: Color) -> void:
	draw_rect(Rect2(at, Vector2(width, 4)), Pal.INK)
	draw_rect(Rect2(at + Vector2.ONE, Vector2(roundf((width - 2) * clampf(value, 0.0, 1.0)), 2)), color)


## Bulle de papier avec une icône ; `at` est le milieu du bas.
func _draw_pop(at: Vector2, icon: String) -> void:
	var r := Rect2(at + Vector2(-7, -14), Vector2(14, 13))
	draw_rect(r, Pal.INK)
	draw_rect(r.grow(-1.0), Pal.PAPER)
	draw_texture(Sprites.texture(icon), r.position + Vector2(2, 2))


func _draw_tag(at: Vector2, text: String, fill: Color) -> void:
	var r := Rect2(at + Vector2(-9, -11), Vector2(18, 10))
	draw_rect(r, Pal.INK)
	draw_rect(r.grow(-1.0), fill)
	_text(r.position + Vector2(3, 8), text, Pal.INK)


func _text(at: Vector2, text: String, color: Color) -> void:
	draw_string(PixelTheme.FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelTheme.FONT_SIZE, color)


# --- Souris -----------------------------------------------------------------------

## Ce qui se trouve sous un point (en pixels de la vue) : Staff, Guest, Room, DiningTable, Incident (souris), HotelCat, Mess, Kid,
## StringName d'une zone (HotelMap.CLICK_ZONES, &"lot", une pièce : &"bar", ou &"no_bar" sans elle) ou null.
func pick(point: Vector2) -> Variant:
	var sim := GameState.sim
	for g in sim.guests:
		if g.state == Guest.State.AT_FUN and g.fun_place == &"bar" and _person_rect(g).grow(3.0).has_point(point):
			return g
		# Seulement dans le hall : en chemin, un client ne prend pas le clic d'une chambre.
		if g.pos.x < 8.0 and g.pos.y < 12.0 and (g.state == Guest.State.AT_TABLE or g.state == Guest.State.LOBBY or g.state == Guest.State.AT_DESK) and _person_rect(g).grow(3.0).has_point(point):
			return g
	for kid in sim.kids.active:
		if _person_rect(kid).grow(4.0).has_point(point):
			return kid
	for incident in sim.incidents.active:
		if incident.data.target == IncidentData.Target.PLACE and Rect2(incident.pos * TILE - Vector2(0, 12), Vector2(16, 28)).has_point(point):
			return incident
		if incident.data.target == IncidentData.Target.LOBBY and _person_rect(incident).grow(3.0).has_point(point):
			return incident
	if sim.cat != null and Rect2(sim.cat.pos * TILE, Vector2(16, 16)).has_point(point):
		return sim.cat
	for s in sim.staff:
		if not s.absent and _person_rect(s).has_point(point):
			return s
	var cell := Vector2i((point / TILE).floor())
	for mess in sim.filth.active:
		if mess.cell == cell:
			return mess
	for table in sim.restaurant.tables:
		if table.cell == cell:
			return table if sim.serves_meals() else &"no_kitchen"
	if DINING.has_point(cell) and not sim.serves_meals():
		return &"no_kitchen"
	for zone: StringName in HotelMap.CLICK_ZONES:
		if (HotelMap.CLICK_ZONES[zone] as Rect2i).has_point(cell):
			if zone in [&"stove", &"pass"] and not sim.serves_meals():
				return &"no_kitchen"
			return zone
	for room in sim.rooms:
		if room.rect().has_point(cell) or cell.y == room.door().y and cell.x >= room.origin.x and cell.x < room.origin.x + 4:
			return room
	var wing := HotelMap.wing_at(cell)
	if wing != &"" and sim.shop.offers(wing):
		return wing if sim.shop.has(wing) else StringName("no_%s" % wing)
	return &"lot" if HotelMap.tile(cell) == "," else null


## Emplacement de chambre sous un point, ou -1.
func lot_at(point: Vector2) -> int:
	var cell := Vector2i((point / TILE).floor())
	for lot in Room.LOTS:
		if Rect2i(Room.origin_for(lot), Vector2i(4, 3)).has_point(cell):
			return lot
	return -1


func _person_rect(w: Walker) -> Rect2:
	return Rect2(w.pos * TILE + Vector2(0, -7), Vector2(16, 23))
