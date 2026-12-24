class_name HotelRules
extends Resource
## Tous les réglages d'équilibrage du prototype (data/rules.tres).
## Les durées sont en minutes de jeu.

## Bilan plus complet au bout de ce nombre de jours. La partie continue.
@export var week_days: int = 7
@export var start_money: int = 300
@export var start_reputation: float = 3.0
## Salaires et charges, payés chaque matin au bilan.
@export var daily_costs: int = 180
## Charges en plus, chaque jour, par chambre construite.
@export var room_upkeep: int = 10
## Chance qu'un client vienne sans réserver, dès le deuxième jour. Au plus la
## moitié des arrivées.
@export_range(0.0, 1.0) var walk_in_chance: float = 0.45
## Clients attendus le jour de l'ouverture.
@export var opening_guests: int = 3

@export_group("Saletés")
## Chance d'en laisser une à chaque trajet d'un client.
@export_range(0.0, 1.0) var mess_chance: float = 0.05
@export var mess_first_day: int = 2
@export var mess_max: int = 12
## Satisfaction perdue par saleté croisée, et nombre qui compte par client.
@export var mess_penalty: float = 4.0
@export var mess_seen_max: int = 4
## Multiplie la durée du nettoyage.
@export var mop_time: float = 1.0

@export_group("Piscine et enfants")
## Chance par minute qu'un enfant d'une famille présente sorte faire une bêtise.
@export_range(0.0, 0.1) var kid_chance: float = 0.0
## Minutes qu'il met à la faire, une fois sur place.
@export var kid_minutes: float = 20.0
@export var kid_joy: float = 3.0
## Multiplie la part des familles parmi les clients.
@export var family_rate: float = 1.0
@export var swim_minutes: float = 45.0
@export var swim_joy: float = 6.0
## Par personne et par baignade.
@export var swim_price: int = 3
## L'eau va de 0 (claire) à 100 (fermée). Trouble, elle déplaît.
@export var pool_dirt: float = 12.0
@export var pool_murky: float = 60.0
@export var pool_penalty: float = 6.0
@export var pool_minutes: float = 12.0
@export var pool_cost: int = 6
## Chance de laisser une flaque en sortant de l'eau.
@export_range(0.0, 1.0) var wet_chance: float = 0.0

@export_group("Auberge")
## Part de la dette prise chaque matin en intérêts.
@export_range(0.0, 0.1) var debt_interest: float = 0.0
## Tant que le toit fuit : chance d'une fuite de plus chaque jour.
@export_range(0.0, 1.0) var roof_leak_chance: float = 0.4
## Tant que la façade est abîmée : part des clients qui viennent quand même.
@export_range(0.1, 1.0) var facade_demand: float = 0.7

@export_group("Étoiles")
## Par étoile au-dessus de la première : supplément par nuit, satisfaction en
## moins à l'arrivée, patience en moins (0,08 : 8 %) et
## charges en plus par chambre.
@export var star_fee: int = 8
@export var star_demands: float = 5.0
@export_range(0.0, 0.2) var star_hurry: float = 0.08
@export var star_upkeep: int = 12
## Au-delà de `small_team` personnes, il faut ce nombre d'étoiles pour embaucher.
@export var hire_stars: int = 2

@export_group("Personnel")
@export var minutes_per_tile: float = 0.6
@export var clean_minutes: float = 35.0
@export var refresh_minutes: float = 18.0
@export var desk_minutes: float = 5.0
## Vider, charger ou ranger une machine.
@export var laundry_minutes: float = 5.0
@export var carry_clean: int = 2
@export var carry_dirty: int = 3

@export_group("Fatigue")
## Énergie perdue par minute de marche ou de travail (sur 100).
@export var fatigue_per_minute: float = 0.24
## En dessous, l'employé ralentit.
@export var tired_below: float = 40.0
## Vitesse d'un employé à bout de forces.
@export_range(0.1, 1.0) var exhausted_speed: float = 0.4
@export var break_minutes: float = 20.0
## Énergie rendue par une pause complète, puis par une nuit de repos entière.
@export var break_energy: float = 45.0
@export var night_energy: float = 65.0

@export_group("Équipe")
## Durée du travail quand c'est la spécialité de la personne.
@export_range(0.1, 1.0) var specialty_time: float = 0.7
@export var team_max: int = 4
## Un employé autonome attend ce temps sans ordre avant de choisir une tâche.
@export var initiative_minutes: float = 4.0
@export var small_team: int = 3
@export var training_price: int = 50
@export var training_max: int = 2
## Durée du travail multipliée par ceci à chaque niveau.
@export_range(0.1, 1.0) var training_time: float = 0.8
## Énergie dépensée par une formation, et durée de l'absence.
@export var training_energy: float = 15.0
@export var training_hours: float = 4.0
## Délai avant l'arrivée d'une personne débutante, puis déjà formée.
@export var hire_hours: float = 2.0
@export var hire_hours_skilled: float = 24.0

@export_group("Travaux")
## Chantiers en même temps. Livraisons, formations et embauches ne comptent pas.
@export var sites_max: int = 2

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

@export_group("Bar et jeux")
## Prix et coût par personne.
@export var drink_price: int = 9
@export var drink_cost: int = 2
@export var drink_minutes: float = 4.0
@export var sip_minutes: float = 25.0
@export var drink_patience: float = 45.0
@export var drink_joy: float = 4.0
@export var drink_penalty: float = 5.0
@export var play_price: int = 5
@export var play_minutes: float = 30.0
@export var play_joy: float = 4.0
## Les machines s'arrêtent quand la caisse est pleine.
@export var coins_max: int = 50
@export var coins_minutes: float = 4.0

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

@export_group("Habitués")
## Chance qu'un client à 5 étoiles entre au carnet, et places dans ce carnet.
@export_range(0.0, 1.0) var regular_chance: float = 0.3
@export var regular_max: int = 6
@export var regular_days_min: int = 2
@export var regular_days_max: int = 5
## Habitude respectée ou oubliée : effet sur la satisfaction, et pourboire.
@export var regular_bonus: float = 10.0
@export var regular_penalty: float = 20.0
@export var regular_tip: int = 15

@export_group("Demandes")
## Temps pour y répondre (le réveil a ses propres heures).
@export var request_minutes: float = 75.0
@export var request_bonus: float = 6.0
@export var request_penalty: float = 10.0
@export var request_tip: int = 8

@export_group("Objets")
## À zéro au départ : ce sont les objets de la boutique qui les augmentent.
@export var welcome: float = 0.0
@export var meal_joy: float = 0.0
@export var hall_wait: float = 1.0
@export var tip_jar: int = 0

@export_group("Chat")
## Vitesse à laquelle passe l'attente dans le hall, quand le chat est nourri.
@export_range(0.1, 1.0) var cat_patience: float = 0.75
@export var cat_food: int = 3
@export var cat_minutes: float = 4.0
## Temps qu'il laisse à la souris avant de bondir.
@export var cat_hunt_minutes: float = 25.0
@export_range(0.0, 1.0) var allergy_chance: float = 0.12
@export var cat_allergy_minutes: float = 5.0
@export var cat_allergy_penalty: float = 12.0

@export_group("Imprévus")
## Chance d'un événement de nuit, en plus des voisins bruyants.
@export_range(0.0, 1.0) var night_chance: float = 0.5
@export_range(0.0, 1.0) var critic_chance: float = 0.3
## Poids de l'avis d'un critique dans la réputation (0,15 pour les autres).
@export_range(0.0, 1.0) var critic_weight: float = 0.4
@export var relocate_bonus: float = 10.0
