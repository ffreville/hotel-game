extends SceneTree
## Équilibrage par simulation de masse : fait jouer des parties entières à
## plusieurs bots sur les vraies données et affiche des moyennes.
##
##   tools/balance.sh [parties] [jours]   (un processus par bot, en parallèle)
##   godot --headless --path . --script res://tools/balance.gd -- [parties] [bot] [jours] [succès]
##
## j2 à j5 : jour moyen où l'hôtel gagne cette étoile, et part des parties
## qui y arrivent. « argent » compte aussi les notes encore ouvertes.

const DECISION_STEP: float = 2.0

## « hôtelier sans pièces » : ni bar ni salle de jeux, pour mesurer leur effet.
var no_wings: bool = false
## Dernier argument « auberge », « ville » ou « resort » : joue cet hôtel à thème.
var hotel: HotelData = Catalog.CLASSIC


func _initialize() -> void:
	var games := 60
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0].is_valid_int():
		games = args[0].to_int()
	if args.has("ville"):
		hotel = Catalog.CITY
	if args.has("resort"):
		hotel = Catalog.RESORT
	if args.has("auberge"):
		hotel = Catalog.INN
	var bots: Dictionary = {
		"passif": _bot_passive,
		"sans lessive": _bot_no_laundry,
		"chambres au hasard": _bot_random_rooms,
		"sans cuisine": _bot_no_kitchen,
		"sans réparer": _bot_no_repairs,
		"soigneux": _bot_careful,
		"investisseur": _bot_careful,
		"tout acheter": _bot_careful,
		"bâtisseur": _bot_careful,
		"sans pause": _bot_no_breaks,
		"formateur": _bot_careful,
		"recruteur": _bot_recruiter,
		"grand hôtel": _bot_recruiter,
		"soigneux à deux": _bot_team,
		"hôtelier": _bot_owner,
		"hôtelier à trois": _bot_owner,
		"hôtelier sans pièces": _bot_owner,
		"entraide": _bot_alone,
		"seul": _bot_alone,
		"seul puis deux": _bot_alone,
		"autonome": _bot_lead,
		"tout autonome": _bot_rooms,
		"hôtelier autonome": _bot_lead,
		"hôtelier tout autonome": _bot_rooms,
	}
	if args.size() > 1:
		bots = {args[1]: bots.get(args[1], _bot_careful)}
	var last_day := args[2].to_int() if args.size() > 2 else 7
	print("%-20s %8s %8s %8s %8s %8s %8s %8s %8s %8s %8s" % ["bot", "argent", "étoiles", "réput.", "perdus", "avis", "bruit", "repas", "ratés", "réglés", "investi"] + "   j2         j3         j4         j5")
	for bot_name: String in bots:
		var sum := {"money": 0.0, "stars": 0.0, "rep": 0.0, "lost": 0.0, "reviews": 0.0, "noise": 0.0, "meals": 0.0, "missed": 0.0, "fixed": 0.0, "broken": 0.0}
		# Part des parties où chaque succès tombe.
		var won := {}
		var book := 0.0
		var asked := 0.0
		var drinks := 0.0
		var coins := 0.0
		var purrs := 0.0
		# Parties passées au moins un matin sous zéro.
		var red := 0
		var mopped := 0.0
		var stopped := 0.0
		var pranks := 0.0
		var swims := 0.0
		var clean_nights := 0.0
		var restored_days: Array[int] = []
		var welcomed := 0.0
		var star_days := {2: [], 3: [], 4: [], 5: []}
		for seed_value in games:
			var sim := Catalog.new_sim(seed_value + 1, hotel)
			var restored := 0
			var achievements := Achievements.new()
			while sim.day <= last_day:
				# La nuit, l'équipe dort sauf en cas de besoin.
				if not sim.night or _woken(sim):
					# Avant l'arrivée des renforts, on fait tout soi-même.
					var play: Callable = _bot_alone if sim.staff.size() < (3 if hotel.ruined() else 2) and bot_name != "passif" and not bot_name.contains("tout auto") else bots[bot_name]
					play.call(sim)
				_hire(sim, bot_name)
				# Seul au début, il a pu garder la caisse à outils.
				if sim.staff.size() > 2 and sim.receptionist().has_tools and sim.receptionist().queue.is_empty():
					sim.order(sim.receptionist(), Staff.Task.TOOLS)
				# Les bots d'avant font tout à la main.
				for s in sim.staff:
					s.auto = bot_name.ends_with("autonome") and (s != sim.staff[0] or bot_name.contains("tout"))
				# Achats quand les chambres sont vides : après les départs.
				if (sim.minute > 10.5 * 60.0 and sim.minute < 13.0 * 60.0) or bot_name.begins_with("hôtelier"):
					_shop(sim, bot_name)
				sim.tick(DECISION_STEP)
				for entry in achievements.check(sim):
					won[entry["id"]] = won.get(entry["id"], 0) + 1
				if sim.record("restored") > 0 and restored == 0:
					restored = sim.day
					restored_days.append(sim.day)
				if sim.day_over:
					sum["noise"] += sim.today["noise"]
					sum["meals"] += sim.today["meals"]
					sum["missed"] += sim.today["meals_missed"]
					sum["fixed"] += sim.today["fixed"]
					if sim.today["promoted"]:
						star_days[sim.rating.stars].append(sim.day)
					if args.has("jours"):
						print("  j%d : %d €, %d chambres, %d pers., dette %d, perdus %d, ratés %d, rép. %.1f" % [sim.day, sim.money, sim.rooms.size(), sim.staff.size(), sim.debt, sim.today["lost"], sim.today["meals_missed"], sim.reputation])
					sim.start_next_day()
			sum["broken"] += sim.shop.spent + sim.team.spent
			red += sim.record("in_red")
			sum["money"] += sim.money + sim.open_bills()
			sum["stars"] += sim.average_stars()
			sum["rep"] += sim.reputation
			sum["lost"] += sim.totals["lost"]
			sum["reviews"] += sim.totals["reviews"]
			asked += sim.record("requests")
			drinks += sim.record("drinks")
			coins += sim.record("coins")
			mopped += sim.record("mopped")
			stopped += sim.record("kids")
			pranks += sim.record("pranks")
			swims += sim.record("swims")
			clean_nights += sim.record("clean_nights")
			purrs += sim.record("cat_days")
			book += sim.regulars.book.size()
			welcomed += sim.record("welcomed")
			sim.dispose()
		var n := float(games)
		print("%-20s %8.0f %8.2f %8.2f %8.1f %8.1f %8.1f %8.1f %8.1f %8.1f %8.1f" % [
			bot_name, sum["money"] / n, sum["stars"] / n, sum["rep"] / n,
			sum["lost"] / n, sum["reviews"] / n, sum["noise"] / n, sum["meals"] / n, sum["missed"] / n, sum["fixed"] / n, sum["broken"] / n] + _star_text(star_days, games))
		if hotel.page != "":
			restored_days.sort()
			print("  but atteint : %s" % [restored_days])
		print("  bêtises évitées : %.1f, faites : %.1f, baignades : %.1f" % [stopped / n, pranks / n, swims / n])
		print("  saletés nettoyées : %.1f, soirs propres : %.1f" % [mopped / n, clean_nights / n])
		print("  demandes réussies : %.1f, chat nourri : %.1f jours, dans le rouge : %d%%" % [asked / n, purrs / n, 100.0 * red / n])
		print("  verres servis : %.1f, pièces relevées : %.0f €" % [drinks / n, coins / n])
		print("  habitués : %.1f au carnet, %.1f retours réussis" % [book / n, welcomed / n])
		if args.has("succès"):
			print("  succès : " + ", ".join(Achievements.LIST.map(func(e: Dictionary) -> String: return "%s %d%%" % [e["id"], 100.0 * won.get(e["id"], 0) / games])))
	quit(0)


