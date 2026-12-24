class_name HotelSim
extends RefCounted
## Simulation complète de l'hôtel, sans aucun nœud : l'affichage la lit,
## les tests et les bots la font tourner sans écran.

signal message(text: String, important: bool)
## Événement à faire entendre (voir SoundBox.SOUNDS).
signal cue(sound: StringName)
signal day_ended(report: Dictionary)
signal night_started
## Quelque chose réveille l'équipe en pleine nuit.
signal night_call

const DAY_START: float = 7.0 * 60.0
## Le premier jour commence plus tard : l'hôtel est vide.
const OPENING: float = 9.0 * 60.0
## Les clients vont dormir. La nuit se joue jusqu'à NIGHT_END (7 h, compté
## à la suite : 31 h), puis vient le bilan.
const DAY_END: float = 22.0 * 60.0
const NIGHT_END: float = 31.0 * 60.0
const MAX_STEP: float = 0.5
## Reste de cycle que l'employé accepte d'attendre devant une machine.
const MACHINE_WAIT: float = 20.0

var rules: HotelRules
var guest_types: Array[GuestTypeData]
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var map: HotelMap

## Hôtel à thème de cette partie, et ce qu'il doit encore à la banque.
var hotel: HotelData = preload("res://data/hotels/classic.tres")
var debt: int = 0
## Vient d'être restauré : l'écran de fête reste à montrer.
var celebrate: bool = false
var rooms: Array[Room] = []
var staff: Array[Staff] = []
var guests: Array[Guest] = []

var day: int = 1
var minute: float = DAY_START
var night: bool = false
## Bilan du matin affiché : le temps attend start_next_day().
var day_over: bool = false

var money: int
var reputation: float
var shelf: int
var dirty_bin: int = 0
var washer: Machine = Machine.new()
var dryer: Machine = Machine.new()
var restaurant: Restaurant = Restaurant.new()
var incidents: Incidents
var shop: Shop
var team: Team
var works: Works = Works.new()
## Premier jour guidé : en cours, et étapes déjà vues (voir Guide).
var guided: bool = false
var guide_done: Array[StringName] = []
var rating: Rating
var regulars: Regulars = Regulars.new()
var requests: Requests = Requests.new()
var leisure: Leisure = Leisure.new()
var filth: Filth = Filth.new()
var kids: Kids = Kids.new()
## Null tant qu'on ne l'a pas adopté (voir Shop).
var cat: HotelCat = null
## Ce que seuls les succès regardent (voir Achievements) : nom -> nombre.
var records: Dictionary = {}
## Un critique de guide fait partie des arrivées du jour. Son avis pèse lourd.
var critic_today: bool = false

## Client servi au comptoir (un seul à la fois).
var serving: Guest = null

var today: Dictionary = {}
var totals: Dictionary = {"reviews": 0, "stars": 0, "lost": 0, "refused": 0}
## Semaine en cours et semaine précédente : {"income", "net", "reviews", "stars", "lost"}.
var week: Dictionary = _empty_week()
var last_week: Dictionary = {}


func _init(p_rules: HotelRules, room_types: Array[RoomTypeData], p_guest_types: Array[GuestTypeData], seed_value: int, incident_types: Array[IncidentData] = [], upgrade_types: Array[UpgradeData] = [], crew: Array[StaffData] = [], candidates: Array[StaffData] = [], star_levels: Array[StarData] = []) -> void:
	# Copie : les achats modifient les règles de cette partie seulement.
	rules = p_rules.duplicate()
	shop = Shop.new(upgrade_types, room_types)
	guest_types = p_guest_types
	rng.seed = seed_value
	incidents = Incidents.new(incident_types, seed_value)
	regulars.rng.seed = seed_value
	requests.rng.seed = hash([seed_value, "requests"])
	leisure.rng.seed = hash([seed_value, "leisure"])
	filth.rng.seed = hash([seed_value, "filth"])
	kids.rng.seed = hash([seed_value, "kids"])
	money = rules.start_money
	reputation = rules.start_reputation
	shelf = rules.spare_linen
	for i in room_types.size():
		rooms.append(Room.new(i, room_types[i]))
	map = HotelMap.new(rooms)
	staff = [
		Staff.new(&"receptionist", "Camille", HotelMap.DESK_STAFF[0]),
		Staff.new(&"housekeeper", "Lou", HotelMap.REST_SPOT),
		Staff.new(&"cook", "Noé", HotelMap.COOK_REST),
	]
	for i in crew.size():
		staff[i] = Staff.from_data(crew[i], staff[i].home)
	if not crew.is_empty():
		staff.resize(crew.size())
	team = Team.new(candidates, seed_value)
	rating = Rating.new(star_levels)
	_reset_today()


## Ouverture : l'hôtel est vide, quelques personnes cherchent déjà du travail.
func open() -> void:
	minute = OPENING
	team.first_offers()
	_plan_day(rules.opening_guests)


## À appeler avant d'abandonner une partie : chambres, clients et employés se
## référencent en boucle et ne seraient pas libérés.
func dispose() -> void:
	for g in guests:
		g.room = null
		g.table = null
	for s in staff:
		s.queue.clear()
	for room in rooms:
		room.guest = null
		room.worker = null
	for table in restaurant.tables:
		table.guest = null
	filth.active.clear()
	kids.active.clear()
	for incident in incidents.active:
		incident.room = null
		incident.worker = null
	for room in rooms:
		room.incident = null


# --- Commandes du joueur --------------------------------------------------------

## Attribue une chambre. Renvoie "" si c'est fait, sinon la raison du refus.
func assign(guest: Guest, room: Room) -> String:
	if guest.state != Guest.State.LOBBY or guest.checking_out:
		return "Ce client n'attend pas de chambre."
	if room.guest == guest:
		return ""
	if room.closed:
		return "La %d est en travaux." % room.number
	if room.guest != null:
		return "La %d est déjà prise." % room.number
	if guest.type.party_size > room.type.capacity:
		return "La %d est trop petite." % room.number
	_release_room(guest)
	guest.room = room
	room.guest = guest
	return ""


## Change de chambre un client dont la chambre a un problème.
func relocate(guest: Guest, room: Room) -> String:
	if not can_be_relocated(guest):
		return "Ce client n'a pas besoin de changer de chambre."
	if room.guest != null:
		return "La %d est déjà prise." % room.number
	if guest.type.party_size > room.type.capacity:
		return "La %d est trop petite." % room.number
	if room.state != Room.State.READY or room.blocked():
		return "La %d n'est pas prête." % room.number
	var old := guest.room
	old.guest = null
	old.state = Room.State.DIRTY
	old.needs_refresh = false
	if room.standing() < mini(guest.type.standing, old.standing()):
		guest.satisfaction -= rules.standing_penalty * 0.5
		guest.note("relogé moins bien")
	else:
		guest.satisfaction += rules.relocate_bonus
		guest.note("bien relogé")
	guest.room = room
	room.guest = guest
	room.state = Room.State.OCCUPIED
	guest.state = Guest.State.TO_ROOM
	guest.path = map.path(guest.pos, room.stay_spot())
	return ""


