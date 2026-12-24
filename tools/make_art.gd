extends SceneTree
## Dessine tout le pixel art PROVISOIRE dans assets/sprites/.
##
##   godot --headless --path . --script res://tools/make_art.gd
##
## Les noms et tailles de fichiers sont définitifs : les vrais graphismes
## remplaceront ces images une par une. Ne pas relancer l'outil ensuite sur
## des fichiers livrés (il écrase tout ce qu'il dessine).

const OUT: String = "res://assets/sprites/"
const INK: Color = Color("2a1f2d")
const CLEAR: Color = Color(0, 0, 0, 0)

const HEAD_FRONT: Array[String] = [
	"................",
	".....oooooo.....",
	"....ohhhhhho....",
	"...ohhhhhhhho...",
	"...ohhhhhhhho...",
	"...ohssssssho...",
	"...ohsessesho...",
	"...ossessesso...",
	"...osssssssso...",
	"....osssssso....",
	".....oooooo.....",
]
const HEAD_BACK: Array[String] = [
	"................",
	".....oooooo.....",
	"....ohhhhhho....",
	"...ohhhhhhhho...",
	"...ohhhhhhhho...",
	"...ohhhhhhhho...",
	"...ohhhhhhhho...",
	"...ohhhhhhhho...",
	"...ohhhhhhhho...",
	"....ohhhhhho....",
	".....oooooo.....",
]
const BODY: Array[String] = [
	"....ottaatto....",
	"...otttaattto...",
	"...otttaattto...",
	"...oTttaattTo...",
	"...osTtaatTso...",
	"....oTttttTo....",
	"....oppppppo....",
	"....oppppppo....",
]
const LEGS: Array = [
	["....oppooppo....", "....oppooppo....", "....obboobbo....", ".....oo..oo....."],
	["....oppooppo....", "....obbooppo....", ".....oo.obbo....", ".........oo....."],
	["....oppooppo....", "....oppoobbo....", "....obbo.oo.....", ".....oo........."],
]

