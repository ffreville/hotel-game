class_name Overlay
extends ColorRect
## Panneau central : règles du jeu au départ, puis bilan de chaque journée.

signal confirmed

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


func _confirm(text: String) -> void:
	var b := PixelTheme.button(text, confirmed.emit)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(b)


func show_intro(days: int) -> void:
	_open("Complet ce soir")
	_line("Tiens l'hôtel %d jours. Rien ne se fait sans toi : choisis un employé (Tab), puis clique." % days)
	_line("ARRIVÉE : clique le client, puis une chambre. Quand son numéro est doré, reclique le client pour lui remettre la clé.")
	_line("DÉPART : clique le client à la pièce d'or pour l'encaisser.")
	_line("MÉNAGE : clique l'étagère pour prendre des draps, la chambre à faire, puis le bac pour déposer le linge sale.")
	_line("LINGE : clique le lave-linge pour laver, encore pour passer au sèche-linge, puis le sèche-linge pour ranger.")
	_line("REPAS : clique le fourneau, puis le passe pour prendre les assiettes, puis le client à table ou sa chambre s'il a sonné. Clique une table sale pour la débarrasser.")
	_line("PANNES : clique la caisse à outils, puis le problème. Clic droit sur une chambre en panne : reloger son client.")
	_line("Les ordres s'ajoutent à la file. Clique un ordre pour l'annuler.")
	_line("Espace : pause. 1, 2, 3 : vitesse. E : étage. M : son. Clic droit sur un client : changer sa chambre.", Pal.PAPER_DARK)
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
	_confirm("Voir le résultat" if r["last"] else "Aller à la boutique")


func show_final(sim: HotelSim) -> void:
	_open("Fin de la semaine")
	_line("En caisse : %d €" % sim.money)
	if sim.shop.spent > 0:
		_line("Investi dans l'hôtel : %d €" % sim.shop.spent)
	_line("Note moyenne : %.1f sur 5, pour %d avis" % [sim.average_stars(), sim.totals["reviews"]])
	_line("Réputation : %.1f sur 5" % sim.reputation)
	_line("Clients perdus : %d    Refusés : %d" % [sim.totals["lost"], sim.totals["refused"]])
	_confirm("Rejouer")
