class_name Achievements
extends RefCounted
## Succès, communs à toutes les parties. Ils regardent la partie sans jamais la
## changer : ce qu'elle ne mesure pas ailleurs est dans HotelSim.records.

const LIST: Array[Dictionary] = [
	{"id": &"first", "title": "Premier client", "text": "Encaisse un premier départ."},
	{"id": &"five", "title": "Cinq sur cinq", "text": "Reçois un avis à 5 étoiles."},
	{"id": &"calm", "title": "Zéro défaut", "text": "Un jour sans client perdu ni refusé."},
	{"id": &"full", "title": "Complet ce soir", "text": "Toutes les chambres prises à 22 h."},
	{"id": &"rush", "title": "Coup de feu", "text": "Sers 8 repas dans la même journée.", "goal": 8},
	{"id": &"profit", "title": "Bonne journée", "text": "Finis à 200 € de résultat ou plus."},
	{"id": &"hush", "title": "Chut !", "text": "Calme un client bruyant la nuit."},
	{"id": &"snack", "title": "Petite faim", "text": "Sers un repas en pleine nuit."},
	{"id": &"mouse", "title": "Attrapée !", "text": "Attrape la souris."},
	{"id": &"critic", "title": "Bonne plume", "text": "4 étoiles ou plus du critique."},
	{"id": &"handy", "title": "Mains en or", "text": "Règle 40 problèmes.", "goal": 40},
	{"id": &"wing", "title": "Nouvelle aile", "text": "Ouvre une chambre dans l'aile est."},
	{"id": &"comfort", "title": "Tout confort", "text": "3 améliorations dans une chambre.", "goal": 3},
	{"id": &"expert", "title": "Major de promo", "text": "Forme quelqu'un au maximum."},
	{"id": &"back", "title": "Retour de loin", "text": "D'une caisse négative à 500 €.", "goal": 500},
	{"id": &"rich", "title": "Coffre plein", "text": "Aie 3000 € en caisse.", "goal": 3000},
	{"id": &"week", "title": "Semaine parfaite", "text": "7 jours de suite sans défaut.", "goal": 7},
	{"id": &"trio", "title": "À nous trois", "text": "3 étoiles sans jamais être quatre.", "goal": 3},
	{"id": &"twelve", "title": "Douze clés", "text": "Ouvre les douze chambres.", "goal": 12},
	{"id": &"home", "title": "Comme chez soi", "text": "Respecte l'habitude d'un habitué."},
	{"id": &"friend", "title": "Vieil ami", "text": "Reçois 4 fois le même habitué.", "goal": 4},
	{"id": &"care", "title": "Aux petits soins", "text": "Réponds à 10 demandes de clients.", "goal": 10},
	{"id": &"cat", "title": "Ronron", "text": "Nourris le chat 7 jours.", "goal": 7},
	{"id": &"mop", "title": "Serpillière d'or", "text": "Nettoie 50 saletés.", "goal": 50},
	{"id": &"debt", "title": "Sans dette", "text": "Rends tout à la banque de l'auberge."},
	{"id": &"inn", "title": "Comme neuve", "text": "Restaure toute l'auberge."},
	{"id": &"city", "title": "Ville propre", "text": "Atteins le but du Crassebourg."},
	{"id": &"nanny", "title": "Baby-sitter", "text": "Évite 30 bêtises d'enfants.", "goal": 30},
	{"id": &"resort", "title": "Grandes vacances", "text": "Atteins le but du Resort."},
	{"id": &"palace", "title": "Palace", "text": "Obtiens la cinquième étoile.", "goal": 5},
]

## Fichier commun à toutes les parties. Vide : rien n'est enregistré.
var path: String
var unlocked: Array[StringName] = []
## Meilleur nombre d'étoiles dans chaque hôtel à thème : id -> étoiles.
var stars: Dictionary = {}
## Hôtels menés au bout : cinq étoiles, ou restauré.
var finished: Array[StringName] = []


func _init(p_path: String = "") -> void:
	path = p_path
	var config := ConfigFile.new()
	if path != "" and config.load(path) == OK:
		for id: Variant in config.get_value("succes", "ids", []):
			unlocked.append(StringName(id))
		stars = config.get_value("hotels", "stars", {})
		for id: Variant in config.get_value("hotels", "finis", []):
			finished.append(StringName(id))


