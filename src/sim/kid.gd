class_name Kid
extends Walker
## Un enfant échappé de sa chambre, avec une bêtise en tête.

enum Prank { BREAK, DRAW, FUSE, SOAP, MESS }
enum State { SNEAKING, BUSY, GOING_BACK }

const PLANS: Array[String] = ["va casser un pot", "va dessiner sur le mur", "va couper le courant", "va verser du savon dans la piscine", "va jeter son goûter par terre"]

var parent: Guest
var prank: Prank = Prank.MESS
var state: State = State.SNEAKING
## Minutes avant que la bêtise soit faite.
var left: float = 0.0


func plan() -> String:
	return PLANS[prank]


## Encore temps de l'arrêter.
func stoppable() -> bool:
	return state != State.GOING_BACK
