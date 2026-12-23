class_name Overlay
extends ColorRect
## Panneau central : règles du jeu, reprise, objectifs et bilans.

signal confirmed
signal restart_pressed

var _box: VBoxContainer


func _init() -> void:
	color = Color(Pal.INK, 0.65)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(330, 0)
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 2)
	panel.add_child(_box)


func _open(title: String) -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var l := PixelTheme.label(title, Pal.GOLD, 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)
	visible = true


func _line(text: String, color_: Color = Pal.PAPER) -> void:
	var l := PixelTheme.label(text, color_)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(314, 0)
	_box.add_child(l)


func _confirm(text: String, can_restart: bool = false) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	_box.add_child(row)
	var b := PixelTheme.button(text, confirmed.emit)
	b.name = "Confirm"
	row.add_child(b)
	if can_restart:
		var restart := PixelTheme.button("Nouvelle partie", func() -> void: pass)
		restart.name = "Restart"
		restart.pressed.connect(_ask_restart.bind(restart))
		row.add_child(restart)


## Deux clics : le second abandonne la partie en cours.
func _ask_restart(button: Button) -> void:
	if button.has_meta("sure"):
		restart_pressed.emit()
		return
	button.set_meta("sure", true)
	button.text = "Abandonner cette partie ?"
	button.add_theme_color_override("font_color", Pal.RED)
	button.add_theme_color_override("font_hover_color", Pal.RED)


func show_intro() -> void:
	_open("Complet ce soir")
	_line("Mène ton hôtel jusqu'à cinq étoiles. Rien ne se fait sans toi : choisis un employé (Tab), puis clique.")
	_line("ARRIVÉE : clique le client, puis une chambre. Quand son numéro est doré, reclique le client pour lui remettre la clé.")
	_line("DÉPART : clique le client à la pièce d'or pour l'encaisser.")
	_line("MÉNAGE : clique l'étagère pour prendre des draps, la chambre à faire, puis le bac pour déposer le linge sale.")
	_line("LINGE : clique le lave-linge pour laver, encore pour passer au sèche-linge, puis le sèche-linge pour ranger.")
	_line("REPAS : clique le fourneau, puis le passe pour prendre les assiettes, puis le client à table ou sa chambre s'il a sonné. Clique une table sale pour la débarrasser.")
	_line("PANNES : clique la caisse à outils, puis le problème. Clic droit sur une chambre en panne : reloger son client.")
	_line("FATIGUE : la barre sous un employé montre sa forme. Clique la machine à café pour une pause.")
	_line("Les ordres s'ajoutent à la file. Clique un ordre pour l'annuler.")
	_line("Espace : pause. 1, 2, 3 : vitesse. E : étage. O : objectifs. M : son. Clic droit sur un client : changer sa chambre.", Pal.PAPER_DARK)
	_confirm("Ouvrir l'hôtel")


func show_report(r: Dictionary) -> void:
	_open("Bilan du jour %d" % r["day"])
	_line("Séjours encaissés : %d €    Charges : -%d €    Lessive : -%d €    Cuisine : -%d €" % [r["income"], r["costs"], r["laundry"], r["food"]])
	_line("Repas servis : %d    Ratés : %d" % [r["meals"], r["meals_missed"]], Pal.ORANGE if r["meals_missed"] > 0 else Pal.PAPER)
	_line("Résultat : %+d €    En caisse : %d €" % [r["net"], r["money"]], Pal.GREEN if r["net"] >= 0 else Pal.RED)
	if r["fixed"] > 0 or r["broken"] > 0:
		_line("Problèmes réglés : %d (-%d €)    Encore là : %d" % [r["fixed"], r["repairs"], r["broken"]], Pal.ORANGE if r["broken"] > 0 else Pal.PAPER)
	if r["open_bills"] > 0:
		_line("À encaisser aux prochains départs : %d €" % r["open_bills"], Pal.PAPER_DARK)
	if r["lost"] > 0:
		_line("Clients perdus : %d" % r["lost"], Pal.RED)
	if r["noise"] > 0:
		_line("Nuits gâchées par le bruit : %d" % r["noise"], Pal.ORANGE)
	var reviews: Array = r["reviews"]
	for review: Dictionary in reviews.slice(0, 4):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		for i in 5:
			row.add_child(PixelTheme.icon("icon_star" if i < review["stars"] else "icon_star_empty"))
		var notes: Array = review["notes"]
		var text := PixelTheme.label("  %s : %s" % [review["title"], ", ".join(notes.slice(0, 3)) if not notes.is_empty() else "rien à signaler"])
		text.clip_text = true
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		_box.add_child(row)
	if reviews.is_empty():
		_line("Aucun avis aujourd'hui.", Pal.PAPER_DARK)
	_confirm("Continuer")


## L'hôtel vient de gagner une étoile.
func show_star(sim: HotelSim) -> void:
	_open("%d étoiles !" % sim.rating.stars)
	_box.add_child(GoalList.stars_row(sim.rating.stars))
	if sim.rating.stars == Rating.MAX:
		_line("Ton hôtel est un palace. Continue aussi longtemps que tu veux !", Pal.GREEN)
	_line("Nouveautés :", Pal.GOLD)
	for text in sim.rating.opens(sim, sim.rating.stars):
		_line(text)
	_confirm("Continuer")


func show_week(sim: HotelSim) -> void:
	var w := sim.week
	_open("Semaine %d terminée" % sim.week_number())
	_line("Séjours encaissés : %d €" % w["income"])
	_line("Résultat de la semaine : %+d €" % w["net"], Pal.GREEN if w["net"] >= 0 else Pal.RED)
	if not sim.last_week.is_empty():
		_line("Semaine d'avant : %+d €" % sim.last_week["net"], Pal.PAPER_DARK)
	_line("Note moyenne : %.1f sur 5, pour %d avis" % [float(w["stars"]) / maxf(1.0, w["reviews"]), w["reviews"]])
	_line("Clients perdus : %d" % w["lost"], Pal.ORANGE if w["lost"] > 0 else Pal.PAPER)
	_line("Depuis le début : %d avis, %.1f sur 5 en moyenne." % [sim.totals["reviews"], sim.average_stars()], Pal.PAPER_DARK)
	if sim.shop.spent + sim.team.spent > 0:
		_line("Investi dans l'hôtel : %d €    En formation : %d €" % [sim.shop.spent, sim.team.spent], Pal.PAPER_DARK)
	_line("Réputation : %.1f sur 5    En caisse : %d €" % [sim.reputation, sim.money])
	_confirm("Continuer")


func show_goals(sim: HotelSim) -> void:
	_open("Objectifs")
	GoalList.fill(_box, sim)
	_confirm("Retour au jeu", true)


## Au lancement, quand une partie est enregistrée.
func show_resume(sim: HotelSim) -> void:
	_open("Complet ce soir")
	_box.add_child(GoalList.stars_row(sim.rating.stars))
	_line("Ta partie t'attend : jour %d, %s." % [sim.day, "le soir, à la boutique" if sim.day_over else HotelSim.clock(sim.minute)])
	_line("En caisse : %d €    Réputation : %.1f sur 5" % [sim.money, sim.reputation])
	_confirm("Continuer", true)