## Le chat arrive par la porte, affamé.
func adopt_cat() -> void:
	cat = HotelCat.new()
	cat.rng.seed = hash([day, money, "chat"])
	cat.teleport(HotelMap.ENTRANCE)
	message.emit("Le chat est là ! Clique-le pour le nourrir, chaque jour.", true)


## Appelle le chat dans le hall, ou l'envoie au service. Il y va seul.
func move_cat() -> void:
	cat.in_hall = not cat.in_hall
	cat.path = []


func can_be_relocated(guest: Guest) -> bool:
	return guest.state == Guest.State.IN_ROOM and guest.room.incident != null and not guest.room.incident.data.noise


func refuse(guest: Guest) -> void:
	if guest.state != Guest.State.LOBBY or guest.checking_out:
		return
	totals["refused"] += 1
	today["refused"] += 1
	reputation = maxf(0.0, reputation - 0.05)
	regulars.lose(self, guest)
	_send_away(guest)


## Ajoute un ordre à la file. `target` dépend de la tâche : Room, Guest,
## DiningTable, Incident ou rien. Renvoie "" si c'est fait, sinon la raison.
## C'est la main du joueur : elle passe avant ce que l'équipe a choisi seule, et
## reprend une tâche à qui ne l'a pas encore commencée.
func order(who: Staff, task: Staff.Task, target: RefCounted = null) -> String:
	var reason := order_refusal(who, task, target)
	if reason == "":
		var before := replaced(who, task, target)
		if before != null:
			_hand_over(before, who, task, target)
		_drop_own(who)
		for mine in who.queue:
			if mine.get("own", false) and mine["task"] == task and mine["target"] == target:
				# Déjà commencé de lui-même : c'est maintenant un ordre.
				mine["own"] = false
				return ""
		# Un ordre interrompt le retour au repos.
		if who.queue.is_empty():
			who.path = []
		who.queue.append({"task": task, "target": target})
	return reason


## Pourquoi cet ordre est impossible, ou "".
func order_refusal(who: Staff, task: Staff.Task, target: RefCounted = null) -> String:
	if who.absent:
		return "%s est en formation." % who.name
	if kept_orders(who).size() >= Staff.QUEUE_MAX:
		return "%s a déjà %d ordres." % [who.name, Staff.QUEUE_MAX]
	var refusal := _refusal(task, target)
	if task == Staff.Task.BREAK and who.energy > Staff.ENERGY_MAX - 5.0:
		refusal = "%s est en pleine forme." % who.name
	if refusal != "":
		return refusal
	if target != null or task == Staff.Task.COINS or task == Staff.Task.POOL:
		for s in staff:
			var i := s.find_order(task, target)
			if i >= 0 and (started(s, i) if s != who else not s.queue[i].get("own", false)):
				return "%s s'en occupe déjà." % s.name
	return ""


## Ordre du joueur, avec ce qu'il faut d'abord si la personne est autonome :
## elle va chercher seule draps, assiettes ou outils.
func ask(who: Staff, task: Staff.Task, target: RefCounted = null) -> String:
	var reason := order_refusal(who, task, target)
	if reason != "":
		return reason
	var mine := who.find_order(task, target)
	if who.auto and (mine < 0 or not started(who, mine)):
		var first := Initiative.needs(self, who, task, target)
		if Initiative.can_prepare(self, who, first, true) and kept_orders(who).size() + first.size() < Staff.QUEUE_MAX:
			for need in first:
				order(who, need)
	return order(who, task, target)


## Le travail est entamé : on ne peut plus le reprendre. Marcher ne compte pas.
func started(s: Staff, index: int) -> bool:
	if index != 0:
		return false
	var target: RefCounted = s.queue[0]["target"]
	return s.work_left > 0.0 or (target is Guest and target == serving) or (target is Request and (target as Request).fetched)


## Ce qui reste dans la file quand le joueur donne un ordre.
func kept_orders(s: Staff) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in s.queue.size():
		if started(s, i) or not s.queue[i].get("own", false):
			out.append(s.queue[i])
	return out


## Celui à qui cet ordre reprendrait la tâche, ou null.
func replaced(who: Staff, task: Staff.Task, target: RefCounted) -> Staff:
	for s in staff:
		var i := s.find_order(task, target)
		if s == who or i < 0 or started(s, i):
			continue
		if target != null or task == Staff.Task.COINS or task == Staff.Task.POOL or (task in Initiative.ALONE and s.queue[i].get("own", false)):
			return s
	return null


## Il laisse la place et choisit tout de suite autre chose.
func _hand_over(s: Staff, to: Staff, task: Staff.Task, target: RefCounted) -> void:
	var i := s.find_order(task, target)
	if s.queue[i].get("own", false):
		_drop_own(s)
	else:
		cancel_order(s, i)
	s.idle = rules.initiative_minutes
	message.emit("%s prend la place de %s." % [to.name, s.name], false)


## Oublie ce que la personne avait choisi seule et pas encore commencé.
func _drop_own(s: Staff) -> void:
	for i in range(s.queue.size() - 1, -1, -1):
		if s.queue[i].get("own", false) and not started(s, i):
			cancel_order(s, i)


func set_auto(who: Staff, value: bool) -> void:
	who.auto = value
	who.idle = rules.initiative_minutes
	if not value:
		_drop_own(who)


func _refusal(task: Staff.Task, target: RefCounted) -> String:
	match task:
		Staff.Task.CLEAN:
			if target == null or not (target as Room).can_be_cleaned():
				return "Rien à faire dans cette chambre."
			if (target as Room).closed:
				return "La %d est en travaux." % (target as Room).number
			if (target as Room).blocked():
				return "Il faut d'abord réparer la %d." % (target as Room).number
		Staff.Task.SERVE:
			if target == null or not can_be_served(target as Guest):
				return "Ce client ne peut pas encore être servi."
		Staff.Task.FEED:
			if target == null or not Restaurant.can_be_fed(target as Guest):
				return "Ce client n'attend pas de repas."
		Staff.Task.CLEAR:
			if target == null or not (target as DiningTable).dirty:
				return "Cette table n'est pas à débarrasser."
		Staff.Task.REPAIR:
			if target == null or not incidents.active.has(target as Incident):
				return "Rien à réparer ici."
		Staff.Task.PILLOW, Staff.Task.TAXI, Staff.Task.WAKE:
			var r := target as Request
			if r == null or not requests.active.has(r):
				return "Ce client n'attend plus rien."
			if not r.open(minute):
				return "Pas avant %s." % clock(r.from)
		Staff.Task.DRINK:
			if target == null or not Leisure.waits_for_drink(target as Guest):
				return "Ce client n'attend pas de verre."
		Staff.Task.COINS:
			if leisure.coins == 0:
				return "Rien à relever dans les machines."
		Staff.Task.MOP:
			if target == null or not filth.active.has(target as Mess):
				return "C'est déjà propre."
		Staff.Task.KID:
			if target == null or not kids.active.has(target as Kid) or not (target as Kid).stoppable():
				return "Trop tard, il est reparti."
		Staff.Task.POOL:
			if not shop.has(&"pool") or leisure.pool_dirt <= 0.0:
				return "L'eau est claire."
		Staff.Task.CAT:
			if cat == null or cat.fed:
				return "Le chat a déjà mangé aujourd'hui."
	return ""