func _star_text(star_days: Dictionary, games: int) -> String:
	var out := ""
	for stars: int in star_days:
		var days: Array = star_days[stars]
		var mean: float = days.reduce(func(a: int, b: int) -> int: return a + b, 0) / maxf(1.0, days.size())
		out += "   %4.1f %3d%%" % [mean, 100.0 * days.size() / games]
	return out


## Un ordre du joueur reprend la tâche d'un autre : les bots ne le font pas.
func _give(sim: HotelSim, who: Staff, task: Staff.Task, target: RefCounted = null) -> void:
	if sim.replaced(who, task, target) == null:
		sim.order(who, task, target)


# --- Bots -----------------------------------------------------------------------

## Vrai si quelque chose demande l'équipe en pleine nuit.
func _woken(sim: HotelSim) -> bool:
	return not sim.incidents.active.is_empty() or sim.requests.active.any(func(r: Request) -> bool: return r.open(sim.minute)) or sim.guests.any(func(g: Guest) -> bool:
		return g.state == Guest.State.LOBBY or Restaurant.can_be_fed(g)) or sim.staff.any(func(s: Staff) -> bool: return s.plates > 0 or s.has_tools)


## Lou et Noé dès l'ouverture, sauf pour ceux qui jouent seuls.
func _hire(sim: HotelSim, bot_name: String) -> void:
	if bot_name in ["passif", "seul"] or (bot_name == "seul puis deux" and sim.day < 3):
		return
	# Une auberge à trois chambres ne paie pas deux salaires.
	if hotel.ruined() and (sim.rooms.size() < 4 or (sim.staff.size() + sim.works.hires().size() > 1 and not sim.serves_meals())):
		return
	for data: StaffData in sim.team.offers.duplicate():
		if data in Catalog.candidates().slice(0, 1 if bot_name == "seul puis deux" else 2):
			sim.team.hire(sim, data)


