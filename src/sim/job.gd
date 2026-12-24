class_name Job
extends RefCounted
## Quelque chose de commandé qui prend du temps : livraison, chantier,
## formation ou arrivée d'une nouvelle personne.

enum Kind { UPGRADE, BUILD, TRAINING, HIRE }

var kind: Kind = Kind.UPGRADE
## Minutes de jeu : en tout, et restantes.
var total: float = 0.0
var left: float = 0.0
var upgrade: UpgradeData = null
var room: Room = null
var lot: int = -1
var type: RoomTypeData = null
var who: Staff = null
var skill: int = 0
var person: StaffData = null


func progress() -> float:
	return 1.0 - left / total if total > 0.0 else 1.0


## Vrai pour les travaux, limités en nombre. Une livraison n'en est pas un.
func is_site() -> bool:
	return kind == Kind.BUILD or (kind == Kind.UPGRADE and upgrade.linen == 0 and not upgrade.delivery)


func label() -> String:
	match kind:
		Kind.BUILD: return "Chambre %d : %s" % [Room.number_for(lot), type.title]
		Kind.TRAINING: return "%s : formation %s" % [who.name, Staff.SKILL_NAMES[skill].to_lower()]
		Kind.HIRE: return "%s rejoint l'équipe" % person.name
	return "%s, chambre %d" % [upgrade.title, room.number] if room != null else upgrade.title


func time_left() -> String:
	return duration_text(left)


## « 40 min », « 6 h », « 1 j 12 h ».
static func duration_text(minutes: float) -> String:
	if minutes < 60.0:
		return "%d min" % ceili(minutes)
	var hours := ceili(minutes / 60.0)
	@warning_ignore("integer_division")
	var days := hours / 24
	if days == 0:
		return "%d h" % hours
	return "%d j" % days if hours % 24 == 0 else "%d j %d h" % [days, hours % 24]
