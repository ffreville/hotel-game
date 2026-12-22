class_name HotelRules
extends Resource
## Tous les réglages d'équilibrage du prototype (data/rules.tres).
## Les durées sont en minutes de jeu.

@export var days: int = 7
@export var start_money: int = 300
@export var start_reputation: float = 3.0
## Salaires et charges, payés chaque soir.
@export var daily_costs: int = 180

@export_group("Personnel")
@export var minutes_per_tile: float = 0.6
@export var clean_minutes: float = 35.0
@export var refresh_minutes: float = 18.0
@export var desk_minutes: float = 5.0
## Vider, charger ou ranger une machine.
@export var laundry_minutes: float = 5.0
@export var carry_clean: int = 2
@export var carry_dirty: int = 3

@export_group("Linge")
## Parures en réserve, en plus de celles qui sont sur les lits.
@export var spare_linen: int = 3
@export var machine_capacity: int = 4
@export var wash_minutes: float = 50.0
@export var dry_minutes: float = 60.0
@export var wash_cost: int = 8

@export_group("Satisfaction")
@export var base_satisfaction: float = 78.0
## Attente gratuite avant que le client commence à s'agacer.
@export var free_wait: float = 15.0
@export var wait_penalty: float = 0.35
@export var standing_penalty: float = 20.0
@export var standing_bonus: float = 8.0
@export var noise_penalty: float = 25.0
@export var refresh_bonus: float = 8.0
@export var refresh_penalty: float = 12.0
