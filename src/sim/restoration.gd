class_name Restoration
## But propre à un hôtel à thème, sans date limite : le remettre en état et
## payer sa dette, le garder propre, ou réussir les vacances des familles. Le classique n'en a pas.


## Vrai si ce lieu sert : jamais fermé dans un hôtel en bon état.
static func done(sim: HotelSim, id: StringName) -> bool:
	return sim.shop.has(id) or not sim.hotel.restorations.any(func(u: UpgradeData) -> bool: return u.id == id)


static func goals(sim: HotelSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if sim.hotel.clean_goal > 0:
		_goal(out, "Saletés nettoyées", sim.record("mopped"), sim.hotel.clean_goal)
		_goal(out, "Soirs propres", sim.record("clean_nights"), sim.hotel.clean_nights)
	if sim.hotel.kids_goal > 0:
		_goal(out, "Bêtises évitées", sim.record("kids"), sim.hotel.kids_goal)
		_goal(out, "Baignades", sim.record("swims"), sim.hotel.swims_goal)
	if sim.hotel.goal_stars > 0:
		_goal(out, "Étoiles", sim.rating.stars, sim.hotel.goal_stars)
	if not sim.hotel.ruined():
		return out
	var works := sim.hotel.restorations.filter(func(u: UpgradeData) -> bool: return sim.shop.has(u.id)).size()
	_goal(out, "Chambres en état", sim.rooms.size(), sim.hotel.rooms.size())
	_goal(out, "Grands travaux finis", works, sim.hotel.restorations.size())
	_goal(out, "Dette remboursée (en €)", sim.hotel.debt - sim.debt, sim.hotel.debt)
	return out


static func _goal(out: Array[Dictionary], text: String, value: int, target: int) -> void:
	out.append({"text": text, "value": value, "target": target, "done": value >= target})


## À appeler quand un chantier finit ou que la dette baisse. Une seule fois
## par partie, l'hôtel est déclaré terminé (« restored »).
static func check(sim: HotelSim) -> void:
	if sim.record("restored") == 0 and sim.hotel.page != "" and goals(sim).all(func(g: Dictionary) -> bool: return g["done"]):
		sim.add_record("restored")
		sim.celebrate = true


## Intérêts pris avec les charges du matin.
static func interest(sim: HotelSim) -> int:
	return ceili(sim.debt * sim.rules.debt_interest)


## Rembourse jusqu'à cette somme. Renvoie "" si c'est fait, sinon la raison.
static func repay(sim: HotelSim, amount: int) -> String:
	amount = mini(amount, sim.debt)
	if amount <= 0:
		return "Plus rien à rembourser."
	if sim.money < amount:
		return "Trop cher."
	sim.debt -= amount
	sim.money -= amount
	sim.today["repaid"] = sim.today.get("repaid", 0) + amount
	sim.cue.emit(&"buy")
	check(sim)
	return ""
