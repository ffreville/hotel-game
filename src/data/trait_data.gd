class_name TraitData
extends Resource
## Le caractère d'un employé. Les multiplicateurs portent sur des durées :
## 0,5 va deux fois plus vite, 1 ne change rien.

@export var title: String = ""
@export var description: String = ""
@export var walk_time: float = 1.0
## Multiplie la fatigue.
@export var fatigue: float = 1.0

@export_group("Durée du travail")
@export var desk_time: float = 1.0
@export var clean_time: float = 1.0
@export var kitchen_time: float = 1.0
@export var repair_time: float = 1.0

@export_group("Satisfaction")
## Client servi au comptoir par cet employé.
@export var desk_bonus: float = 0.0
## Client de la chambre faite par cet employé.
@export var clean_bonus: float = 0.0


func work_time(skill: int) -> float:
	return [desk_time, clean_time, kitchen_time, repair_time][skill]