## Tout le monde fait tout, le plus pressé d'abord.
func _bot_alone(sim: HotelSim) -> void:
	_breaks(sim)
	_assign(sim, true)
	_serve(sim)
	for s in sim.staff:
		if s.queue.is_empty():
			_kitchen(sim, s)
		if s.queue.is_empty():
			_repair(sim, s)
		if s.queue.is_empty():
			_laundry(sim, s)
		if s.queue.is_empty():
			_clean(sim, s)


## L'équipe se débrouille ; le joueur ne fait que choisir les chambres.
func _bot_rooms(sim: HotelSim) -> void:
	_relocate(sim)
	_assign(sim, true)


## En plus, il occupe Camille lui-même.
func _bot_lead(sim: HotelSim) -> void:
	_bot_rooms(sim)
	var lead := sim.receptionist()
	if lead.queue.is_empty() and lead.tired(sim.rules):
		_give(sim, lead, Staff.Task.BREAK)
	for g in sim.guests:
		if sim.can_be_served(g):
			_give(sim, lead, Staff.Task.SERVE, g)
	_leisure_one(sim, lead)
	if not sim.night:
		_clean(sim, lead)


func _leisure_one(sim: HotelSim, who: Staff) -> void:
	if who.queue.is_empty() and not sim.leisure.waiting(sim).is_empty():
		_give(sim, who, Staff.Task.DRINK, sim.leisure.waiting(sim)[0])


func _bot_passive(_sim: HotelSim) -> void:
	pass


func _bot_no_laundry(sim: HotelSim) -> void:
	_serve(sim)
	_assign(sim, true)
	_clean(sim, sim.housekeeper())


func _bot_random_rooms(sim: HotelSim) -> void:
	_serve(sim)
	_assign(sim, false)
	_repair(sim, sim.housekeeper())
	_kitchen(sim, sim.cook())
	_laundry(sim, sim.housekeeper())
	_clean(sim, sim.housekeeper())


func _bot_careful(sim: HotelSim) -> void:
	_breaks(sim)
	_bot_no_breaks(sim)


## Une pause dès que quelqu'un fatigue et n'a pas d'ordre.
func _breaks(sim: HotelSim) -> void:
	for s in sim.staff:
		if s.queue.is_empty() and s.tired(sim.rules):
			_give(sim, s, Staff.Task.BREAK)


## La personne embauchée fait le ménage avec Lou.
func _bot_recruiter(sim: HotelSim) -> void:
	_bot_careful(sim)
	if sim.staff.size() > 3:
		_clean(sim, sim.staff[3])


## Vise les étoiles : comme le recruteur, et Camille aide au ménage au calme.
func _bot_owner(sim: HotelSim) -> void:
	_bot_recruiter(sim)
	var quiet := sim.minute > 10.6 * 60.0 and sim.minute < 13.0 * 60.0 and sim.serving == null
	if quiet:
		_clean(sim, sim.receptionist())