## Départ à encaisser, ou arrivée dont la chambre est prête.
func can_be_served(g: Guest) -> bool:
	if g.state != Guest.State.LOBBY:
		return false
	return g.checking_out or (g.room != null and g.room.state == Room.State.READY and not g.room.blocked())


func cancel_order(who: Staff, index: int) -> void:
	if index < 0 or index >= who.queue.size():
		return
	if index == 0:
		_end_order(who)
	else:
		who.queue.remove_at(index)


# --- Lecture --------------------------------------------------------------------

## Dans l'ordre d'arrivée. Tant que l'équipe est trop petite, la dernière
## personne arrivée tient lieu des suivantes.
func receptionist() -> Staff:
	return staff[0]


func housekeeper() -> Staff:
	return staff[mini(1, staff.size() - 1)]


func cook() -> Staff:
	return staff[mini(2, staff.size() - 1)]


## La chambre construite à cet emplacement, ou null.
func room_at(lot: int) -> Room:
	for room in rooms:
		if room.index == lot:
			return room
	return null


## Parures dans tout l'hôtel : ce total ne doit jamais changer.
func linen_total() -> int:
	var total := rooms.size() + shelf + dirty_bin + washer.load_count + dryer.load_count
	for s in staff:
		total += s.clean_linen + s.dirty_linen
	return total


## Clients qui ont réservé et ne sont pas encore là. Les autres surprennent.
func expected_guests() -> Array[Guest]:
	return guests.filter(func(g: Guest) -> bool: return g.state == Guest.State.EXPECTED and not g.surprise)


## Clients arrivés qui n'ont pas encore de chambre.
func unassigned_guests() -> Array[Guest]:
	return guests.filter(func(g: Guest) -> bool:
		return g.state == Guest.State.LOBBY and not g.checking_out and g.room == null)


static func clock(at_minute: float) -> String:
	var m := int(at_minute) % (24 * 60)
	@warning_ignore("integer_division")
	return "%dh%02d" % [m / 60, m % 60]


# --- Avancement -----------------------------------------------------------------

func tick(dt: float) -> void:
	while dt > 0.0 and not day_over:
		var step := minf(dt, MAX_STEP)
		dt -= step
		_step(step)


func _step(dt: float) -> void:
	minute += dt
	incidents.step(self, dt)
	kids.step(self, dt)
	works.step(self, dt)
	requests.step(self)
	if cat != null:
		cat.step(self, dt)
	if out_of_order(IncidentData.Target.WASHER) == "" and washer.tick(dt):
		message.emit("Lavage terminé.", false)
		cue.emit(&"done")
	if out_of_order(IncidentData.Target.DRYER) == "" and dryer.tick(dt):
		message.emit("Séchage terminé.", false)
		cue.emit(&"done")
	Initiative.step(self, dt)
	for s in staff:
		_step_staff(s, dt)
	for g: Guest in guests.duplicate():
		_step_guest(g, dt)
	guests = guests.filter(func(g: Guest) -> bool: return g.state != Guest.State.GONE)
	if minute >= NIGHT_END:
		_end_day()
	elif minute >= DAY_END and not night:
		_begin_night()


## Raison pour laquelle un appareil ne marche pas, ou "".
func out_of_order(target: IncidentData.Target) -> String:
	var job := works.closing(target)
	if job != null:
		return "en travaux, encore %s." % job.time_left()
	if target == IncidentData.Target.STOVE and not serves_meals():
		return "la cuisine est à restaurer (boutique, onglet Auberge)."
	return incidents.out_of_order(target)


## Faux tant que la cuisine et la salle d'un hôtel en ruine sont fermées.
func serves_meals() -> bool:
	return Restoration.done(self, &"kitchen")


# --- Personnel ------------------------------------------------------------------

func _step_staff(s: Staff, dt: float) -> void:
	if s.absent:
		return
	if s.moving():
		s.advance(dt * s.speed(rules) / (rules.minutes_per_tile * s.character.walk_time))
		_tire(s, dt)
		return
	if s.work_left > 0.0:
		if s.on_break():
			s.energy = minf(Staff.ENERGY_MAX, s.energy + minf(dt, s.work_left) * rules.break_energy / rules.break_minutes)
		else:
			_tire(s, dt)
		s.work_left = maxf(0.0, s.work_left - dt)
		var room := s.queue[0]["target"] as Room
		if room != null:
			room.progress = 1.0 - s.work_left / s.work_total
		if s.work_left == 0.0:
			_finish_work(s)
		return
	if s.queue.is_empty():
		if night:
			if _go(s, s.home, "va se reposer"):
				s.status = "se repose"
				s.energy = minf(Staff.ENERGY_MAX, s.energy + dt * rules.night_energy / (NIGHT_END - DAY_END))
			return
		s.status = "à l'accueil" if s.at_desk() else "attend"
		return
	match s.queue[0]["task"]:
		Staff.Task.CLEAN:
			_step_clean(s, s.queue[0]["target"])
		Staff.Task.TAKE:
			_step_take(s)
		Staff.Task.DROP:
			_step_drop(s)
		Staff.Task.WASHER:
			_step_washer(s)
		Staff.Task.DRYER:
			_step_dryer(s)
		Staff.Task.DESK:
			if _go(s, _desk_spot(s), "va à l'accueil"):
				s.facing = Vector2.DOWN
				_end_order(s)
		Staff.Task.SERVE:
			_step_serve(s, s.queue[0]["target"])
		Staff.Task.COOK:
			_step_cook(s)
		Staff.Task.PLATES:
			_step_plates(s)
		Staff.Task.FEED:
			_step_feed(s, s.queue[0]["target"])
		Staff.Task.TOOLS:
			_step_tools(s)
		Staff.Task.REPAIR:
			_step_repair(s, s.queue[0]["target"])
		Staff.Task.CLEAR:
			_step_clear(s, s.queue[0]["target"])
		Staff.Task.BREAK:
			_step_break(s)
		Staff.Task.TRASH:
			_step_trash(s)
		Staff.Task.PILLOW:
			_step_pillow(s, s.queue[0]["target"])
		Staff.Task.WAKE:
			_step_wake(s, s.queue[0]["target"])
		Staff.Task.TAXI:
			_step_taxi(s, s.queue[0]["target"])
		Staff.Task.CAT:
			_step_cat(s)
		Staff.Task.MOP:
			_step_mop(s, s.queue[0]["target"])
		Staff.Task.KID:
			_step_kid(s, s.queue[0]["target"])
		Staff.Task.POOL:
			if leisure.pool_dirt <= 0.0:
				_end_order(s)
			elif _go(s, HotelMap.POOL_SPOT, "va à la piscine"):
				_work(s, rules.pool_minutes, "traite l'eau")
		Staff.Task.DRINK:
			_step_drink(s, s.queue[0]["target"])
		Staff.Task.COINS:
			if leisure.coins == 0:
				_end_order(s)
			elif _go(s, Leisure.COINS_SPOT, "va aux machines"):
				_work(s, rules.coins_minutes, "relève les pièces")