## Débloque ce que cette partie vient de réussir, et le renvoie.
func check(sim: HotelSim) -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	for entry in LIST:
		if not unlocked.has(entry["id"]) and reached(sim, entry["id"]):
			unlocked.append(entry["id"])
			fresh.append(entry)
	if not fresh.is_empty():
		_save()
	return fresh


## Retient jusqu'où va cette partie, et renvoie les hôtels qu'elle débloque.
func progress_in(sim: HotelSim) -> Array[HotelData]:
	var fresh: Array[HotelData] = []
	var id := sim.hotel.id
	var before := best(id)
	if sim.rating.stars > before:
		stars[String(id)] = sim.rating.stars
		for data in Catalog.hotels():
			if data.needs == id and not data.needs_finished and before < data.needs_stars and sim.rating.stars >= data.needs_stars:
				fresh.append(data)
	var over := sim.record("restored") > 0 if sim.hotel.page != "" else sim.rating.stars == Rating.MAX
	if over and not finished.has(id):
		finished.append(id)
		fresh.append_array(Catalog.hotels().filter(func(d: HotelData) -> bool: return d.needs == id and d.needs_finished))
	elif sim.rating.stars <= before:
		return fresh
	_save()
	return fresh


func best(id: StringName) -> int:
	return stars.get(String(id), 0)


func _save() -> void:
	if path == "":
		return
	var config := ConfigFile.new()
	config.set_value("succes", "ids", unlocked.map(func(id: StringName) -> String: return String(id)))
	config.set_value("hotels", "stars", stars)
	config.set_value("hotels", "finis", finished.map(func(id: StringName) -> String: return String(id)))
	config.save(path)


## Où en est cette partie d'un succès qui se compte (« goal »). -1 : il ne se
## compte pas, ou n'est pas à portée de cette partie.
static func progress(sim: HotelSim, id: StringName) -> int:
	match id:
		&"rush": return sim.today["meals"]
		&"handy": return sim.record("fixed")
		&"comfort": return sim.rooms.reduce(func(best: int, r: Room) -> int: return maxi(best, r.upgrades.size()), 0)
		&"back": return maxi(0, sim.money) if sim.record("in_red") > 0 else -1
		&"rich": return maxi(0, sim.money)
		&"week": return sim.record("streak")
		# Une équipe agrandie avant l'arrivée des succès compte aussi.
		&"trio": return sim.rating.stars if maxi(sim.record("crew"), sim.staff.size()) <= 3 else -1
		&"nanny": return sim.record("kids")
		&"mop": return sim.record("mopped")
		&"care": return sim.record("requests")
		&"cat": return sim.record("cat_days")
		&"twelve": return sim.rooms.size()
		&"friend": return sim.record("old_friend")
		&"palace": return sim.rating.stars
	return -1


## « 23/40 », ou vide s'il n'y a rien à compter.
static func progress_text(sim: HotelSim, entry: Dictionary) -> String:
	var value := progress(sim, entry["id"])
	return "%d/%d" % [mini(value, entry["goal"]), entry["goal"]] if value >= 0 else ""


static func reached(sim: HotelSim, id: StringName) -> bool:
	for entry in LIST:
		if entry["id"] == id and entry.has("goal"):
			return progress(sim, id) >= entry["goal"]
	match id:
		&"first": return sim.record("served") > 0
		&"five": return sim.today["reviews"].any(func(r: Dictionary) -> bool: return r["stars"] == 5)
		&"calm": return sim.record("streak") >= 1
		&"full": return sim.record("full") > 0
		&"profit": return sim.day_over and sim.report()["net"] >= 200
		&"hush": return sim.record("hushed") > 0
		&"snack": return sim.record("night_meals") > 0
		&"mouse": return sim.record("mice") > 0
		&"critic": return sim.record("critic") >= 4
		&"wing": return sim.rooms.any(func(r: Room) -> bool: return r.wing() > 0)
		&"debt": return sim.hotel.debt > 0 and sim.debt == 0
		&"inn": return sim.record("restored") > 0 and sim.hotel.id == &"inn"
		&"resort": return sim.record("restored") > 0 and sim.hotel.id == &"resort"
		&"city": return sim.record("restored") > 0 and sim.hotel.id == &"city"
		&"home": return sim.record("welcomed") > 0
		&"expert": return sim.staff.any(func(s: Staff) -> bool: return s.skills.max() >= sim.rules.training_max)
	return false
