class_name HotelRules
extends Resource
## Tous les réglages d'équilibrage du prototype (data/rules.tres).
## Les durées sont en minutes de jeu.

@export var days: int = 7
@export var start_money: int = 300
@export var start_reputation: float = 3.0
## Salaires et charges, payés chaque soir.
@export var daily_costs: int = 180
## Charges en plus, chaque soir, par chambre construite.
@export var room_upkeep: int = 10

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

@export_group("Repas")
@export var cook_minutes: float = 14.0
## Assiettes par fournée ; une assiette nourrit un groupe.
@export var plates_per_batch: int = 2
@export var pass_capacity: int = 6
@export var carry_plates: int = 2
@export var eat_minutes: float = 20.0
@export var clear_minutes: float = 4.0
## Attente maximum avant que le client renonce à son repas.
@export var meal_patience: float = 50.0
## Prix par personne.
@export var breakfast_price: int = 8
@export var dinner_price: int = 16
@export var room_service_fee: int = 10
## Ingrédients d'une assiette, perdus si elle n'est pas servie.
@export var plate_cost: int = 6
@export_range(0.0, 1.0) var breakfast_chance: float = 0.8
@export_range(0.0, 1.0) var dinner_chance: float = 0.7
@export_range(0.0, 1.0) var room_service_chance: float = 0.3
@export var meal_bonus: float = 6.0
@export var meal_penalty: float = 12.0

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

@export_group("Imprévus")
@export_range(0.0, 1.0) var critic_chance: float = 0.3
## Poids de l'avis d'un critique dans la réputation (0,15 pour les autres).
@export_range(0.0, 1.0) var critic_weight: float = 0.4
@export var relocate_bonus: float = 10.0
