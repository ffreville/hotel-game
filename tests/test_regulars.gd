class_name TestRegulars
extends TestCase
## Habitués : entrée au carnet, retours, habitudes, et sauvegarde.

const SALESMAN: GuestTypeData = preload("res://data/guests/salesman.tres")
const TRUCKER: GuestTypeData = preload("res://data/guests/trucker.tres")


func _sim() -> HotelSim:
	var sim := StartedHotel.make(1)
	sim.incidents.planned.clear()
	return sim


func _regular(sim: HotelSim, wish: Regular.Wish) -> Regular:
	var r := Regular.new()
	r.name = "Alix"
	r.type = SALESMAN
	r.wish = wish
	r.room_number = 101
	r.next_day = 99
	sim.regulars.book.append(r)
	return r


func _guest(sim: HotelSim, r: Regular) -> Guest:
	var g := Guest.new(SALESMAN)
	g.regular = r
	g.satisfaction = 78.0
	sim.guests.append(g)
	return g


func test_only_a_delighted_guest_joins_the_book() -> void:
	var sim := _sim()
	sim.rules.regular_chance = 1.0
	var g := Guest.new(SALESMAN)
	g.stars = 4
	sim.regulars.after_stay(sim, g, 101)
	check(sim.regulars.book.is_empty(), "4 étoiles ne suffisent pas")
	g.stars = 5
	g.critic = true
	sim.regulars.after_stay(sim, g, 101)
	check(sim.regulars.book.is_empty(), "jamais le critique")
	g.critic = false
	for i in 10:
		sim.regulars.after_stay(sim, g, 101)
	check_eq(sim.regulars.book.size(), sim.rules.regular_max, "carnet limité")
	var names := {}
	for r in sim.regulars.book:
		names[r.name] = true
		check(r.next_day > sim.day, "revient un autre jour")
	check_eq(names.size(), sim.rules.regular_max, "chacun son nom")


func test_noisy_guest_never_asks_for_quiet() -> void:
	var sim := _sim()
	sim.rules.regular_chance = 1.0
	for i in 40:
		sim.regulars.book.clear()
		var g := Guest.new(TRUCKER)
		g.stars = 5
		sim.regulars.after_stay(sim, g, 101)
		check(sim.regulars.book[0].wish != Regular.Wish.QUIET, "un bruyant veut du calme")


func test_returns_once_and_waits_for_his_room() -> void:
	var sim := _sim()
	var r := _regular(sim, Regular.Wish.ROOM)
	var others: Array[Room] = [sim.rooms[1], sim.rooms[3]]
	r.next_day = 5
	check(sim.regulars.returning(sim, [sim.rooms[0]] as Array[Room]).is_empty(), "trop tôt")
	sim.day = 5
	check(sim.regulars.returning(sim, others).is_empty(), "sa chambre est prise : il repousse")
	var free: Array[Room] = [sim.rooms[1], sim.rooms[0]]
	check_eq(sim.regulars.returning(sim, free), [r] as Array[Regular], "il revient")
	check_eq(free, [sim.rooms[1]] as Array[Room], "sa chambre lui est gardée")
	_guest(sim, r)
	check(sim.regulars.returning(sim, [sim.rooms[0]] as Array[Room]).is_empty(), "pas deux fois à la fois")


func test_wrong_room_is_noticed() -> void:
	var sim := _sim()
	var g := _guest(sim, _regular(sim, Regular.Wish.ROOM))
	g.room = sim.rooms[0]
	sim.regulars.check_room(sim, g)
	check(not g.wish_broken, "la bonne chambre")
	g.room = sim.rooms[3]
	sim.regulars.check_room(sim, g)
	check(g.wish_broken, "une autre chambre")
	g.room = null


func test_slow_meal_and_noise_are_noticed() -> void:
	var sim := _sim()
	var g := _guest(sim, _regular(sim, Regular.Wish.MEALS))
	sim.restaurant.feed(sim, g)
	check(not g.wish_broken, "servi vite")
	sim.regulars.disappoint(sim, g, Regular.Wish.QUIET)
	check(not g.wish_broken, "le bruit ne regarde pas celui-là")
	g.meal_waited = sim.rules.meal_patience * 0.8
	sim.restaurant.feed(sim, g)
	check(g.wish_broken, "servi trop tard")
	g.regular.wish = Regular.Wish.QUIET
	check(g.needs_quiet(), "celui qui aime le calme se plaint du bruit")


func test_breakfast_is_certain_for_who_loves_meals() -> void:
	var sim := _sim()
	sim.rules.breakfast_chance = 0.0
	var g := _guest(sim, _regular(sim, Regular.Wish.MEALS))
	sim.restaurant.plan_breakfast(sim, g)
	check_eq(g.meal, Guest.Meal.PLANNED, "toujours un petit-déjeuner")


func test_good_stay_pays_and_brings_him_back() -> void:
	var sim := _sim()
	var r := _regular(sim, Regular.Wish.ROOM)
	var g := _guest(sim, r)
	g.bill = 50
	var money := sim.money
	sim._leave_review(g)
	check_eq(sim.money - money, 50 + sim.rules.regular_tip, "note et pourboire")
	check_eq([r.visits, sim.record("welcomed"), sim.record("old_friend")], [1, 1, 1], "retour compté")
	check(r.next_day > sim.day and r.next_day < 99, "prochain retour prévu")
	check(sim.today["reviews"][-1]["title"] == "Alix", "avis à son nom")


func test_bad_stay_loses_him() -> void:
	var sim := _sim()
	var g := _guest(sim, _regular(sim, Regular.Wish.ROOM))
	g.wish_broken = true
	sim._leave_review(g)
	check_eq(g.stars, 3, "habitude oubliée")
	check(sim.regulars.book.is_empty(), "il ne reviendra plus")
	g = _guest(sim, _regular(sim, Regular.Wish.ROOM))
	g.state = Guest.State.LOBBY
	sim.refuse(g)
	check(sim.regulars.book.is_empty(), "refusé non plus")


func test_saved_with_the_game() -> void:
	var sim := _sim()
	var r := _regular(sim, Regular.Wish.QUIET)
	_guest(sim, r)
	r.visits = 3
	var data := SaveGame.encode(sim)
	var copy := SaveGame.decode(data)
	check_eq(copy.regulars.book[0].name, "Alix", "carnet gardé")
	check_eq(copy.regulars.book[0].visits, 3, "retours gardés")
	check(copy.guests[-1].regular == copy.regulars.book[0], "le client est bien celui du carnet")
	check(copy.regulars.book[0].type == SALESMAN, "son type aussi")