func _tire(s: Staff, dt: float) -> void:
	var before := s.energy
	s.energy = maxf(0.0, s.energy - dt * rules.fatigue_per_minute * s.character.fatigue)
	if before >= rules.tired_below and s.tired(rules) and not s.auto:
		message.emit("%s fatigue et ralentit : une pause café ?" % s.name, true)


## Une personne à la fois devant la machine à café.
func _step_break(s: Staff) -> void:
	if staff.any(func(o: Staff) -> bool: return o != s and o.on_break()):
		s.status = "attend le café"
	elif _go(s, HotelMap.COFFEE_SPOT, "va au café"):
		s.facing = Vector2.DOWN
		_work(s, rules.break_minutes, "fait une pause")


## Envoie l'employé vers une case. Vrai s'il y est déjà.
func _go(s: Staff, cell: Vector2i, status: String) -> bool:
	if s.at(cell):
		return true
	s.status = status
	s.path = map.path(s.pos, cell)
	return false


func _work(s: Staff, minutes: float, status: String) -> void:
	s.status = status
	s.work_left = s.duration(minutes, s.queue[0]["task"], rules)
	s.work_total = s.work_left


func _fail(s: Staff, text: String) -> void:
	if s.queue[0].get("own", false):
		# Son idée ne marche plus : il en cherche une autre, sans déranger.
		_drop_own(s)
		return
	message.emit("%s : %s" % [s.name, text], true)
	cue.emit(&"error")
	_end_order(s)


func _end_order(s: Staff) -> void:
	var order_done: Dictionary = s.queue.pop_front()
	var room := order_done["target"] as Room
	if room != null and room.worker == s:
		room.worker = null
		room.progress = 0.0
	# Service interrompu : le client retourne attendre dans le hall.
	var incident := order_done["target"] as Incident
	if incident != null and incident.worker == s:
		incident.worker = null
	var request := order_done["target"] as Request
	if request != null:
		request.fetched = false
	var guest := order_done["target"] as Guest
	if guest != null and guest == serving:
		serving = null
		if guest.state == Guest.State.AT_DESK:
			_join_lobby(guest)
	s.path = []
	s.work_left = 0.0


func _step_take(s: Staff) -> void:
	if s.clean_linen >= rules.carry_clean:
		_fail(s, "porte déjà %d parures." % s.clean_linen)
	elif shelf == 0:
		_fail(s, "plus une parure propre !")
	elif _go(s, HotelMap.SHELF_SPOT, "prend des draps"):
		var taken := mini(rules.carry_clean - s.clean_linen, shelf)
		s.clean_linen += taken
		shelf -= taken
		_end_order(s)


func _step_drop(s: Staff) -> void:
	if s.dirty_linen == 0:
		_fail(s, "ne porte pas de linge sale.")
	elif _go(s, HotelMap.BIN_SPOT, "dépose le linge"):
		dirty_bin += s.dirty_linen
		s.dirty_linen = 0
		_end_order(s)


## Première place libre derrière le comptoir.
func _desk_spot(s: Staff) -> Vector2i:
	if s.at_desk():
		return Vector2i(s.pos.round())
	for spot in HotelMap.DESK_STAFF:
		if not staff.any(func(o: Staff) -> bool:
			return o != s and (o.at(spot) or (o.moving() and o.path[-1] == spot))):
			return spot
	return HotelMap.DESK_STAFF[0]


func _step_serve(s: Staff, g: Guest) -> void:
	if g != serving and not can_be_served(g):
		_end_order(s)
		return
	if not _go(s, _desk_spot(s), "va à l'accueil"):
		return
	s.facing = Vector2.DOWN
	if serving == null:
		serving = g
		g.state = Guest.State.AT_DESK
		g.spot = -1
		g.path = map.path(g.pos, HotelMap.DESK_GUEST)
		s.status = "appelle le client"
	elif serving == g and not g.moving():
		_work(s, rules.desk_minutes, "encaisse" if g.checking_out else "remet la clé")


func _step_clean(s: Staff, room: Room) -> void:
	if not room.can_be_cleaned():
		_end_order(s)
	elif room.blocked():
		_fail(s, "la %d est en travaux." % room.number if room.closed else "il faut d'abord réparer la %d." % room.number)
	elif s.clean_linen == 0:
		_fail(s, "il me faut des draps, clique l'étagère.")
	elif s.dirty_linen >= rules.carry_dirty:
		_fail(s, "trop de linge sale, clique le bac.")
	elif _go(s, room.work_spot(), "va à la %d" % room.number):
		room.worker = s
		room.progress = 0.0
		if room.state == Room.State.DIRTY:
			_work(s, rules.clean_minutes, "fait la %d" % room.number)
		else:
			_work(s, rules.refresh_minutes, "rafraîchit la %d" % room.number)


func _step_washer(s: Staff) -> void:
	if _broken(s, IncidentData.Target.WASHER):
		return
	if washer.running():
		if washer.minutes_left > MACHINE_WAIT:
			_fail(s, "le lave-linge tourne encore.")
		elif _go(s, HotelMap.WASHER_SPOT, "va au lave-linge"):
			s.status = "attend la machine"
	elif washer.empty() and dirty_bin == 0:
		_fail(s, "le bac de linge sale est vide.")
	elif washer.done() and not dryer.empty():
		_fail(s, "le sèche-linge est encore plein.")
	elif _go(s, HotelMap.WASHER_SPOT, "va au lave-linge"):
		_work(s, rules.laundry_minutes, "vide le lave-linge" if washer.done() else "lance une lessive")


func _step_dryer(s: Staff) -> void:
	if _broken(s, IncidentData.Target.DRYER):
		return
	if dryer.empty():
		_fail(s, "le sèche-linge est vide.")
	elif dryer.minutes_left > MACHINE_WAIT:
		_fail(s, "le sèche-linge tourne encore.")
	elif _go(s, HotelMap.DRYER_SPOT, "va au sèche-linge"):
		if dryer.running():
			s.status = "attend la machine"
		else:
			_work(s, rules.laundry_minutes, "range les draps")


## Abandonne l'ordre si l'appareil ne marche pas.
func _broken(s: Staff, target: IncidentData.Target) -> bool:
	var reason := out_of_order(target)
	if reason != "":
		_fail(s, reason)
	return reason != ""


# --- Réparations ------------------------------------------------------------------

func _step_tools(s: Staff) -> void:
	if not s.has_tools and staff.any(func(o: Staff) -> bool: return o.has_tools):
		_fail(s, "quelqu'un d'autre a déjà les outils.")
	elif _go(s, HotelMap.TOOLS_SPOT, "va aux outils"):
		s.has_tools = not s.has_tools
		_end_order(s)


func tools_available() -> bool:
	return not staff.any(func(s: Staff) -> bool: return s.has_tools)


func _step_repair(s: Staff, incident: Incident) -> void:
	if not incidents.active.has(incident):
		_end_order(s)
	elif incident.data.needs_tools and not s.has_tools:
		_fail(s, "il me faut les outils, clique la caisse.")
	else:
		# La souris s'immobilise quand on la poursuit.
		incident.worker = s
		incident.path = []
		if _go(s, incident.spot(), "va réparer" if incident.data.needs_tools else "s'en occupe"):
			_work(s, incident.data.work_minutes, "répare" if incident.data.needs_tools else "s'en occupe")


# --- Repas ------------------------------------------------------------------------

