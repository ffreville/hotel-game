class_name Sprites
## Accès aux images de assets/sprites/ par leur nom.

const DIR: String = "res://assets/sprites/"
const PERSON_SIZE: Vector2i = Vector2i(16, 24)

static var _cache: Dictionary = {}


static func texture(sprite_name: String) -> Texture2D:
	if not _cache.has(sprite_name):
		_cache[sprite_name] = load(DIR + sprite_name + ".png")
	return _cache[sprite_name]


## Une image d'une planche horizontale, pour l'interface.
static func frame(sprite_name: String, index: int, size: Vector2i) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture(sprite_name)
	atlas.region = Rect2(Vector2(index * size.x, 0), size)
	return atlas


## Planches des personnes d'un groupe (au plus trois dessinées).
static func party(type: GuestTypeData) -> Array[String]:
	var result: Array[String] = []
	if type.party_size == 1:
		result.append(String(type.id))
	else:
		for i in mini(type.party_size, 3):
			result.append("%s_%d" % [type.id, i])
	return result