## Achète d'abord ce que demande la prochaine étoile, en gardant de quoi payer
## deux jours de charges.
func _shop_owner(sim: HotelSim, hires: bool) -> void:
	var spare := func(price: int) -> bool: return sim.money - price > sim.daily_costs() * 2
	if hires and sim.staff.size() < 4 and sim.rooms.size() > 7 and not sim.team.offers.is_empty():
		sim.team.hire(sim, sim.team.offers[0])
	for who in sim.staff:
		# Les formations se font la nuit, une personne à la fois.
		if sim.night and sim.minute < 23.0 * 60.0 and not sim.staff.any(func(s: Staff) -> bool: return s.absent) and spare.call(sim.rules.training_price) and sim.day > 4 and who.queue.is_empty():
			sim.team.train(sim, who, Staff.Skill.KITCHEN if who == sim.cook() else (Staff.Skill.DESK if who == sim.receptionist() else Staff.Skill.CLEAN))
	# Dans une auberge, le confort attend les chambres.
	var ready := not hotel.ruined() or sim.rooms.size() >= 8
	for id: StringName in [] if not ready else [&"linen", &"machines", &"stove", &"cat", &"bar", &"games", &"rug", &"radio", &"tip_jar", &"aquarium", &"painting", &"bath", &"bed", &"palace", &"walls"]:
		for upgrade in sim.shop.types:
			if upgrade.id == id and not (upgrade.wing and no_wings):
				for room: Room in (sim.rooms.duplicate() if upgrade.per_room else [null]):
					# Ne ferme pas une chambre dont les arrivées du jour ont besoin.
					var free := sim.rooms.filter(func(r: Room) -> bool: return r.guest == null and not r.closed).size()
					if room != null and free <= sim.expected_guests().size() + sim.unassigned_guests().size():
						continue
					if spare.call(upgrade.price):
						sim.shop.buy(sim, upgrade, room)
	if hotel.page != "" and not hotel.ruined():
		for upgrade in hotel.restorations:
			if spare.call(upgrade.price):
				sim.shop.buy(sim, upgrade)
	if hotel.ruined():
		# D'abord ce qui rapporte, la dette avec ce qui reste.
		for upgrade in hotel.restorations:
			if sim.rooms.size() >= 5 and spare.call(upgrade.price):
				sim.shop.buy(sim, upgrade)
		if sim.rooms.size() >= 9 and spare.call(300):
			Restoration.repay(sim, 100)
	for lot in range(0 if hotel.ruined() else Room.PER_WING, Room.LOTS):
		for type: RoomTypeData in hotel.rooms.slice(lot, lot + 1) if hotel.ruined() else [Catalog.SUITE, Catalog.DOUBLE]:
			if spare.call(type.build_price):
				sim.shop.build(sim, lot, type)


func _bot_no_breaks(sim: HotelSim) -> void:
	_bot_no_kitchen(sim)
	_kitchen(sim, sim.cook())


## Joue bien, mais laisse toutes les pannes en l'état.
func _bot_no_repairs(sim: HotelSim) -> void:
	_serve(sim)
	_assign(sim, true)
	_laundry(sim, sim.housekeeper())
	_clean(sim, sim.housekeeper())
	_kitchen(sim, sim.cook())


func _bot_no_kitchen(sim: HotelSim) -> void:
	_serve(sim)
	_relocate(sim)
	_assign(sim, true)
	_repair(sim, sim.housekeeper())
	_laundry(sim, sim.housekeeper())
	_clean(sim, sim.housekeeper())


## La réception aide quand le hall est vide.
func _bot_team(sim: HotelSim) -> void:
	_bot_careful(sim)
	var quiet := sim.minute > 10.6 * 60.0 and sim.minute < 13.0 * 60.0
	if quiet:
		_clean(sim, sim.receptionist())


## Camille sert les clients dès que c'est possible.
func _serve(sim: HotelSim) -> void:
	for r in sim.requests.active:
		if r.open(sim.minute):
			_give(sim, sim.housekeeper() if r.kind == Request.Kind.PILLOW else sim.receptionist(), r.task(), r)
	if sim.cat != null:
		if not sim.cat.fed and not sim.night and sim.housekeeper().queue.size() < 2:
			_give(sim, sim.housekeeper(), Staff.Task.CAT, sim.cat)
		var sneezer := sim.guests.any(func(g: Guest) -> bool: return g.allergic and not g.sneezed and g.state <= Guest.State.AT_DESK and g.arrival_minute < sim.minute + 30.0)
		if sim.cat.in_hall == sneezer:
			sim.move_cat()
	for g in sim.guests:
		if sim.can_be_served(g):
			_give(sim, sim.receptionist(), Staff.Task.SERVE, g)
	_leisure(sim)