const ICONS: Dictionary = {
	"icon_broom": ["........oo", ".......owo", "......owo.", ".....owo..", "...oowo...", "..oyyo....", ".oyyyyo...", "oyyyyyo...", "oyoyoyo...", ".o.o.o...."],
	"icon_linen_clean": ["..........", ".oooooooo.", "owwwwwwwwo", "owbbbbbbwo", ".oooooooo.", "owwwwwwwwo", "owbbbbbbwo", ".oooooooo.", "..........", ".........."],
	"icon_linen_dirty": ["..........", "...oooo...", "..onnwno..", ".onwnnnno.", ".onnnnwno.", "onwnnnnnno", "onnnwnnwno", "onnnnnnnno", ".oooooooo.", ".........."],
	"icon_star": ["....oo....", "...oyyo...", "...oyyo...", "oooyyyyooo", "oyyyyyyyyo", ".oyyyyyyo.", "..oyyyyo..", ".oyyooyyo.", ".oyo..oyo.", ".oo....oo."],
	"icon_star_empty": ["....oo....", "...ommo...", "...ommo...", "ooommmmooo", "ommmmmmmmo", ".ommmmmmo.", "..ommmmo..", ".ommoommo.", ".omo..omo.", ".oo....oo."],
	"icon_heart": ["..........", ".ooo..ooo.", "orrroorrro", "orwrrrrrro", "orrrrrrrro", ".orrrrrro.", "..orrrro..", "...orro...", "....oo....", ".........."],
	"icon_coin": ["...oooo...", "..oyyyyo..", ".oywyyyyo.", "oywyooyyyo", "oyyoyyyyyo", "oyyoyyyyyo", "oyyyooyyyo", ".oyyyyyyo.", "..oyyyyo..", "...oooo..."],
	"icon_clock": ["...oooo...", "..owwwwo..", ".owwowwwo.", "owwwowwwwo", "owwwowwwwo", "owwwooowwo", "owwwwwwwwo", ".owwwwwwo.", "..owwwwo..", "...oooo..."],
	"icon_plate": ["..........", "....oo....", "...oyyo...", "..oyyyyo..", ".oyywyyyo.", ".oyyyyyyo.", "oooooooooo", "owwwwwwwwo", ".oooooooo.", ".........."],
	"icon_dishes": ["..........", "..........", "..oooooo..", ".owwnnwwo.", "..oooooo..", ".owwwwwwo.", "..oooooo..", ".owwwwwwo.", "..oooooo..", ".........."],
	"icon_bell": ["....oo....", "...oyyo...", "..oyyyyo..", "..oyyyyo..", ".oywyyyyo.", ".oyyyyyyo.", "oyyyyyyyyo", "oooooooooo", "....oo....", ".........."],
	"icon_wrench": ["......oo..", ".....owo.o", "....owo.ow", "....owwowo", "....owwwo.", "...owwoo..", "..owwo....", ".owwo.....", "owwo......", ".oo......."],
	"icon_leak": ["....oo....", "....oo....", "...obbo...", "..obbbbo..", "..obbbbo..", ".obwbbbbo.", ".obwbbbbo.", ".obbbbbbo.", "..obbbbo..", "...oooo..."],
	"icon_bulb": ["...oooo...", "..oyyyyo..", ".oyyyyyyo.", ".oywyyyyo.", ".oywyyyyo.", "..oyyyyo..", "...oyyo...", "...owwo...", "...owwo...", "....oo...."],
	"icon_bolt": [".....ooo..", "....oyyo..", "...oyyo...", "..oyyo....", ".oyyyooo..", ".ooooyyo..", "....oyo...", "...oyo....", "..oyo.....", "..oo......"],
	"icon_mouse": ["..........", ".oo....oo.", "omno..onmo", "onnoooonno", ".onnnnnno.", ".onownono.", ".onnnnnno.", "..onrrno..", "...onno...", "....oo...."],
	"icon_kid": ["..oooooo..", ".oyyyyyyo.", "oyyyyyyyyo", "oywwwwwwyo", "owowwwwowo", "owwwwwwwwo", "owowwwwowo", "owwoooowwo", ".owwwwwwo.", "..oooooo.."],
	"icon_pool": ["..........", "..oo......", ".owwo.....", ".owwo.ooo.", "..ooo...o.", ".bb..bb..b", "b..bb..bb.", "..........", ".bb..bb..b", "b..bb..bb."],
	"icon_mop": ["........oo", ".......oyo", "......oyo.", ".....oyo..", "....oyo...", "..oooo....", ".owbwbo...", "owbwbwo...", "owobowo...", ".o.o.o...."],
	"icon_trash": ["...oooo...", "oooooooooo", "ommmmmmmmo", "oooooooooo", ".onmnnmno.", ".onmnnmno.", ".onmnnmno.", ".onmnnmno.", ".onmnnmno.", "..oooooo.."],
	"icon_question": ["..........", "...oooo...", "..orrrro..", "..oroorro.", "...o.orro.", "....orro..", "....oro...", "....ooo...", "....oro...", "....ooo..."],
	"icon_drink": [".oo.oo....", "owwowwo...", "owwwwwoo..", "oywywyooo.", "oyyyyyo.o.", "oyyyyyo.o.", "oyyyyyooo.", "oyyyyyo...", "ooooooo...", ".........."],
	"icon_games": ["..........", "....oo....", "...orro...", "...orro...", "....oo....", "....oo....", ".oooooooo.", "obbbbbbybo", "obbbbbbbbo", "oooooooooo"],
	"icon_coffee": ["..o..o....", "...o..o...", "..o..o....", "..........", "oooooooo..", "owwwwwwoo.", "owwwwwwo.o", "owwwwwwoo.", ".owwwwo...", "..oooo...."],
	"icon_anyone": ["...oooo...", "..owwwwo..", "..owwwwo..", "..owwwwo..", "...oooo...", "..owwwwo..", ".owwwwwwo.", ".owwwwwwo.", ".owwwwwwo.", ".oooooooo."],
	"icon_noise": ["....oo...r", "...owo..r.", "oooowo.r..", "owwwwo....", "owwwwo.rrr", "owwwwo....", "oooowo.r..", "...owo..r.", "....oo...r", ".........."],
	"icon_light_sleep": ["...ooo....", "..obbo....", ".obbo.....", "obbbo.....", "obbbo.....", "obbbbo..oo", ".obbbboobo", ".obbbbbbo.", "..obbbbo..", "...oooo..."],
	"icon_cat": ["o........o", "oco....oco", "occoooocco", "occcccccco", "ococcccoco", "occcccccco", "occcrrccco", ".occcccco.", "..oooooo..", ".........."],
	"icon_bowl": ["..........", "..........", "....oo....", "..occcco..", ".occcccco.", "oooooooooo", "orrrrrrrro", "orwrwrwrro", ".orrrrrro.", "..oooooo.."],
	"icon_rug": ["..........", "..........", "oooooooooo", "oyryryryro", "orrrrrrrro", "oyrwwwwryo", "orrrrrrrro", "oyryryryro", "oooooooooo", ".........."],
	"icon_radio": ["......oo..", ".....oo...", "....oo....", "oooooooooo", "onnnnnnnno", "onooonyyno", "onowonnnno", "onooonyyno", "onnnnnnnno", "oooooooooo"],
	"icon_fish": ["..........", "..........", "...oooo...", "o.occccoo.", "coccccowco", "cccccccccc", "coccccccco", "o.occccoo.", "...oooo...", ".........."],
	"icon_painting": ["..........", "oooooooooo", "oyyyyyyyyo", "oybbbbyyyo", "oybbbwwbyo", "oybnnbbbyo", "oynnnnnbyo", "oyyyyyyyyo", "oooooooooo", ".........."],
	"icon_pillow": ["..........", "..........", ".oooooooo.", "owwwwwwwwo", "owwwwwwwwo", "owwwwwwwwo", "owbwwwwbwo", "owwbbbbwwo", ".oooooooo.", ".........."],
	"icon_taxi": ["..........", "...oooo...", "...owwo...", "..oooooo..", ".obbobbbo.", "oyyyyyyyyo", "oyoyoyoyyo", "oyyyyyyyyo", ".oooooooo.", "..oo..oo.."],
	"icon_alarm": [".oo....oo.", "orroooorro", "oroowwooro", ".owwowwwo.", "owwwowwwwo", "owwwoowwwo", "owwwwwwwwo", ".owwwwwwo.", "..oooooo..", ".oo....oo."],
}
## Le chat, tourné vers la droite : assis, deux pas, roulé en boule.
const CAT: Array = [
	[".......o...o..", ".......oo.oo..", ".......occcco.", ".......ococco.", "......occcwwo.", ".o...occcwwo..", "oco.odccccwo..", "oco.occdccwo..", "oco.odccccwo..", ".ocoocccdcwo..", "..occcccccoco.", "...ooooooooo.."],
	["..............", ".........o..o.", "oo.......ooooo", "oco......occoo", ".oco.....occcw", "..oooooooocco.", "..occdccdccco.", "..occdccdcco..", "..occwwwwcco..", "..ocooooooco..", ".oco......oco.", ".oo........oo."],
	["..............", ".........o..o.", "oo.......ooooo", "oco......occoo", ".oco.....occcw", "..oooooooocco.", "..occdccdccco.", "..occdccdcco..", "..occwwwwcco..", "..oocooocoo...", "...oco.oco....", "....oo..oo...."],
	["..............", "..............", "..............", "..............", "..............", "....oooooo....", "..oocdccdcoo..", ".occdccdccoco.", ".occcccccocco.", ".occcoocccoco.", "..oowwwwwcoo..", "...oooooooo..."],
]
const ICON_COLORS: Dictionary = {
	"o": INK, "w": Color("fff8e7"), "y": Color("f2b84b"), "b": Color("8ec3dd"),
	"c": Color("e8873a"), "d": Color("a85a24"), "n": Color("a98f6a"), "m": Color("5a4560"), "r": Color("d9484f"),
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_tiles()
	_themes()
	_furniture()
	_characters()
	for icon_name: String in ICONS:
		var img := _new(10, 10)
		_ascii(img, ICONS[icon_name], ICON_COLORS, Vector2i.ZERO)
		_save(img, icon_name)
	var cat := _new(14 * CAT.size(), 12)
	for i in CAT.size():
		_ascii(cat, CAT[i], ICON_COLORS, Vector2i(14 * i, 0))
	_save(cat, "cat")
	print("Pixel art provisoire écrit dans ", OUT)
	quit(0)


# --- Outils de dessin -------------------------------------------------------------

func _new(w: int, h: int, fill: Color = CLEAR) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	return img


func _save(img: Image, sprite_name: String) -> void:
	img.save_png(OUT + sprite_name + ".png")


func _box(img: Image, x: int, y: int, w: int, h: int, fill: Color, outline: Color = INK) -> void:
	img.fill_rect(Rect2i(x, y, w, h), outline)
	img.fill_rect(Rect2i(x + 1, y + 1, w - 2, h - 2), fill)


func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


func _disc(img: Image, cx: float, cy: float, r: float, fill: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			if d <= r - 1.0:
				img.set_pixel(x, y, fill)
			elif d <= r:
				img.set_pixel(x, y, INK)


func _ascii(img: Image, rows: Array, colors: Dictionary, at: Vector2i) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if colors.has(row[x]):
				img.set_pixel(at.x + x, at.y + y, colors[row[x]])


# --- Décor ------------------------------------------------------------------------

func _tiles() -> void:
	# Hall : damier chaud.
	var lobby := _new(16, 16, Color("e9cfa0"))
	_rect(lobby, 0, 0, 8, 8, Color("dfc08c"))
	_rect(lobby, 8, 8, 8, 8, Color("dfc08c"))
	_save(lobby, "floor_lobby")
	# Couloir : moquette.
	var corridor := _new(16, 16, Color("a8434a"))
	for p: Vector2i in [Vector2i(3, 3), Vector2i(11, 11)]:
		_rect(corridor, p.x, p.y, 2, 2, Color("c9714f"))
		_rect(corridor, p.x - 1, p.y + 1, 4, 1, Color("bd5b4d"))
	_save(corridor, "floor_corridor")
	# Chambres : parquet.
	var parquet := _new(16, 16, Color("c98f5a"))
	for y: int in [3, 7, 11, 15]:
		_rect(parquet, 0, y, 16, 1, Color("b27a49"))
	for p: Vector2i in [Vector2i(5, 0), Vector2i(12, 4), Vector2i(3, 8), Vector2i(9, 12)]:
		_rect(parquet, p.x, p.y, 1, 3, Color("b27a49"))
	_save(parquet, "floor_room")
	# Service : carrelage froid.
	var service := _new(16, 16, Color("b9c9cf"))
	_rect(service, 0, 15, 16, 1, Color("9db1ba"))
	_rect(service, 15, 0, 1, 16, Color("9db1ba"))
	_rect(service, 0, 7, 16, 1, Color("a9bcc4"))
	_rect(service, 7, 0, 1, 16, Color("a9bcc4"))
	_save(service, "floor_service")

	_save(_new(16, 16, Color("453347")), "wall_top")
	var warm := _new(16, 16, Color("d9a05b"))
	for x: int in [1, 5, 9, 13]:
		_rect(warm, x, 4, 2, 9, Color("e3b06d"))
	_rect(warm, 0, 0, 16, 4, Color("453347"))
	_rect(warm, 0, 4, 16, 1, Color("f1cf94"))
	_rect(warm, 0, 13, 16, 3, Color("8a5a3c"))
	_rect(warm, 0, 13, 16, 1, Color("a9744c"))
	_save(warm, "wall_face")
	var cold := _new(16, 16, Color("8fa9b5"))
	_rect(cold, 0, 0, 16, 4, Color("453347"))
	_rect(cold, 0, 9, 16, 4, Color("7893a1"))
	_rect(cold, 0, 13, 16, 3, Color("5c7583"))
	_save(cold, "wall_face_service")

	var door := _new(16, 16)
	_rect(door, 0, 0, 16, 4, Color("453347"))
	_rect(door, 0, 4, 2, 12, Color("6b4530"))
	_rect(door, 14, 4, 2, 12, Color("6b4530"))
	_rect(door, 2, 4, 12, 3, Color("4a2f2a"))
	_rect(door, 2, 14, 12, 2, Color("8a5a3c"))
	_save(door, "door_room")
	var mat := _new(16, 16, Color("5f8f5a"))
	_rect(mat, 0, 0, 16, 2, Color("453347"))
	_rect(mat, 0, 14, 16, 2, Color("453347"))
	for y: int in [4, 7, 10]:
		_rect(mat, 2, y, 12, 1, Color("7bab70"))
	_save(mat, "entrance")
	# Jardin autour de l'hôtel.
	var garden := _new(16, 16, Color("4c7350"))
	for p: Vector2i in [Vector2i(3, 4), Vector2i(11, 9), Vector2i(6, 13)]:
		_rect(garden, p.x, p.y, 1, 2, Color("65915f"))
		_rect(garden, p.x + 2, p.y, 1, 2, Color("65915f"))
		_rect(garden, p.x + 1, p.y + 1, 1, 2, Color("65915f"))
	_rect(garden, 13, 2, 1, 1, Color("f2b84b"))
	_save(garden, "garden")
	# Restaurant : carreaux bordeaux et crème.
	var dining := _new(16, 16, Color("efe0c0"))
	_rect(dining, 0, 0, 8, 8, Color("b9656a"))
	_rect(dining, 8, 8, 8, 8, Color("b9656a"))
	_save(dining, "floor_restaurant")
	# Bar : lames sombres. Jeux : moquette étoilée.
	var planks := _new(16, 16, Color("7a4d38"))
	for y: int in [3, 7, 11, 15]:
		_rect(planks, 0, y, 16, 1, Color("643c2e"))
	for p: Vector2i in [Vector2i(3, 0), Vector2i(10, 4), Vector2i(6, 8), Vector2i(13, 12)]:
		_rect(planks, p.x, p.y, 1, 3, Color("643c2e"))
	_save(planks, "floor_bar")
	var carpet := _new(16, 16, Color("463a78"))
	for p: Vector2i in [Vector2i(3, 3), Vector2i(11, 10)]:
		_rect(carpet, p.x, p.y - 1, 1, 3, Color("8a6fc0"))
		_rect(carpet, p.x - 1, p.y, 3, 1, Color("8a6fc0"))
	_rect(carpet, 12, 2, 1, 1, Color("f2b84b"))
	_rect(carpet, 4, 12, 1, 1, Color("6fa8c9"))
	_save(carpet, "floor_games")
	var neon := _new(16, 16, Color("5b4a94"))
	_rect(neon, 0, 0, 16, 4, Color("453347"))
	_rect(neon, 0, 6, 16, 1, Color("e58fc0"))
	_rect(neon, 0, 13, 16, 3, Color("352b5c"))
	_save(neon, "wall_face_games")
	# Porte ouverte dans un mur de côté : montants en haut et en bas.
	var side := _new(16, 16)
	_rect(side, 0, 0, 16, 2, Color("6b4530"))
	_rect(side, 0, 14, 16, 2, Color("453347"))
	_rect(side, 0, 13, 16, 1, Color("6b4530"))
	_rect(side, 0, 2, 16, 11, Color("c98f5a"))
	for y: int in [5, 9]:
		_rect(side, 0, y, 16, 1, Color("b27a49"))
	_save(side, "door_side")


## Hôtels à thème : sols et murs de l'auberge, ruines, vignettes du menu.
func _themes() -> void:
	var beam := Color("6b4530")
	var planks := _new(16, 16, Color("b98352"))
	for y: int in [3, 7, 11, 15]:
		_rect(planks, 0, y, 16, 1, Color("9c6b40"))
	for p: Vector2i in [Vector2i(2, 0), Vector2i(10, 4), Vector2i(5, 8), Vector2i(13, 12)]:
		_rect(planks, p.x, p.y, 1, 3, Color("9c6b40"))
	_save(planks, "floor_lobby_inn")
	var slabs := _new(16, 16, Color("a39a8c"))
	for r: Rect2i in [Rect2i(0, 7, 16, 1), Rect2i(0, 15, 16, 1), Rect2i(6, 0, 1, 7), Rect2i(12, 8, 1, 7)]:
		slabs.fill_rect(r, Color("7f766c"))
	_rect(slabs, 1, 1, 3, 1, Color("b8b0a2"))
	_rect(slabs, 3, 9, 4, 1, Color("b8b0a2"))
	_save(slabs, "floor_corridor_inn")
	var clay := _new(16, 16, Color("c2714a"))
	for r: Rect2i in [Rect2i(0, 7, 16, 1), Rect2i(0, 15, 16, 1), Rect2i(7, 0, 1, 16), Rect2i(15, 0, 1, 16)]:
		clay.fill_rect(r, Color("a65c3b"))
	_save(clay, "floor_restaurant_inn")
	var timber := _new(16, 16, Color("ead9b8"))
	_rect(timber, 0, 0, 16, 4, Color("453347"))
	_rect(timber, 0, 4, 16, 2, beam)
	_rect(timber, 0, 13, 16, 3, beam)
	_rect(timber, 0, 6, 2, 7, beam)
	for i in 7:
		_rect(timber, 5 + i, 12 - i, 2, 1, beam)
	_save(timber, "wall_face_inn")

	# Chambre en ruine : plancher défoncé, poutre tombée, gravats.
	var ruin := _new(64, 48, Color("6d5442"))
	for y in range(3, 48, 4):
		_rect(ruin, 0, y, 64, 1, Color("594334"))
	for r: Rect2i in [Rect2i(8, 9, 13, 8), Rect2i(40, 28, 16, 10), Rect2i(33, 5, 8, 5)]:
		ruin.fill_rect(r, INK)
		ruin.fill_rect(Rect2i(r.position + Vector2i(1, 1), r.size - Vector2i(3, 2)), Color("3b2b33"))
	for i in 34:
		_rect(ruin, 14 + i, 38 - i, 5, 3, Color("8a5a3c"))
		_rect(ruin, 14 + i, 41 - i, 5, 1, INK)
	for p: Vector2i in [Vector2i(4, 36), Vector2i(9, 40), Vector2i(53, 8), Vector2i(48, 12), Vector2i(57, 14), Vector2i(27, 6)]:
		_box(ruin, p.x, p.y, 6, 5, Color("a39a8c"))
	_save(ruin, "ruin")
	var web := _new(16, 16)
	for i in 14:
		web.set_pixel(i, i, Color("d9d2c8"))
		web.set_pixel(i, i / 3, Color("d9d2c8"))
		web.set_pixel(i / 3, i, Color("d9d2c8"))
	for reach: int in [5, 9]:
		for i in reach + 1:
			web.set_pixel(i, reach - i / 2, Color("d9d2c8"))
			web.set_pixel(reach - i / 2, i, Color("d9d2c8"))
	_save(web, "cobweb")
	var bucket := _new(16, 16)
	_box(bucket, 4, 6, 9, 8, Color("8fa9b5"))
	_rect(bucket, 5, 7, 7, 2, Color("8ec3dd"))
	_rect(bucket, 8, 1, 1, 3, Color("8ec3dd"))
	_save(bucket, "bucket")
	var ivy := _new(16, 16)
	for p: Vector2i in [Vector2i(1, 4), Vector2i(5, 6), Vector2i(9, 4), Vector2i(12, 7), Vector2i(4, 10), Vector2i(10, 11)]:
		_rect(ivy, p.x, p.y, 3, 3, Color("4c7350"))
		_rect(ivy, p.x + 1, p.y, 1, 1, Color("7bab70"))
	_save(ivy, "ivy")

	_portrait("hotel_classic", Color("e3b06d"), Color("d9484f"), false)
	_portrait("hotel_inn", Color("ead9b8"), Color("8a5a3c"), true)
	_portrait("hotel_city", Color("a9744c"), Color("5a4560"), false, true)

	# Crassebourg : béton, vieux lino, carrelage gris et briques taguées.
	var concrete := _new(16, 16, Color("b5b1a6"))
	_rect(concrete, 0, 15, 16, 1, Color("99958b"))
	_rect(concrete, 15, 0, 1, 16, Color("99958b"))
	for p: Vector2i in [Vector2i(3, 5), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 7), Vector2i(11, 11), Vector2i(12, 3)]:
		_rect(concrete, p.x, p.y, 1, 1, Color("8a867c"))
	_save(concrete, "floor_lobby_city")
	var lino := _new(16, 16, Color("7f9a86"))
	_rect(lino, 0, 0, 8, 8, Color("8ba692"))
	_rect(lino, 8, 8, 8, 8, Color("8ba692"))
	_save(lino, "floor_corridor_city")
	var tiles := _new(16, 16, Color("d2cfc4"))
	_rect(tiles, 0, 0, 8, 8, Color("7d8794"))
	_rect(tiles, 8, 8, 8, 8, Color("7d8794"))
	_save(tiles, "floor_restaurant_city")
	var bricks := _new(16, 16, Color("a8604a"))
	for y: int in [6, 9, 12]:
		_rect(bricks, 0, y, 16, 1, Color("874a3a"))
	for p: Vector2i in [Vector2i(5, 4), Vector2i(13, 4), Vector2i(1, 7), Vector2i(9, 7), Vector2i(5, 10), Vector2i(13, 10)]:
		_rect(bricks, p.x, p.y, 1, 2, Color("874a3a"))
	_rect(bricks, 0, 0, 16, 4, Color("453347"))
	_rect(bricks, 0, 13, 16, 3, Color("5a4560"))
	_save(bricks, "wall_face_city")
	_messes()
	_resort()


## Le resort : sable, turquoise, murs blancs, et la piscine.
func _resort() -> void:
	_portrait("hotel_resort", Color("fff8e7"), Color("3fa7a0"), false, false, true)
	var sand := _new(16, 16, Color("f0d9a8"))
	_rect(sand, 0, 15, 16, 1, Color("dcc08a"))
	_rect(sand, 15, 0, 1, 16, Color("dcc08a"))
	_rect(sand, 4, 5, 2, 1, Color("fae9c4"))
	_save(sand, "floor_lobby_resort")
	var carpet := _new(16, 16, Color("e08a6a"))
	for p: Vector2i in [Vector2i(3, 3), Vector2i(11, 11)]:
		_rect(carpet, p.x, p.y - 1, 1, 3, Color("f5b89a"))
		_rect(carpet, p.x - 1, p.y, 3, 1, Color("f5b89a"))
	_save(carpet, "floor_corridor_resort")
	var check := _new(16, 16, Color("fff8e7"))
	_rect(check, 0, 0, 8, 8, Color("7cc4bc"))
	_rect(check, 8, 8, 8, 8, Color("7cc4bc"))
	_save(check, "floor_restaurant_resort")
	var white := _new(16, 16, Color("fff8e7"))
	_rect(white, 0, 0, 16, 4, Color("453347"))
	_rect(white, 0, 4, 16, 1, Color("d9d2c8"))
	_rect(white, 0, 13, 16, 3, Color("3fa7a0"))
	_save(white, "wall_face_resort")
	var deck := _new(16, 16, Color("e6dcc8"))
	_rect(deck, 0, 7, 16, 1, Color("cbbfa6"))
	_rect(deck, 0, 15, 16, 1, Color("cbbfa6"))
	_rect(deck, 7, 0, 1, 7, Color("cbbfa6"))
	_rect(deck, 15, 8, 1, 7, Color("cbbfa6"))
	_save(deck, "floor_pool")
	var pump := _new(16, 22)
	_box(pump, 1, 4, 14, 18, Color("8fa9b5"))
	_disc(pump, 8, 11, 3.5, Color("fff8e7"))
	_rect(pump, 8, 9, 1, 3, Color("d9484f"))
	_rect(pump, 3, 18, 10, 1, Color("5c7583"))
	_box(pump, 4, 0, 4, 5, Color("3fa7a0"))
	_save(pump, "pool_pump")
	var chair := _new(16, 16)
	_box(chair, 2, 1, 12, 14, Color("fff8e7"))
	for y: int in [5, 8, 11]:
		_rect(chair, 3, y, 10, 2, Color("d9484f"))
	_box(chair, 4, 2, 8, 3, Color("f2b84b"))
	_save(chair, "deck_chair")
	var parasol := _new(16, 30)
	_rect(parasol, 7, 10, 2, 19, Color("8a5a3c"))
	_disc(parasol, 8, 8, 7.5, INK)
	_disc(parasol, 8, 8, 6.5, Color("d9484f"))
	_rect(parasol, 6, 2, 4, 8, Color("fff8e7"))
	_rect(parasol, 0, 10, 16, 6, Color.TRANSPARENT)
	_rect(parasol, 1, 9, 14, 1, INK)
	_rect(parasol, 7, 10, 2, 19, Color("8a5a3c"))
	_save(parasol, "parasol")
	_puddle("mess_water", Color("7fc4e0"), Color("fff8e7"), Color("a9dcee"))
	var broken := _new(16, 16)
	_rect(broken, 2, 8, 11, 5, Color("5a3825"))
	for p: Vector2i in [Vector2i(1, 6), Vector2i(6, 11), Vector2i(12, 7), Vector2i(10, 12)]:
		_box(broken, p.x, p.y, 4, 3, Color("c2714a"))
	_rect(broken, 5, 4, 3, 5, Color("4c7350"))
	_rect(broken, 8, 6, 3, 2, Color("7bab70"))
	_save(broken, "damage_broken")
	var pen := _new(16, 16)
	for p: Vector2i in [Vector2i(2, 6), Vector2i(3, 5), Vector2i(4, 6), Vector2i(3, 7), Vector2i(3, 8), Vector2i(2, 10), Vector2i(4, 10)]:
		_rect(pen, p.x, p.y, 1, 1, Color("d9484f"))
	for i in 7:
		_rect(pen, 7 + i, 7 + (i % 3), 1, 2, Color("4a5f8f"))
	_rect(pen, 8, 11, 6, 1, Color("9b5fa5"))
	_rect(pen, 12, 5, 2, 2, Color("e8873a"))
	_save(pen, "damage_drawing")


## Les saletés au sol (Mess.SPRITES).
func _messes() -> void:
	var mud := _new(16, 16)
	for p: Vector2i in [Vector2i(2, 3), Vector2i(9, 1), Vector2i(4, 10), Vector2i(11, 8)]:
		_rect(mud, p.x, p.y, 3, 4, Color("6b4530"))
		_rect(mud, p.x, p.y + 5, 3, 1, Color("6b4530"))
	_save(mud, "mess_mud")
	_puddle("mess_vomit", Color("a9b04a"), Color("c9d06a"), Color("d08a3c"))
	_puddle("mess_pee", Color("e3cf4a"), Color("f5ea96"), Color("f5ea96"))
	var food := _new(16, 16)
	_disc(food, 6, 8, 4.5, Color("fff8e7"))
	_rect(food, 4, 6, 3, 3, Color("c2714a"))
	for p: Vector2i in [Vector2i(11, 5), Vector2i(12, 10), Vector2i(9, 13), Vector2i(2, 13)]:
		_rect(food, p.x, p.y, 2, 2, Color("d9484f"))
	_rect(food, 12, 7, 2, 1, Color("5f8f5a"))
	_save(food, "mess_food")
	var junk := _new(16, 16)
	_box(junk, 2, 8, 5, 6, Color("d9484f"))
	_box(junk, 9, 3, 5, 4, Color("fff8e7"))
	_box(junk, 9, 10, 6, 4, Color("8ec3dd"))
	_rect(junk, 4, 3, 2, 2, Color("f2b84b"))
	_save(junk, "mess_trash")


func _puddle(sprite_name: String, fill: Color, shine: Color, bits: Color) -> void:
	var img := _new(16, 16)
	for r: Rect2i in [Rect2i(3, 5, 10, 7), Rect2i(1, 7, 13, 4), Rect2i(6, 3, 5, 10), Rect2i(13, 12, 2, 2)]:
		img.fill_rect(r, fill)
	_rect(img, 4, 6, 4, 1, shine)
	for p: Vector2i in [Vector2i(9, 8), Vector2i(5, 10), Vector2i(10, 5)]:
		_rect(img, p.x, p.y, 2, 1, bits)
	_save(img, sprite_name)


## Façade vue de face, pour l'écran de sélection. En ruine : volets
## condamnés, trou dans le toit, lierre.
func _portrait(sprite_name: String, wall: Color, roof: Color, old: bool, dirty: bool = false, sunny: bool = false) -> void:
	var img := _new(150, 62, Color("a3a08e") if dirty else Color("9fd8e8") if sunny else Color("f4c9a0") if not old else Color("9db1ba"))
	_rect(img, 0, 50, 150, 12, Color("4c7350"))
	_disc(img, 128, 12, 6, Color("fff8e7"))
	_box(img, 25, 22, 100, 34, wall)
	for i in 12:
		_rect(img, 20 + i, 22 - i, 110 - 2 * i, 1, INK if i in [0, 11] else roof)
	for i in 6:
		var x := 31 + 16 * i + (4 if i > 2 else 0)
		_box(img, x, 26, 9, 9, Color("f2b84b") if not old or i == 0 else Color("3b2b33"))
		if old and i > 1:
			_rect(img, x - 1, 28, 11, 2, Color("8a5a3c"))
			_rect(img, x - 1, 32, 11, 2, Color("8a5a3c"))
		if i not in [2, 3]:
			_box(img, x, 41, 9, 9, Color("8ec3dd") if not old else Color("3b2b33"))
	_box(img, 69, 40, 13, 16, Color("8a5a3c"))
	_rect(img, 78, 48, 2, 2, Color("f2b84b"))
	if old:
		_box(img, 92, 13, 14, 6, Color("3b2b33"))
		for x in [26, 60, 118]:
			for y in range(24, 54, 4):
				_rect(img, x + (y / 4) % 2 * 2, y, 4, 3, Color("4c7350"))
	else:
		_box(img, 55, 34, 41, 7, Color("d9484f"))
		for i in 5:
			_rect(img, 60 + 7 * i, 36, 3, 3, Color("f2b84b"))
	if sunny:
		_rect(img, 0, 50, 150, 12, Color("f0d9a8"))
		_box(img, 34, 56, 82, 8, Color("6fb8d9"))
		for x: int in [27, 121]:
			_rect(img, x, 28, 2, 26, Color("8a5a3c"))
			for i in 7:
				_rect(img, x - i, 26 + absi(i - 3) / 2, 1, 3, Color("4c7350"))
				_rect(img, x + 1 + i, 26 + absi(i - 3) / 2, 1, 3, Color("65915f"))
	if dirty:
		# Immeubles, sacs-poubelle et flaques.
		_rect(img, 0, 50, 150, 12, Color("7d7a72"))
		for x: int in [16, 30, 104, 122]:
			_disc(img, x, 53, 5, Color("3b2b33"))
			_rect(img, x - 1, 47, 2, 2, Color("3b2b33"))
		for x: int in [48, 90]:
			_rect(img, x, 57, 10, 2, Color("8a9a4a"))
	_save(img.get_region(Rect2i(10, 0, 130, 62)), sprite_name)


func _furniture() -> void:
	var wood := Color("9a6240")
	var wood_light := Color("bb7f52")

	var desk := _new(48, 24)
	_box(desk, 0, 4, 48, 20, wood)
	_rect(desk, 1, 5, 46, 7, wood_light)
	_rect(desk, 1, 12, 46, 1, INK)
	for x: int in [6, 18, 30]:
		_box(desk, x, 14, 11, 8, Color("85522f"), Color("6b4530"))
	_disc(desk, 38.0, 6.0, 4.0, Color("f2b84b"))
	_box(desk, 8, 2, 12, 8, Color("fff8e7"))
	_rect(desk, 13, 3, 1, 6, Color("cdb592"))
	_save(desk, "desk")

	var plant := _new(16, 24)
	_disc(plant, 8.0, 8.0, 7.0, Color("5f9e5a"))
	for p: Vector2i in [Vector2i(5, 5), Vector2i(10, 6), Vector2i(7, 10), Vector2i(4, 9)]:
		_rect(plant, p.x, p.y, 2, 2, Color("8cc47c"))
	_box(plant, 4, 14, 8, 9, Color("c9714f"))
	_save(plant, "plant")

	# Table du restaurant : mise, puis à débarrasser.
	var dining := _new(32, 20)
	for i in 2:
		_box(dining, i * 16, 2, 16, 13, Color("fff8e7"))
		_rect(dining, i * 16 + 1, 12, 14, 2, Color("cdb592"))
		_rect(dining, i * 16 + 7, 15, 2, 5, INK)
	_box(dining, 6, 4, 4, 5, Color("6fb868"))
	_box(dining, 18, 4, 7, 6, Color.WHITE, Color("9a8c98"))
	_rect(dining, 20, 6, 3, 2, Color("a98f6a"))
	_box(dining, 26, 5, 4, 5, Color("8ec3dd"))
	_save(dining, "dining_table")

	var fridge := _new(16, 26)
	_box(fridge, 0, 0, 16, 26, Color("d3dde1"))
	_rect(fridge, 1, 9, 14, 1, INK)
	_rect(fridge, 12, 4, 1, 4, INK)
	_rect(fridge, 12, 12, 1, 6, INK)
	_save(fridge, "fridge")

	var stove := _new(16, 20)
	_box(stove, 0, 2, 16, 18, Color("5c7583"))
	_rect(stove, 1, 3, 14, 6, Color("3b2c3f"))
	_box(stove, 3, 0, 10, 7, Color("c3d1d6"))
	_box(stove, 3, 11, 10, 7, Color("e8873a"))
	_save(stove, "stove")
	# Version achetée : deux marmites et un liseré doré.
	_rect(stove, 1, 3, 14, 6, Color("3b2c3f"))
	_box(stove, 1, 0, 7, 7, Color("c3d1d6"))
	_box(stove, 8, 0, 7, 7, Color("e0a05a"))
	_rect(stove, 1, 9, 14, 2, Color("f2b84b"))
	_save(stove, "stove_plus")

	# Objets de la boutique. L'aquarium a deux images : le poisson bouge.
	var aquarium := _new(32, 24)
	for i in 2:
		var x := 16 * i
		_box(aquarium, x, 13, 16, 11, wood)
		_box(aquarium, x, 1, 16, 13, Color("6fa8c9"))
		_rect(aquarium, x + 1, 2, 14, 2, Color("b8dcea"))
		_rect(aquarium, x + 1, 11, 14, 2, Color("cdb592"))
		_rect(aquarium, x + 12, 6, 1, 5, Color("5f9e5a"))
		_rect(aquarium, x + 11, 8, 1, 3, Color("8cc47c"))
		_rect(aquarium, x + 3 + 3 * i, 6, 4, 2, Color("e8873a"))
		_rect(aquarium, x + 2 + 3 * i, 5, 1, 4, Color("e8873a"))
		_rect(aquarium, x + 6 - 2 * i, 9, 2, 1, Color("f2b84b"))
	_save(aquarium, "aquarium")

	var counter_bar := _new(64, 22)
	_box(counter_bar, 0, 3, 64, 19, Color("7a3f3a"))
	_rect(counter_bar, 1, 4, 62, 5, wood_light)
	_rect(counter_bar, 1, 9, 62, 1, INK)
	for x: int in [4, 19, 34, 49]:
		_box(counter_bar, x, 12, 11, 7, Color("93504a"), Color("5a2c2c"))
	# Pompe à bière et verres.
	_box(counter_bar, 41, 0, 5, 7, Color("f2b84b"))
	_box(counter_bar, 26, 2, 4, 5, Color("b8dcea"))
	_box(counter_bar, 30, 2, 4, 5, Color("b8dcea"))
	_save(counter_bar, "bar_counter")
	var bottles := _new(64, 14)
	_rect(bottles, 0, 11, 64, 2, Color("6b4530"))
	var colors: Array[Color] = [Color("6fb868"), Color("e8873a"), Color("8ec3dd"), Color("d9484f"), Color("f2b84b")]
	for i in 10:
		var x := 2 + i * 6
		_box(bottles, x, 5, 4, 7, colors[i % 5])
		_rect(bottles, x + 1, 3, 2, 2, INK)
	_save(bottles, "bar_shelf")
	var high_table := _new(16, 18)
	_box(high_table, 1, 1, 14, 9, wood_light)
	_rect(high_table, 2, 7, 12, 2, wood)
	_rect(high_table, 7, 10, 2, 6, INK)
	_rect(high_table, 4, 16, 8, 2, INK)
	_box(high_table, 5, 2, 5, 4, Color("f2b84b"))
	_save(high_table, "bar_table")
	var arcade := _new(32, 26)
	for i in 2:
		var x := 16 * i
		_box(arcade, x + 1, 0, 14, 26, Color("d9484f"))
		_rect(arcade, x + 2, 1, 12, 3, Color("f2b84b"))
		_box(arcade, x + 3, 5, 10, 9, Color("1b2350"))
		_rect(arcade, x + (5 if i == 0 else 8), 7, 2, 2, Color("6fb868"))
		_rect(arcade, x + (9 if i == 0 else 5), 11, 2, 1, Color("fff8e7"))
		_box(arcade, x + 1, 14, 14, 5, Color("5a4560"))
		_rect(arcade, x + 4, 15, 2, 2, Color("f2b84b"))
		_rect(arcade, x + 9, 15, 2, 2, Color("8ec3dd"))
		_rect(arcade, x + 6, 21, 4, 2, INK)
	_save(arcade, "arcade")
	var football := _new(32, 20)
	_box(football, 1, 2, 30, 12, wood)
	_rect(football, 4, 4, 24, 7, Color("5f9e5a"))
	_rect(football, 16, 4, 1, 7, Color("fff8e7"))
	for i in 4:
		_rect(football, 7 + i * 6, 1, 1, 13, Color("c3d1d6"))
		_rect(football, 6 + i * 6, 5 + (i % 2) * 3, 3, 2, Color("d9484f") if i % 2 == 0 else Color("6fa8c9"))
	for x: int in [3, 27]:
		_rect(football, x, 14, 2, 6, INK)
	_save(football, "table_football")

	var radio := _new(16, 24)
	_box(radio, 1, 12, 14, 12, wood)
	_rect(radio, 2, 13, 12, 2, wood_light)
	_rect(radio, 11, 0, 1, 5, INK)
	_box(radio, 1, 4, 14, 9, Color("a8434a"))
	_box(radio, 3, 6, 5, 5, Color("cdb592"))
	_rect(radio, 9, 6, 4, 2, Color("f2b84b"))
	_rect(radio, 9, 9, 4, 1, Color("fff8e7"))
	_save(radio, "radio")

	var tip_jar := _new(8, 11)
	_box(tip_jar, 0, 2, 8, 9, Color("b8dcea"))
	_rect(tip_jar, 1, 6, 6, 4, Color("f2b84b"))
	_rect(tip_jar, 2, 7, 2, 1, Color("fff8e7"))
	_rect(tip_jar, 1, 1, 6, 1, INK)
	_save(tip_jar, "tip_jar")

	var rug := _new(64, 40)
	_box(rug, 0, 0, 64, 40, Color("a8434a"))
	_rect(rug, 2, 2, 60, 36, Color("f2b84b"))
	_rect(rug, 3, 3, 58, 34, Color("a8434a"))
	_rect(rug, 8, 8, 48, 24, Color("c9714f"))
	_rect(rug, 9, 9, 46, 22, Color("a8434a"))
	for p: Vector2i in [Vector2i(30, 18), Vector2i(18, 18), Vector2i(42, 18)]:
		_rect(rug, p.x, p.y, 4, 4, Color("f2b84b"))
	_save(rug, "rug")

	var painting := _new(24, 14)
	_box(painting, 0, 0, 24, 14, Color("f2b84b"))
	_box(painting, 2, 2, 20, 10, Color("8ec3dd"))
	_rect(painting, 3, 8, 18, 3, Color("5f9e5a"))
	_rect(painting, 6, 6, 6, 2, Color("7fae72"))
	_rect(painting, 16, 4, 3, 3, Color("fff8e7"))
	_save(painting, "painting")

	var counter := _new(16, 20)
	_box(counter, 0, 4, 16, 16, Color("9db1ba"))
	_rect(counter, 1, 5, 14, 5, Color("eef4f5"))
	_save(counter, "counter")

	var coffee := _new(16, 24)
	_box(coffee, 0, 12, 16, 12, wood)
	_rect(coffee, 1, 13, 14, 2, wood_light)
	_box(coffee, 2, 0, 12, 13, Color("a8434a"))
	_rect(coffee, 3, 1, 10, 2, Color("d9484f"))
	_rect(coffee, 4, 5, 8, 6, INK)
	_rect(coffee, 6, 7, 4, 4, Color("fff8e7"))
	_save(coffee, "coffee")

	var shelf := _new(32, 28)
	_box(shelf, 0, 0, 32, 27, Color("d3dde1"))
	for y: int in [8, 17]:
		_rect(shelf, 1, y, 30, 1, INK)
	_rect(shelf, 1, 1, 30, 1, Color("eef4f5"))
	_save(shelf, "shelf")

	for machine: Array in [["washer", Color("8ec3dd")], ["dryer", Color("e8a86a")]]:
		var img := _new(16, 26)
		_box(img, 0, 2, 16, 23, Color("eef4f5"))
		_rect(img, 1, 3, 14, 4, Color("c3d1d6"))
		_rect(img, 3, 4, 2, 2, INK)
		_disc(img, 8.0, 15.0, 6.0, machine[1])
		_rect(img, 5, 12, 2, 2, Color("fff8e7"))
		_save(img, machine[0])
		_rect(img, 1, 3, 14, 4, Color("f2b84b"))
		_rect(img, 3, 4, 2, 2, INK)
		_save(img, machine[0] + "_plus")

	# Panier à linge en osier, sous le tableau électrique.
	var bin := _new(16, 16)
	_box(bin, 1, 3, 14, 13, Color("c9a066"))
	_rect(bin, 2, 4, 12, 3, Color("453347"))
	for y: int in [8, 11, 14]:
		for x in range(2 + y % 2 * 2, 14, 4):
			_rect(bin, x, y, 2, 1, wood)
	_save(bin, "bin")

	# Poubelle de la cuisine, avec son couvercle.
	var trash := _new(16, 22)
	_box(trash, 2, 7, 12, 14, Color("6b7280"))
	for x: int in [5, 8, 11]:
		_rect(trash, x, 10, 1, 9, Color("505664"))
	_box(trash, 1, 4, 14, 4, Color("9a8c98"))
	_box(trash, 6, 1, 4, 4, Color("9a8c98"))
	_save(trash, "trash")

	var fuse_box := _new(16, 16)
	_box(fuse_box, 2, 4, 12, 11, Color("c3d1d6"))
	_rect(fuse_box, 4, 6, 8, 3, Color("5c7583"))
	_rect(fuse_box, 5, 10, 2, 3, Color("6fb868"))
	_rect(fuse_box, 9, 10, 2, 3, Color("d9484f"))
	_save(fuse_box, "fuse_box")

	var toolbox := _new(16, 16)
	_rect(toolbox, 5, 3, 6, 1, INK)
	_rect(toolbox, 4, 4, 1, 3, INK)
	_rect(toolbox, 11, 4, 1, 3, INK)
	_box(toolbox, 0, 6, 16, 10, Color("d9484f"))
	_rect(toolbox, 1, 10, 14, 1, Color("a8343c"))
	_rect(toolbox, 7, 9, 2, 3, Color("f2b84b"))
	_save(toolbox, "toolbox")

	var mouse := _new(14, 8)
	_disc(mouse, 7.0, 5.0, 3.5, Color("9a8c98"))
	_disc(mouse, 10.5, 5.0, 2.5, Color("9a8c98"))
	_rect(mouse, 0, 5, 4, 1, Color("e8a0a8"))
	_rect(mouse, 11, 4, 1, 1, INK)
	_save(mouse, "mouse")

	var wardrobe := _new(16, 26)
	_box(wardrobe, 0, 0, 16, 26, wood)
	_rect(wardrobe, 1, 1, 14, 2, wood_light)
	_rect(wardrobe, 7, 3, 1, 21, Color("6b4530"))
	_rect(wardrobe, 5, 13, 1, 3, Color("f2b84b"))
	_rect(wardrobe, 9, 13, 1, 3, Color("f2b84b"))
	_save(wardrobe, "wardrobe")

	_bed("bed_single", 16, Color("6fa8c9"), wood)
	_bed("bed_double", 32, Color("7fae72"), wood)
	_bed("bed_single_plus", 16, Color("c0506a"), Color("f2b84b"))
	_bed("bed_double_plus", 32, Color("c0506a"), Color("f2b84b"))

	var bath := _new(16, 16)
	_box(bath, 0, 3, 16, 12, Color("fff8e7"))
	_box(bath, 2, 5, 12, 6, Color("8ec3dd"))
	_rect(bath, 4, 6, 3, 1, Color.WHITE)
	_rect(bath, 12, 0, 2, 4, Color("f2b84b"))
	_save(bath, "bath")
	_bed("bed_suite", 32, Color("9b5fa5"), Color("f2b84b"))


## Deux images côte à côte : lit fait, lit défait.
func _bed(sprite_name: String, w: int, blanket: Color, frame: Color) -> void:
	var img := _new(w * 2, 32)
	for made in 2:
		var x := made * w
		_box(img, x, 0, w, 32, frame)
		_rect(img, x + 1, 5, w - 2, 25, Color("fff8e7"))
		var pillows := 1 if w == 16 else 2
		for i in pillows:
			_box(img, x + 2 + i * 14, 6, 12, 6, Color.WHITE, Color("cdb592"))
		if made == 0:
			_rect(img, x + 1, 14, w - 2, 16, blanket)
			_rect(img, x + 1, 14, w - 2, 2, blanket.lightened(0.35))
			_rect(img, x + 1, 28, w - 2, 2, blanket.darkened(0.2))
		else:
			# Couverture en boule et draps froissés.
			@warning_ignore("integer_division")
			_box(img, x + 2, 20, w / 2 + 3, 9, blanket, blanket.darkened(0.3))
			for i in 4:
				@warning_ignore("integer_division")
				_rect(img, x + 3 + (i * 5) % (w - 7), 14 + i * 3, 4, 1, Color("cbb99a"))
	_save(img, sprite_name)


# --- Personnages ------------------------------------------------------------------

## Planche de 6 images 16 × 24 : face (arrêt, pas 1, pas 2), dos (idem).
func _characters() -> void:
	_person("receptionist", {"h": "5a3825", "t": "a8434a", "T": "83323b", "a": "f2b84b", "p": "3b2c3f"})
	_person("housekeeper", {"h": "c9714f", "t": "4f7f8f", "T": "3c6473", "a": "fff8e7", "p": "4f7f8f"}, "fff8e7", true)
	_person("cook", {"h": "3a2a22", "t": "fff8e7", "T": "d8ccb4", "a": "d9484f", "p": "5c7583"}, "fff8e7")
	_person("ines", {"h": "2f2a3a", "t": "7fae72", "T": "5f8f5a", "a": "fff8e7", "p": "3b2c3f"}, "", true)
	_person("sacha", {"h": "e8c36a", "t": "8ec3dd", "T": "6fa0ba", "a": "fff8e7", "p": "4a5f8f"})
	_person("malo", {"h": "c9714f", "t": "4a5f8f", "T": "394a72", "a": "f2b84b", "p": "4a5f8f"}, "f2b84b")
	_person("jade", {"h": "3a2a22", "t": "fff8e7", "T": "d8ccb4", "a": "7fae72", "p": "5c7583"}, "fff8e7", true)
	_person("elio", {"h": "7a4a2c", "t": "9b5fa5", "T": "7a4785", "a": "f2b84b", "p": "3b2c3f"})
	_person("rose", {"h": "d9484f", "t": "f5b6c0", "T": "d08f9c", "a": "fff8e7", "p": "a8434a"}, "", true)
	_person("salesman", {"h": "2f2a3a", "t": "6b7280", "T": "505664", "a": "d9484f", "p": "505664"})
	_person("executive", {"h": "2f2a3a", "t": "2f4858", "T": "223643", "a": "8ec3dd", "p": "223643"}, "", true)
	_person("celebrity", {"h": "f2b84b", "t": "d9484f", "T": "a8343c", "a": "f2b84b", "p": "2b2e46"}, "", true)
	_person("ambassadors_0", {"h": "cfcad2", "t": "2b2e46", "T": "1f2136", "a": "f2b84b", "p": "2b2e46"}, "1f2136")
	_person("ambassadors_1", {"h": "3a2a22", "t": "7fae72", "T": "5f8f5a", "a": "f2b84b", "p": "5f8f5a"}, "", true)
	_person("trucker", {"h": "7a4a2c", "t": "d9484f", "T": "a8343c", "a": "a8343c", "p": "4a5f8f"}, "e8873a")
	_person("newlyweds_0", {"h": "e8c36a", "t": "fff8e7", "T": "d8ccb4", "a": "f5b6c0", "p": "fff8e7"}, "", true)
	_person("newlyweds_1", {"h": "3a2a22", "t": "3b3f5c", "T": "2b2e46", "a": "fff8e7", "p": "3b3f5c"})
	_person("family_0", {"h": "7a4a2c", "t": "7fae72", "T": "5f8f5a", "a": "5f8f5a", "p": "8a5a3c"}, "", true)
	_person("family_1", {"h": "3a2a22", "t": "f2b84b", "T": "c9922f", "a": "f2b84b", "p": "4a5f8f"})
	_person("family_2", {"h": "e8a03a", "t": "6fa8c9", "T": "4f86a8", "a": "fff8e7", "p": "a8434a"}, "", false, true)
	_person("retirees_0", {"h": "e6e2e6", "t": "b58ac0", "T": "93699e", "a": "d9c0e0", "p": "6b5570"}, "", true)
	_person("retirees_1", {"h": "cfcad2", "t": "9a8a5a", "T": "7a6c44", "a": "fff8e7", "p": "5a5040"})


func _person(sprite_name: String, hex: Dictionary, hat: String = "", long_hair: bool = false, child: bool = false) -> void:
	var colors := {"o": INK, "e": INK, "s": Color("f1c39a"), "b": Color("4a2f2a")}
	for key: String in hex:
		colors[key] = Color(hex[key])
	var sheet := _new(96, 24)
	for frame in 6:
		var back := frame >= 3
		var rows: Array = (HEAD_BACK if back else HEAD_FRONT).duplicate()
		rows.append_array(BODY)
		rows.append_array(LEGS[frame % 3])
		var palette := colors.duplicate()
		if back:
			palette["a"] = colors["t"]
		if child:
			# Corps raccourci : on retire des rangées et on redescend le tout.
			for i: int in [17, 15, 13, 12]:
				rows.remove_at(i)
		var at := Vector2i(frame * 16, 24 - rows.size())
		_ascii(sheet, rows, palette, at)
		if long_hair:
			for y in range(7, 13):
				sheet.set_pixel(at.x + 3, at.y + y, colors["h"])
				sheet.set_pixel(at.x + 12, at.y + y, colors["h"])
				sheet.set_pixel(at.x + 2, at.y + y, INK)
				sheet.set_pixel(at.x + 13, at.y + y, INK)
		if hat != "":
			sheet.fill_rect(Rect2i(at.x + 5, at.y + 2, 6, 1), Color(hat))
			sheet.fill_rect(Rect2i(at.x + 4, at.y + 3, 8, 1), Color(hat))
			if not back:
				sheet.fill_rect(Rect2i(at.x + 4, at.y + 4, 8, 1), Color(hat).darkened(0.25))
	_save(sheet, sprite_name)