func _step_cook(s: Staff) -> void:
	if _broken(s, IncidentData.Target.STOVE):
		return
	if restaurant.plates + rules.plates_per_batch > rules.pass_capacity:
		_fail(s, "le passe est déjà plein d'assiettes.")
	elif _go(s, HotelMap.STOVE_SPOT, "va cuisiner"):
		_work(s, rules.cook_minutes, "cuisine")


func _step_plates(s: Staff) -> void:
	if s.dirty_linen > 0:
		_fail(s, "je pose d'abord le linge sale au bac.")
	elif s.plates >= rules.carry_plates:
		_fail(s, "porte déjà %d assiettes." % s.plates)
	elif restaurant.plates == 0:
		_fail(s, "aucune assiette prête, il faut cuisiner.")
	elif _go(s, HotelMap.PASS_SPOT, "va au passe"):
		var taken := mini(rules.carry_plates - s.plates, restaurant.plates)
		s.plates += taken
		restaurant.plates -= taken
		_end_order(s)


## Ce qui est jeté disparaît pour de bon.
func _step_trash(s: Staff) -> void:
	if s.plates == 0:
		_fail(s, "rien à jeter.")
	elif _go(s, HotelMap.TRASH_SPOT, "va à la poubelle"):
		message.emit("%s a jeté %d assiette(s)." % [s.name, s.plates], false)
		cue.emit(&"clean")
		s.plates = 0
		_end_order(s)


func _step_feed(s: Staff, g: Guest) -> void:
	if not Restaurant.can_be_fed(g):
		_end_order(s)
	elif s.plates == 0:
		_fail(s, "il me faut une assiette, clique le passe.")
	elif _go(s, g.table.serve_spot() if g.table != null else g.room.work_spot(), "sert %s" % ("à table" if g.table != null else "la %d" % g.room.number)):
		s.plates -= 1
		restaurant.feed(self, g)
		_end_order(s)


func _step_drink(s: Staff, g: Guest) -> void:
	if not Leisure.waits_for_drink(g):
		_end_order(s)
	elif _go(s, Leisure.BAR_STAFF[g.fun_spot], "va au bar"):
		s.facing = Vector2.DOWN
		_work(s, rules.drink_minutes, "prépare un verre")


func _step_clear(s: Staff, table: DiningTable) -> void:
	if not table.dirty:
		_end_order(s)
	elif _go(s, table.serve_spot(), "va à la table %d" % (table.index + 1)):
		_work(s, rules.clear_minutes, "débarrasse")


# --- Demandes et chat -------------------------------------------------------------

## Par l'étagère, puis jusqu'à la chambre.
func _step_pillow(s: Staff, r: Request) -> void:
	if not requests.active.has(r):
		_end_order(s)
	elif not r.fetched:
		r.fetched = _go(s, HotelMap.SHELF_SPOT, "prend un oreiller")
	elif _go(s, _door_of(r), "porte un oreiller"):
		requests.finish(self, r)
		_end_order(s)


func _step_wake(s: Staff, r: Request) -> void:
	if not requests.active.has(r):
		_end_order(s)
	elif _go(s, _door_of(r), "va réveiller la %d" % r.room_number):
		requests.finish(self, r)
		_end_order(s)


## Le client a pu changer de chambre depuis sa demande.
func _door_of(r: Request) -> Vector2i:
	return r.guest.room.work_spot() if r.guest.room != null else HotelMap.DESK_GUEST


func _step_taxi(s: Staff, r: Request) -> void:
	if not requests.active.has(r):
		_end_order(s)
	elif _go(s, _desk_spot(s), "va à l'accueil"):
		s.facing = Vector2.DOWN
		_work(s, rules.desk_minutes, "appelle un taxi")


func _step_cat(s: Staff) -> void:
	if cat.fed:
		_end_order(s)
		return
	cat.held = true
	if _go(s, Vector2i(cat.pos.round()), "va nourrir le chat"):
		_work(s, rules.cat_minutes, "nourrit le chat")


func _step_mop(s: Staff, mess: Mess) -> void:
	if not filth.active.has(mess):
		_end_order(s)
	elif _go(s, mess.cell, "va nettoyer"):
		_work(s, Mess.MINUTES[mess.kind] * rules.mop_time, "nettoie le sol")


## On le rejoint, où qu'il soit : l'arrêter est immédiat.
func _step_kid(s: Staff, kid: Kid) -> void:
	if not kids.active.has(kid) or not kid.stoppable():
		_end_order(s)
	elif s.pos.distance_to(kid.pos) <= 1.5:
		kids.catch_kid(self, kid)
		_end_order(s)
	else:
		_go(s, Vector2i(kid.pos.round()), "court après un enfant")


func _finish_work(s: Staff) -> void:
	match s.queue[0]["task"]:
		Staff.Task.CLEAN:
			var room: Room = s.queue[0]["target"]
			s.clean_linen -= 1
			s.dirty_linen += 1
			cue.emit(&"clean")
			if room.state == Room.State.DIRTY:
				room.state = Room.State.READY
				room.care = s.character.clean_bonus
			else:
				room.guest.satisfaction += s.character.clean_bonus
				room.needs_refresh = false
				room.guest.satisfaction += rules.refresh_bonus
				room.guest.note("chambre refaite chaque jour")
		Staff.Task.WASHER:
			if washer.done():
				dryer.start(washer.load_count, rules.dry_minutes)
				washer.load_count = 0
			elif dirty_bin > 0:
				var count := mini(rules.machine_capacity, dirty_bin)
				dirty_bin -= count
				washer.start(count, rules.wash_minutes)
				money -= rules.wash_cost
				today["laundry"] += rules.wash_cost
		Staff.Task.DRYER:
			shelf += dryer.load_count
			dryer.load_count = 0
		Staff.Task.SERVE:
			(s.queue[0]["target"] as Guest).satisfaction += s.character.desk_bonus
			_finish_service(s.queue[0]["target"])
		Staff.Task.COOK:
			restaurant.plates += rules.plates_per_batch
			cue.emit(&"plate")
			var cost := rules.plate_cost * rules.plates_per_batch
			money -= cost
			today["food"] += cost
		Staff.Task.CLEAR:
			(s.queue[0]["target"] as DiningTable).dirty = false
		Staff.Task.TAXI:
			if requests.active.has(s.queue[0]["target"]):
				requests.finish(self, s.queue[0]["target"])
		Staff.Task.CAT:
			cat.fed = true
			money -= rules.cat_food
			today["food"] += rules.cat_food
			add_record("cat_days")
			cue.emit(&"plate")
		Staff.Task.DRINK:
			if Leisure.waits_for_drink(s.queue[0]["target"]):
				leisure.serve(self, s.queue[0]["target"])
		Staff.Task.COINS:
			leisure.collect(self)
		Staff.Task.MOP:
			filth.clean(self, s.queue[0]["target"])
		Staff.Task.POOL:
			leisure.treat_pool(self)
		Staff.Task.REPAIR:
			incidents.fix(self, s.queue[0]["target"])
	_end_order(s)


# --- Comptoir -------------------------------------------------------------------

