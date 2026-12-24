class_name Restoration
## Remise en état d'un hôtel en ruine : ce qui reste à faire, et la dette.
## Sans date limite. Un hôtel qui n'est pas en ruine n'a rien à y faire.


## Vrai si ce lieu sert : jamais fermé dans un hôtel en bon état.
static func done(sim: HotelSim, id: StringName) -> bool:
	return sim.shop.has(id) or not sim.hotel.restorations.any(func(u: UpgradeData) -> bool: return u.id == id)


static func goals(sim: HotelSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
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
## par partie, l'hôtel est déclaré restauré.
static func check(sim: HotelSim) -> void:
	if sim.record("restored") == 0 and sim.hotel.ruined() and goals(sim).all(func(g: Dictionary) -> bool: return g["done"]):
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
