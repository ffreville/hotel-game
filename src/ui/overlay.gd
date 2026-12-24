class_name Overlay
extends ColorRect
## Panneau central : règles du jeu, objectifs et bilans.

signal confirmed

var _box: VBoxContainer
## Échap ou O suffit à refermer (objectifs, règles relues).
var closable: bool = false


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
	closable = false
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
	b.name = "Confirm"
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(b)


func show_intro(rules_only: bool = false) -> void:
	_open("Règles du jeu" if rules_only else "Complet ce soir")
	_line("Mène ton hôtel jusqu'à cinq étoiles. Clique un endroit, puis une action dans le menu.")
	_line("ÉQUIPE : au départ, Camille est sans équipe. Boutique, Personnel : embauche qui tu veux. Tab change de personne.")
	_line("SPÉCIALITÉS : tout le monde peut tout faire. L'icône d'une carte montre ce que la personne fait plus vite.")
	_line("AUTO : le renfort enchaîne ses tâches, tes ordres passent devant. Touche A pour changer.")
	_line("ARRIVÉE : choisis la chambre du client. Quand son numéro est doré, remets-lui la clé.")
	_line("ARGENT : encaisse les départs à la pièce d'or. Les charges tombent chaque matin à 7 h.")
	_line("MÉNAGE : prends des draps à l'étagère, fais la chambre, puis dépose le linge sale au bac, juste à côté.")
	_line("LINGE : lave, passe au sèche-linge, puis range les draps secs.")
	_line("REPAS : cuisine, prends les assiettes sur le passe, sers à table ou en chambre, puis débarrasse.")
	_line("PANNES : prends les outils, puis clique le problème. SOL SALE : clique la saleté. FATIGUE : un café.")
	_line("BOUTIQUE : ouverte tout le temps, même pour bâtir un bar. « Former », sur une carte, rend plus rapide.")
	_line("NUIT : le bouton ×20 l'accélère. Elle ralentit seule en cas de problème.")
	_line("CARTE : fais-la glisser, molette ou Z pour le zoom. Les icônes à gauche mènent à ce qui t'attend.")
	_line("Espace : pause. 1, 2, 3 : vitesse. B : boutique. O : objectifs. M : son. Échap : menu.", Pal.PAPER_DARK)
	_confirm("Retour au jeu" if rules_only else "Ouvrir l'hôtel")
	closable = rules_only


## Première page d'un hôtel à thème.
func show_hotel(hotel: HotelData) -> void:
	_open(hotel.title)
	for text in hotel.story:
		_line(text)
	_line("Les règles du jeu sont dans le menu (Échap).", Pal.PAPER_DARK)
	_confirm(hotel.open_text)


func show_restored(sim: HotelSim) -> void:
	_open(sim.hotel.done_title)
	_line(sim.hotel.done_text)
	for hotel in Catalog.hotels():
		if hotel.needs == sim.hotel.id and hotel.needs_finished:
			_line("Nouvel hôtel débloqué : %s. Il t'attend dans « Nouvelle partie »." % hotel.title, Pal.GOLD)
	_line("Il t'a fallu %d jours. En caisse : %d €. Réputation : %s sur 5." % [sim.day, sim.money, Rating.note_text(sim.reputation)], Pal.GREEN)
	_line("La partie continue : il reste des étoiles à gagner." if sim.rating.stars < Rating.MAX else "La partie continue aussi longtemps que tu veux.")
	_confirm("Continuer")


## Saletés et bêtises du jour, s'il y en a.
static func _extra(r: Dictionary) -> String:
	var text := "    Saletés nettoyées : %d" % r["mopped"] if r.get("mopped", 0) > 0 else ""
	var stopped: int = r.get("kids", 0)
	var done: int = r.get("pranks", 0)
	return text + ("    Bêtises évitées : %d sur %d" % [stopped, stopped + done] if stopped + done > 0 else "")


func show_report(r: Dictionary) -> void:
	_open("Bilan du jour %d" % r["day"])
	_line("Séjours encaissés : %d €    Charges : -%d €    Lessive : -%d €    Cuisine : -%d €" % [r["income"], r["costs"], r["laundry"], r["food"]])
	_line("Repas servis : %d    Ratés : %d%s" % [r["meals"], r["meals_missed"], _extra(r)], Pal.ORANGE if r["meals_missed"] > 0 else Pal.PAPER)
	_line("Résultat : %+d €%s" % [r["net"], "    Achats et formations : -%d €" % r["invested"] if r["invested"] > 0 else ""], Pal.GREEN if r["net"] >= 0 else Pal.RED)
	_line("En caisse : %d €%s" % [r["money"], ". Tu peux continuer, mais plus rien acheter en boutique." if r["money"] < 0 else ""], Pal.GREEN if r["money"] >= 0 else Pal.RED)
	if r.get("repaid", 0) > 0:
		_line("Remboursé à la banque : %d €" % r["repaid"], Pal.GREEN)
	if r.get("drinks", 0) > 0 or r.get("coins", 0) > 0:
		_line("Verres servis au bar : %d    Pièces des jeux : %d €" % [r["drinks"], r["coins"]])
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
	for hotel in Catalog.hotels():
		if hotel.needs == sim.hotel.id and not hotel.needs_finished and hotel.needs_stars == sim.rating.stars:
			_line("Nouvel hôtel débloqué : %s. Il t'attend dans « Nouvelle partie »." % hotel.title, Pal.GREEN)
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
	_line("Réputation : %s sur 5    En caisse : %d €" % [Rating.note_text(sim.reputation), sim.money])
	_confirm("Continuer")


func show_goals(sim: HotelSim) -> void:
	_open("Objectifs")
	if sim.hotel.page != "":
		GoalList.restoration(_box, sim)
	GoalList.fill(_box, sim, sim.hotel.page == "")
	_confirm("Retour au jeu")
	closable = true