func _finish_service(g: Guest) -> void:
	serving = null
	if g.checking_out:
		add_record("served")
		_leave_review(g)
		_walk_out(g)
	else:
		_check_in(g)
		g.state = Guest.State.TO_ROOM
		g.path = map.path(g.pos, g.room.stay_spot())


func _check_in(g: Guest) -> void:
	g.room.state = Room.State.OCCUPIED
	restaurant.plan_dinner(self, g)
	leisure.plan(self, g)
	regulars.check_room(self, g)
	g.satisfaction += rules.welcome
	var gap := g.room.standing() - g.type.standing
	if gap < 0:
		g.satisfaction += gap * rules.standing_penalty
		g.note("chambre trop modeste")
	else:
		g.satisfaction += rules.standing_bonus
		g.note("chambre bien choisie")
	if g.room.care > 0.0:
		g.satisfaction += g.room.care
		g.note("chambre impeccable")
		g.room.care = 0.0
	for u in g.room.upgrades:
		g.satisfaction += u.satisfaction
		if u.guest_note != "":
			g.note(u.guest_note)


# --- Clients --------------------------------------------------------------------

func _step_guest(g: Guest, dt: float) -> void:
	if g.moving():
		filth.walk(self, g)
		g.advance(dt / rules.minutes_per_tile)
		return
	g.strolling = false
	match g.state:
		Guest.State.EXPECTED:
			if minute >= g.arrival_minute:
				g.teleport(HotelMap.ENTRANCE)
				_join_lobby(g)
				message.emit(("%s, sans réservation : %d nuit(s)." if g.surprise else "%s : %d nuit(s).") % [g.title(), g.nights], g.surprise)
				cue.emit(&"arrival")
		Guest.State.LOBBY:
			# Au comptoir (AT_DESK), le client ne s'impatiente plus.
			if cat != null:
				cat.meet(self, g, dt)
			_wait(g, dt * rules.hall_wait * (rules.cat_patience if cat != null and cat.soothes() and not g.allergic else 1.0))
		Guest.State.TO_ROOM:
			g.state = Guest.State.IN_ROOM
			if g.room.needs_refresh and g.room.worker == null:
				_miss_refresh(g)
		Guest.State.TO_TABLE:
			g.state = Guest.State.AT_TABLE
			g.facing = Vector2.LEFT
		Guest.State.AT_TABLE:
			restaurant.step(self, g, dt)
		Guest.State.IN_ROOM:
			if restaurant.step(self, g, dt) or night:
				return
			if g.checkout_minute >= 0.0 and minute >= g.checkout_minute:
				_start_checkout(g)
			elif g.out_minute >= 0.0 and minute >= g.out_minute:
				g.out_minute = -1.0
				g.state = Guest.State.GOING_OUT
				g.room.needs_refresh = true
				g.path = map.path(g.pos, HotelMap.ENTRANCE)
			else:
				leisure.leave_room(self, g)
		Guest.State.TO_FUN:
			leisure.arrive(self, g)
		Guest.State.AT_FUN:
			leisure.step(self, g, dt)
		Guest.State.GOING_OUT:
			g.state = Guest.State.OUT
		Guest.State.OUT:
			if minute >= g.back_minute:
				restaurant.plan_dinner(self, g)
				leisure.plan(self, g)
				g.state = Guest.State.TO_ROOM
				g.path = map.path(g.pos, g.room.stay_spot())
		Guest.State.LEAVING:
			g.state = Guest.State.GONE


func _join_lobby(g: Guest) -> void:
	g.state = Guest.State.LOBBY
	g.spot = -1
	var taken := guests.map(func(o: Guest) -> int: return o.spot)
	for i in HotelMap.LOBBY_SPOTS.size():
		if not taken.has(i):
			g.spot = i
			break
	var cell := HotelMap.LOBBY_SPOTS[g.spot] if g.spot >= 0 else Vector2i(2, 6)
	g.path = map.path(g.pos, cell)


func _wait(g: Guest, dt: float) -> void:
	g.waited += dt
	if g.waited > rules.free_wait:
		g.satisfaction -= rules.wait_penalty * dt
		g.note("trop d'attente")
	if g.waited < g.patience:
		return
	if g.checking_out:
		message.emit("%s : clés jetées sur le comptoir !" % g.title(), true)
		_leave_review(g)
		_walk_out(g)
	else:
		_lose(g)
		_send_away(g)


## Client parti sans avoir eu de chambre.
func _lose(g: Guest) -> void:
	message.emit("Client perdu (%s), lassé d'attendre !" % g.title(), true)
	regulars.lose(self, g)
	cue.emit(&"lost")
	today["lost"] += 1
	totals["lost"] += 1
	reputation = lerpf(reputation, 1.0, 0.1)


func _send_away(g: Guest) -> void:
	_release_room(g)
	_walk_out(g)


func _walk_out(g: Guest) -> void:
	g.spot = -1
	g.room = null
	g.state = Guest.State.LEAVING
	g.path = map.path(g.pos, HotelMap.ENTRANCE)


func _release_room(g: Guest) -> void:
	if g.room != null and g.room.guest == g:
		g.room.guest = null
	g.room = null


func _start_checkout(g: Guest) -> void:
	g.checkout_minute = -1.0
	g.checking_out = true
	g.room.state = Room.State.DIRTY
	g.room.needs_refresh = false
	g.last_room = g.room.number
	_release_room(g)
	g.waited = 0.0
	_join_lobby(g)


func _miss_refresh(g: Guest) -> void:
	g.room.needs_refresh = false
	g.satisfaction -= rules.refresh_penalty
	g.note("ménage pas fait")


## Le client règle toutes ses nuits d'un coup.
func _pay(g: Guest) -> void:
	money += g.bill
	today["income"] += g.bill
	g.bill = 0


## Notes que les clients présents régleront à leur départ.
func open_bills() -> int:
	return guests.reduce(func(sum: int, g: Guest) -> int: return sum + g.bill, 0)


## Dernière étape du séjour : la note, puis l'avis.
func _leave_review(g: Guest) -> void:
	requests.close(self, g)
	g.bill += regulars.settle(self, g)
	var paid := g.bill
	_pay(g)
	g.satisfaction = clampf(g.satisfaction, 0.0, 100.0)
	g.stars = clampi(roundi(g.satisfaction / 20.0), 1, 5)
	reputation = lerpf(reputation, float(g.stars), rules.critic_weight if g.critic else 0.15)
	totals["reviews"] += 1
	totals["stars"] += g.stars
	if g.stars >= 4:
		rating.happy += 1
		money += rules.tip_jar
		today["income"] += rules.tip_jar
	if g.critic:
		records["critic"] = maxi(record("critic"), g.stars)
	today["reviews"].append({"title": "CRITIQUE" if g.critic else g.title(), "stars": g.stars, "notes": g.notes.duplicate()})
	message.emit("%s : +%d €, %d étoile(s)" % ["C'était le critique" if g.critic else g.title(), paid, g.stars], g.critic)
	regulars.after_stay(self, g, g.last_room)
	cue.emit(&"coin")


# --- Jours et nuits ---------------------------------------------------------------

func _reset_today() -> void:
	today = {"income": 0, "laundry": 0, "lost": 0, "refused": 0, "noise": 0, "food": 0, "repairs": 0, "fixed": 0, "meals": 0, "meals_missed": 0, "drinks": 0, "coins": 0, "costs": 0, "invested": 0, "promoted": false, "reviews": []}