## Le bar et les pièces, pour la première personne libre.
func _leisure(sim: HotelSim) -> void:
	for who in sim.staff:
		if not who.queue.is_empty():
			continue
		var thirsty := sim.leisure.waiting(sim).filter(func(g: Guest) -> bool: return not sim.staff.any(func(s: Staff) -> bool: return s.has_order(Staff.Task.DRINK, g)))
		if not thirsty.is_empty():
			_give(sim, who, Staff.Task.DRINK, thirsty[0])
		elif sim.leisure.coins * 2 >= sim.rules.coins_max:
			_give(sim, who, Staff.Task.COINS)


## Noé cuisine un peu d'avance, sert, puis débarrasse.
func _kitchen(sim: HotelSim, who: Staff) -> void:
	if not who.queue.is_empty():
		return
	var hungry := sim.guests.filter(Restaurant.can_be_fed)
	hungry.sort_custom(func(a: Guest, b: Guest) -> bool: return a.meal_waited > b.meal_waited)
	if who.plates > 0 and not hungry.is_empty():
		_give(sim, who, Staff.Task.FEED, hungry[0])
		return
	var soon := sim.guests.filter(func(g: Guest) -> bool:
		return g.meal == Guest.Meal.WAITING or (g.meal == Guest.Meal.PLANNED and g.meal_minute < sim.minute + 30.0)).size()
	if who.plates == 0 and sim.restaurant.plates > 0 and not hungry.is_empty():
		_give(sim, who, Staff.Task.PLATES)
	elif sim.restaurant.plates + who.plates < soon and sim.out_of_order(IncidentData.Target.STOVE) == "":
		_give(sim, who, Staff.Task.COOK)
	else:
		for table in sim.restaurant.tables:
			if table.dirty:
				_give(sim, who, Staff.Task.CLEAR, table)
				return


## Prend les outils s'il le faut, règle le problème, puis repose la caisse.
func _repair(sim: HotelSim, who: Staff) -> void:
	if not who.queue.is_empty():
		return
	if sim.incidents.active.is_empty():
		if who.has_tools:
			_give(sim, who, Staff.Task.TOOLS)
		return
	var urgent := sim.incidents.active.duplicate()
	urgent.sort_custom(func(a: Incident, b: Incident) -> bool: return a.data.drain > b.data.drain)
	if urgent[0].data.needs_tools and not who.has_tools:
		_give(sim, who, Staff.Task.TOOLS)
	_give(sim, who, Staff.Task.REPAIR, urgent[0])


## Reloge les clients d'une chambre inhabitable si une autre est prête.
func _relocate(sim: HotelSim) -> void:
	for g in sim.guests:
		if sim.can_be_relocated(g) and g.room.blocked():
			for room in sim.rooms:
				if room.standing() >= mini(g.type.standing, g.room.standing()) and sim.relocate(g, room) == "":
					break


## Achats de fin de matinée. L'investisseur vise ce qui se rembourse avant la fin ;
## l'acheteur compulsif vide la caisse, même la veille du dernier jour.
func _shop(sim: HotelSim, bot_name: String) -> void:
	if bot_name.begins_with("hôtelier"):
		no_wings = bot_name == "hôtelier sans pièces"
		_shop_owner(sim, bot_name != "hôtelier à trois")
		return
	# "achat:bath" n'achète que cette amélioration, pour mesurer son effet seul.
	if bot_name.begins_with("achat:"):
		for upgrade in sim.shop.types:
			if upgrade.id == StringName(bot_name.get_slice(":", 1)) and sim.day <= 4:
				for room: Room in (sim.rooms if upgrade.per_room else [null]):
					sim.shop.buy(sim, upgrade, room)
		return
	if bot_name == "formateur" and sim.day <= 4:
		sim.team.train(sim, sim.housekeeper(), Staff.Skill.CLEAN)
	if (bot_name == "recruteur" or bot_name == "grand hôtel") and not sim.team.offers.is_empty():
		sim.team.hire(sim, sim.team.offers[0])
	# "chantier:double" ne construit que ce type de chambre.
	if bot_name in ["bâtisseur", "grand hôtel"] or bot_name.begins_with("chantier:"):
		var wanted := bot_name.get_slice(":", 1)
		for lot in range(Room.PER_WING, Room.LOTS):
			for type in sim.shop.buildable:
				if sim.day <= 4 and (String(type.id) == wanted or bot_name in ["bâtisseur", "grand hôtel"] and type.id == [&"suite", &"family", &"double"][lot % 3]):
					sim.shop.build(sim, lot, type)
		return
	if bot_name != "investisseur" and bot_name != "tout acheter":
		return
	var smart := bot_name == "investisseur"
	for id: StringName in [&"linen", &"bath", &"bed", &"stove", &"machines", &"walls"]:
		for upgrade in sim.shop.types:
			if upgrade.id != id:
				continue
			if smart and (sim.day > 4 or id in [&"stove", &"machines", &"walls"]):
				continue
			for room: Room in (sim.rooms if upgrade.per_room else [null]):
				sim.shop.buy(sim, upgrade, room)


