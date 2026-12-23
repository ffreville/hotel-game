class_name GoalList
## Étoiles de l'hôtel et objectifs de la suivante, pour la boutique et l'écran
## des objectifs.


static func fill(box: Container, sim: HotelSim) -> void:
	box.add_child(stars_row(sim.rating.stars))
	var goals := sim.rating.goals(sim)
	if goals.is_empty():
		box.add_child(PixelTheme.label("Cinq étoiles : ton hôtel est un palace !", Pal.GOLD))
		return
	var next := sim.rating.next().stars
	box.add_child(PixelTheme.label("Pour avoir %d étoiles, il faut tout ceci un même soir :" % next, Pal.GOLD))
	for goal in goals:
		box.add_child(_goal_row(goal))
	box.add_child(PixelTheme.label("Ce que ça ouvre :", Pal.GOLD))
	for text in sim.rating.opens(sim, next):
		box.add_child(PixelTheme.label(text, Pal.PAPER_DARK))


static func stars_row(count: int) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	for i in Rating.MAX:
		row.add_child(PixelTheme.icon("icon_star" if i < count else "icon_star_empty"))
	return row


static func _goal_row(goal: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(PixelTheme.icon("icon_star" if goal["done"] else "icon_star_empty"))
	var color := Pal.GREEN if goal["done"] else Pal.PAPER
	var text := PixelTheme.label(goal["text"], color)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	# La réputation n'est pas un nombre entier. Arrondie vers le bas : 3,48 n'est pas 3,5.
	var whole: bool = is_equal_approx(goal["target"], roundf(goal["target"])) and goal["text"] != "Réputation"
	row.add_child(PixelTheme.label("%d / %d" % [goal["value"], goal["target"]] if whole
		else "%.1f / %.1f" % [floorf(goal["value"] * 10.0 + 0.001) / 10.0, goal["target"]], color))
	return row