## Installe directement un client dans une chambre.
func _settle(g: Guest, room: Room) -> void:
	g.satisfaction = rules.base_satisfaction
	g.nights_left = 0
	g.bill = g.stay_price(room)
	g.room = room
	g.state = Guest.State.IN_ROOM
	g.teleport(room.stay_spot())
	room.guest = g
	room.state = Room.State.OCCUPIED
	guests.append(g)


## Départs, sorties et arrivées de la journée, au plus `most` arrivées.
func _plan_day(most: int = Room.LOTS) -> void:
	var free: Array[Room] = []
	for room in rooms:
		# Une chambre en travaux compte si elle rouvre avant l'après-midi.
		if room.guest == null and (not room.closed or works.on_room(room).left < 8.0 * 60.0):
			free.append(room)
	for g in guests:
		restaurant.plan_breakfast(self, g)
		if g.nights_left <= 0:
			g.checkout_minute = rng.randf_range(7.5 * 60.0, 10.5 * 60.0)
			# Celui qui aime nos repas ne part pas sans son petit-déjeuner.
			if g.meal == Guest.Meal.PLANNED and g.regular != null and g.regular.wish == Regular.Wish.MEALS:
				g.checkout_minute = maxf(g.checkout_minute, g.meal_minute)
			free.append(g.room)
		else:
			g.out_minute = rng.randf_range(9.0 * 60.0, 10.5 * 60.0)
			g.back_minute = rng.randf_range(16.0 * 60.0, 18.0 * 60.0)
		leisure.plan_morning(self, g)
	free.sort_custom(func(a: Room, b: Room) -> bool: return a.type.capacity < b.type.capacity)
	# Un hôtel plus grand attire plus de monde.
	var appeal := 1.0 if Restoration.done(self, &"facade") else rules.facade_demand
	var demand := roundi(appeal * reputation * rooms.size() / float(Room.PER_WING))
	var count := mini(mini(free.size(), most), demand + rng.randi_range(1, 2))
	var arrivals: Array[Guest] = []
	var back := regulars.returning(self, free)
	for i in count:
		var type := back[i].type if i < back.size() else _pick_type(free)
		if type == null:
			break
		var g := Guest.new(type)
		if i < back.size():
			g.regular = back[i]
		_expect_more(g)
		# Ceux de l'ouverture repartent le lendemain : le premier argent rentre vite.
		g.nights = rng.randi_range(1, type.max_nights if most == Room.LOTS else 1)
		g.nights_left = g.nights
		g.arrival_minute = rng.randf_range(11.0 * 60.0, 18.5 * 60.0)
		arrivals.append(g)
	if day >= 2:
		_plan_walk_ins(arrivals)
	arrivals.sort_custom(func(a: Guest, b: Guest) -> bool: return a.arrival_minute < b.arrival_minute)
	guests.append_array(arrivals)
	if cat != null:
		cat.fed = false
		for g in arrivals:
			g.allergic = cat.rng.randf() < rules.allergy_chance
	requests.plan_day(self)
	incidents.plan_day(day)
	if day >= 2 and not Restoration.done(self, &"roof"):
		incidents.plan_rain(rules.roof_leak_chance)
	# Un critique est toujours un inconnu.
	var strangers := arrivals.filter(func(g: Guest) -> bool: return g.regular == null)
	critic_today = day >= 2 and not strangers.is_empty() and incidents.rng.randf() < rules.critic_chance
	if critic_today:
		strangers[incidents.rng.randi_range(0, strangers.size() - 1)].critic = true
		message.emit("Un critique incognito arrive aujourd'hui...", true)


## Certains n'ont pas réservé, et viennent parfois plus tard. Les habitués
## préviennent toujours. Tirage à part : le reste de la journée ne change pas.
func _plan_walk_ins(arrivals: Array[Guest]) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([rng.state, day, "improviste"])
	@warning_ignore("integer_division")
	var left := arrivals.size() / 2
	for g in arrivals:
		if left > 0 and g.regular == null and luck.randf() < rules.walk_in_chance:
			left -= 1
			g.surprise = true
			g.arrival_minute = luck.randf_range(11.0 * 60.0, 20.0 * 60.0)


## Plus l'hôtel a d'étoiles, plus le client paie, et plus il est exigeant.
func _expect_more(g: Guest) -> void:
	var extra := rating.stars - 1
	g.satisfaction = rules.base_satisfaction - rules.star_demands * extra
	g.patience = g.type.patience * (1.0 - rules.star_hurry * extra)
	g.extra_fee = star_fee()


## Tire un type de client et retire de `free` la plus petite chambre qui lui
## va : on ne fait jamais venir un groupe impossible à loger.
func _pick_type(free: Array[Room]) -> GuestTypeData:
	var options: Array[GuestTypeData] = []
	var weights := PackedFloat32Array()
	for type in guest_types:
		if rating.unlocked(type.stars) and free.any(func(r: Room) -> bool: return r.type.capacity >= type.party_size):
			options.append(type)
			weights.append(type.spawn_weight * (rules.family_rate if type.kids else 1.0))
	if options.is_empty():
		return null
	var picked := options[rng.rand_weighted(weights)]
	for i in free.size():
		if free[i].type.capacity >= picked.party_size:
			free.remove_at(i)
			break
	return picked


## 22 h : le hall et le restaurant ferment, tout le monde va dormir. L'équipe
## finit ses ordres, puis se repose.
func _begin_night() -> void:
	night = true
	restaurant.close(self)
	leisure.close(self)
	kids.close()
	requests.evening(self)
	filth.evening(self)
	_send_to_bed()
	if rooms.all(func(r: Room) -> bool: return r.guest != null):
		add_record("full")
	for g in guests:
		g.calmed = false
	incidents.plan_night(self)
	cue.emit(&"evening")
	night_started.emit()


func _send_to_bed() -> void:
	serving = null
	for g: Guest in guests.duplicate():
		_put_to_bed(g)
	guests = guests.filter(func(g: Guest) -> bool: return g.state == Guest.State.IN_ROOM)
	# Plus personne à servir : ces ordres n'ont plus d'objet.
	for s in staff:
		for i in range(s.queue.size() - 1, -1, -1):
			if s.queue[i]["task"] in [Staff.Task.SERVE, Staff.Task.FEED, Staff.Task.CLEAR, Staff.Task.DRINK]:
				cancel_order(s, i)


## Saute ce qui reste de la nuit, sans événement : l'équipe range et dort.
func _sleep_through() -> void:
	incidents.planned.clear()
	for s in staff:
		if not s.absent:
			drop_everything(s)
			s.teleport(s.home)
			s.energy = minf(Staff.ENERGY_MAX, s.energy + rules.night_energy)
	if out_of_order(IncidentData.Target.WASHER) == "":
		washer.minutes_left = 0.0
	if out_of_order(IncidentData.Target.DRYER) == "":
		dryer.minutes_left = 0.0
	works.step(self, NIGHT_END - DAY_END)
	minute = NIGHT_END