func _assign(sim: HotelSim, careful: bool) -> void:
	for g in sim.unassigned_guests():
		var best: Room = null
		var best_score := -INF
		for room in sim.rooms:
			if room.guest != null or room.blocked() or room.type.capacity < g.type.party_size:
				continue
			var score := _fit(sim, g, room) if careful else 0.0
			if score > best_score:
				best_score = score
				best = room
		if best != null:
			sim.assign(g, best)


func _fit(sim: HotelSim, g: Guest, room: Room) -> float:
	var score := float(g.stay_price(room))
	score -= 60.0 * maxi(0, g.type.standing - room.standing())
	score -= 25.0 * (room.type.capacity - g.type.party_size)
	score -= 20.0 if room.state == Room.State.DIRTY else 0.0
	if g.wants(room):
		score += 80.0
	elif sim.guests.any(func(o: Guest) -> bool: return o != g and o.room == null and o.state <= Guest.State.LOBBY and not o.checking_out and o.wants(room)):
		score -= 50.0
	for other in sim.rooms:
		if other.guest != null and room.hears(other):
			if (other.guest.type.noisy and g.needs_quiet()) or (g.type.noisy and other.guest.needs_quiet()):
				score -= 50.0
	return score


func _laundry(sim: HotelSim, who: Staff) -> void:
	if not who.queue.is_empty():
		return
	var washer_ok := sim.out_of_order(IncidentData.Target.WASHER) == ""
	var dryer_ok := sim.out_of_order(IncidentData.Target.DRYER) == ""
	if dryer_ok and sim.dryer.done():
		_give(sim, who, Staff.Task.DRYER)
	elif not washer_ok:
		return
	elif sim.dryer.empty() and sim.washer.done():
		_give(sim, who, Staff.Task.WASHER)
	elif sim.washer.empty() and sim.dirty_bin >= 2:
		_give(sim, who, Staff.Task.WASHER)


## La saleté libre la plus proche.
func _mop(sim: HotelSim, who: Staff) -> void:
	if not who.queue.is_empty() or sim.night:
		return
	for kid in sim.kids.active:
		if kid.stoppable() and not sim.staff.any(func(s: Staff) -> bool: return s.has_order(Staff.Task.KID, kid)):
			_give(sim, who, Staff.Task.KID, kid)
			return
	if sim.leisure.murky(sim) and not sim.staff.any(func(s: Staff) -> bool: return s.has_order(Staff.Task.POOL)):
		_give(sim, who, Staff.Task.POOL)
		return
	var best: Mess = null
	for mess in sim.filth.active:
		if not sim.staff.any(func(s: Staff) -> bool: return s.has_order(Staff.Task.MOP, mess)) and (best == null or who.pos.distance_to(mess.cell) < who.pos.distance_to(best.cell)):
			best = mess
	if best != null:
		_give(sim, who, Staff.Task.MOP, best)


func _clean(sim: HotelSim, who: Staff) -> void:
	_mop(sim, who)
	if not who.queue.is_empty():
		return
	var work := sim.rooms.any(func(r: Room) -> bool: return r.can_be_cleaned() and not r.blocked())
	if who.dirty_linen >= sim.rules.carry_dirty or (who.dirty_linen > 0 and (who.clean_linen == 0 or not work)):
		_give(sim, who, Staff.Task.DROP)
		return
	if who.clean_linen == 0:
		if work and sim.shelf > 0:
			_give(sim, who, Staff.Task.TAKE)
		return
	# D'abord les chambres promises, puis les vides, puis les séjours.
	var best: Room = null
	var best_rank := 99
	for room in sim.rooms:
		if not room.can_be_cleaned() or room.blocked() or sim.staff.any(func(s: Staff) -> bool: return s.has_order(Staff.Task.CLEAN, room)):
			continue
		var rank := 0 if room.guest != null and room.state == Room.State.DIRTY else (1 if room.state == Room.State.DIRTY else 2)
		if rank < best_rank:
			best_rank = rank
			best = room
	if best != null:
		_give(sim, who, Staff.Task.CLEAN, best)
