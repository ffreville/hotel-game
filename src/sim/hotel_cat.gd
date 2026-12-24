class_name HotelCat
extends Walker
## Le chat de l'hôtel. Nourri chaque jour, il fait patienter le hall et chasse
## la souris. Certains clients y sont allergiques : au joueur de le déplacer.

const HALL: Rect2i = Rect2i(1, 5, 6, 3)
const SERVICE: Rect2i = Rect2i(23, 2, 6, 2)

## Où le joueur veut qu'il soit.
var in_hall: bool = true
var fed: bool = false
## Quelqu'un vient le nourrir : il l'attend.
var held: bool = false
var nap: float = 0.0
## Minutes passées à guetter la souris présente.
var hunted: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func place() -> Rect2i:
	return HALL if in_hall else SERVICE


func among_guests() -> bool:
	return HALL.has_point(Vector2i(pos.round()))


## Le hall patiente mieux.
func soothes() -> bool:
	return fed and among_guests()


func step(sim: HotelSim, dt: float) -> void:
	if held:
		held = false
		path = []
		return
	var tiles := dt / sim.rules.minutes_per_tile
	var mouse := sim.incidents.on_target(IncidentData.Target.LOBBY)
	if fed and mouse != null and mouse.worker == null:
		_hunt(sim, mouse, dt, tiles)
		return
	hunted = 0.0
	if moving():
		advance(tiles)
		return
	nap -= dt
	# La nuit il dort, sauf s'il doit encore rejoindre sa place.
	if not place().has_point(Vector2i(pos.round())) or (nap <= 0.0 and not sim.night):
		nap = rng.randf_range(20.0, 70.0)
		_stroll(sim)


func _stroll(sim: HotelSim) -> void:
	var area := place()
	for i in 8:
		var cell := area.position + Vector2i(rng.randi_range(0, area.size.x - 1), rng.randi_range(0, area.size.y - 1))
		if not sim.map.blocked(cell):
			path = sim.map.path(pos, cell)
			return


func _hunt(sim: HotelSim, mouse: Incident, dt: float, tiles: float) -> void:
	hunted += dt
	if hunted < sim.rules.cat_hunt_minutes:
		return
	path = sim.map.path(pos, Vector2i(mouse.pos.round()))
	advance(tiles * 1.4)
	if pos.distance_to(mouse.pos) < 1.0:
		sim.incidents.active.erase(mouse)
		path = []
		sim.message.emit("Le chat a attrapé la souris !", true)
		sim.cue.emit(&"fixed")


## Attente d'un client dans le hall : le temps passe plus vite avec un chat,
## sauf pour qui y est allergique.
func meet(sim: HotelSim, g: Guest, dt: float) -> void:
	if not g.allergic or g.sneezed or not among_guests():
		return
	g.near_cat += dt
	if g.near_cat >= sim.rules.cat_allergy_minutes:
		g.sneezed = true
		g.satisfaction -= sim.rules.cat_allergy_penalty
		g.note("allergique au chat")
		sim.message.emit("%s : atchoum ! Allergie au chat." % g.title(), true)