## 7 h : nuits à payer, charges, étoiles et bilan.
func _end_day() -> void:
	if not night:
		_begin_night()
		_sleep_through()
	# Un réveil encore attendu est raté.
	for r: Request in requests.active.duplicate():
		requests.miss(self, r)
	day_over = true
	_send_to_bed()
	for room in rooms:
		room.bad_night = false
	for g in guests:
		g.bill += g.stay_price(g.room)
		g.nights_left -= 1
		if g.needs_quiet() and _noisy_neighbour(g.room):
			regulars.disappoint(self, g, Regular.Wish.QUIET)
			g.satisfaction -= rules.noise_penalty
			g.note("voisins bruyants")
			today["noise"] += 1
			g.room.bad_night = true
	for s in staff:
		for i in range(s.queue.size() - 1, -1, -1):
			var incident := s.queue[i]["target"] as Incident
			if incident != null and incident.data.noise:
				cancel_order(s, i)
	incidents.night(self)
	today["costs"] = daily_costs()
	money -= today["costs"]
	if money < 0:
		records["in_red"] = 1
	# Une journée sans aucun départ ne prouve rien.
	if today["lost"] + today["refused"] > 0:
		records["streak"] = 0
	elif not today["reviews"].is_empty():
		add_record("streak")
	_close_week()
	today["promoted"] = rating.close_day(self)
	Restoration.check(self)
	team.new_offers(self)
	day_ended.emit(report())


## Annule les ordres et range ce que la personne porte.
func drop_everything(s: Staff) -> void:
	while not s.queue.is_empty():
		cancel_order(s, 0)
	s.path = []
	dirty_bin += s.dirty_linen
	shelf += s.clean_linen
	s.dirty_linen = 0
	s.clean_linen = 0
	s.plates = 0
	s.has_tools = false
	s.status = ""


## Un meuble a pu apparaître : personne ne reste coincé dedans.
func step_aside() -> void:
	for s in staff:
		if map.blocked(Vector2i(s.pos.round())):
			s.teleport(s.home)
			s.work_left = 0.0
		elif s.path.any(map.blocked):
			# Son ordre recalculera le chemin.
			s.path = []


# --- Événements de nuit -----------------------------------------------------------

## Un voyageur sonne, s'il reste une chambre prête pour lui.
func late_arrival() -> void:
	var free := rooms.filter(func(r: Room) -> bool: return r.guest == null and r.state == Room.State.READY and not r.blocked())
	free.sort_custom(func(a: Room, b: Room) -> bool: return a.type.capacity < b.type.capacity)
	var type := _pick_type(free)
	if type == null:
		return
	var g := Guest.new(type)
	_expect_more(g)
	g.nights = 1
	g.nights_left = 1
	g.arrival_minute = minute
	# Fatigué par la route : il ne fera pas de bruit.
	g.calmed = true
	g.teleport(HotelMap.ENTRANCE)
	guests.append(g)
	_join_lobby(g)
	message.emit("%s : arrivée en pleine nuit !" % type.title, true)
	cue.emit(&"arrival")
	night_call.emit()


## Un client réveillé demande un repas dans sa chambre.
func night_hunger() -> void:
	if not serves_meals():
		return
	var awake := guests.filter(func(g: Guest) -> bool: return g.state == Guest.State.IN_ROOM and g.meal == Guest.Meal.NONE)
	if awake.is_empty():
		return
	var g: Guest = awake[incidents.rng.randi_range(0, awake.size() - 1)]
	g.meal = Guest.Meal.WAITING
	g.meal_is_dinner = true
	g.meal_in_room = true
	g.meal_waited = 0.0
	message.emit("%d : une petite faim, room service !" % g.room.number, true)
	cue.emit(&"bell")
	night_call.emit()


## Salaires, chambres construites et train de vie d'un hôtel étoilé.
func daily_costs() -> int:
	return rules.daily_costs + today.get("last_wages", 0) + rules.star_upkeep * (rating.stars - 1) * rooms.size() + Restoration.interest(self)


## Supplément par nuit que rapportent les étoiles, pour les nouveaux clients.
func star_fee() -> int:
	return rules.star_fee * (rating.stars - 1)


static func _empty_week() -> Dictionary:
	return {"income": 0, "net": 0, "reviews": 0, "stars": 0, "lost": 0}


func week_number() -> int:
	@warning_ignore("integer_division")
	return (day - 1) / rules.week_days + 1


func week_over() -> bool:
	return day_over and day % rules.week_days == 0


## Ajoute la journée au bilan de la semaine.
func _close_week() -> void:
	week["income"] += today["income"]
	week["net"] += _net()
	week["lost"] += today["lost"]
	for review: Dictionary in today["reviews"]:
		week["reviews"] += 1
		week["stars"] += review["stars"]


func _net() -> int:
	return today["income"] - today["costs"] - today["laundry"] - today["food"] - today["repairs"]


func _put_to_bed(g: Guest) -> void:
	match g.state:
		Guest.State.LOBBY, Guest.State.AT_DESK:
			if g.checking_out:
				_leave_review(g)
				g.state = Guest.State.GONE
			elif g.state == Guest.State.AT_DESK:
				_check_in(g)
				g.state = Guest.State.IN_ROOM
			else:
				_lose(g)
				_release_room(g)
				g.state = Guest.State.GONE
		Guest.State.LEAVING, Guest.State.EXPECTED:
			g.state = Guest.State.GONE
		_:
			if g.room.needs_refresh:
				_miss_refresh(g)
			g.state = Guest.State.IN_ROOM
	g.spot = -1
	if g.state == Guest.State.IN_ROOM:
		g.teleport(g.room.stay_spot())


func _noisy_neighbour(room: Room) -> bool:
	return rooms.any(func(r: Room) -> bool:
		return r.guest != null and r.guest.type.noisy and not r.guest.calmed and room.hears(r))


## Vrai si le client de cette chambre empêche un voisin de dormir.
func disturbs(room: Room) -> bool:
	return room.guest != null and room.guest.type.noisy and rooms.any(func(r: Room) -> bool:
		return r.guest != null and r.guest.needs_quiet() and r.hears(room))


func record(key: String) -> int:
	return records.get(key, 0)


func add_record(key: String, amount: int = 1) -> void:
	records[key] = record(key) + amount


## Achat, chantier ou formation. À part du résultat de la journée.
func invest(price: int) -> void:
	money -= price
	today["invested"] = today.get("invested", 0) + price
	cue.emit(&"buy")


## Vrai si, après cette dépense, même les notes des clients présents ne
## suffiraient pas à payer les charges du matin.
func risky(price: int) -> bool:
	return money - price + open_bills() < daily_costs()


func report() -> Dictionary:
	var r := today.duplicate(true)
	r["invested"] = today.get("invested", 0)
	r["day"] = day
	r["net"] = _net()
	r["broken"] = incidents.active.size()
	r["money"] = money
	r["open_bills"] = open_bills()
	r["reputation"] = reputation
	return r


func start_next_day() -> void:
	if not day_over:
		return
	if week_over():
		last_week = week
		week = _empty_week()
	day += 1
	minute = DAY_START
	night = false
	day_over = false
	_reset_today()
	_plan_day()


func average_stars() -> float:
	return float(totals["stars"]) / maxf(1.0, totals["reviews"])
