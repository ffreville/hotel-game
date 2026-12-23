extends SceneTree
## Fabrique les sons provisoires du jeu dans assets/sounds/.
##   godot --headless --path . --script res://tools/make_sounds.gd

const RATE: int = 22050

## Notes de chaque son : [début s, fréquence Hz, durée s, volume, timbre].
## Timbres : "bell" cloche, "soft" doux, "chip" carré adouci, "noise" souffle.
const SOUNDS: Dictionary = {
	"arrival": [[0.0, 1319.0, 0.5, 0.5, "bell"], [0.16, 1047.0, 0.7, 0.5, "bell"]],
	"bell": [[0.0, 2093.0, 0.35, 0.45, "bell"], [0.14, 2093.0, 0.35, 0.45, "bell"], [0.28, 2093.0, 0.5, 0.45, "bell"]],
	"coin": [[0.0, 988.0, 0.08, 0.35, "chip"], [0.08, 1319.0, 0.35, 0.35, "chip"]],
	"alert": [[0.0, 740.0, 0.13, 0.4, "chip"], [0.17, 554.0, 0.13, 0.4, "chip"], [0.34, 740.0, 0.13, 0.4, "chip"], [0.51, 554.0, 0.2, 0.4, "chip"]],
	"done": [[0.0, 784.0, 0.14, 0.35, "soft"], [0.13, 988.0, 0.3, 0.35, "soft"]],
	"plate": [[0.0, 2637.0, 0.25, 0.35, "bell"]],
	"clean": [[0.0, 0.0, 0.12, 0.22, "noise"], [0.14, 0.0, 0.16, 0.22, "noise"]],
	"fixed": [[0.0, 523.0, 0.1, 0.35, "chip"], [0.1, 659.0, 0.1, 0.35, "chip"], [0.2, 784.0, 0.3, 0.35, "chip"]],
	"lost": [[0.0, 392.0, 0.2, 0.4, "soft"], [0.2, 330.0, 0.2, 0.4, "soft"], [0.4, 262.0, 0.45, 0.4, "soft"]],
	"evening": [[0.0, 523.0, 0.3, 0.3, "soft"], [0.2, 659.0, 0.3, 0.3, "soft"], [0.4, 784.0, 0.3, 0.3, "soft"], [0.6, 1047.0, 0.8, 0.35, "bell"]],
	"buy": [[0.0, 0.0, 0.06, 0.2, "noise"], [0.05, 1175.0, 0.1, 0.35, "chip"], [0.14, 1568.0, 0.4, 0.35, "bell"]],
	"click": [[0.0, 880.0, 0.05, 0.25, "soft"]],
	"error": [[0.0, 196.0, 0.12, 0.35, "chip"], [0.13, 165.0, 0.18, 0.35, "chip"]],
}


func _initialize() -> void:
	seed(1)
	for sound: String in SOUNDS:
		_save(sound, SOUNDS[sound])
	print("%d sons provisoires écrits dans res://assets/sounds/" % SOUNDS.size())
	quit()


func _save(sound: String, notes: Array) -> void:
	var length := 0.0
	for n: Array in notes:
		length = maxf(length, n[0] + n[2])
	var samples := PackedFloat32Array()
	samples.resize(int((length + 0.02) * RATE))
	for n: Array in notes:
		_add(samples, n[0], n[1], n[2], n[3], n[4])
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	wav.save_to_wav("res://assets/sounds/%s.wav" % sound)


func _add(samples: PackedFloat32Array, start: float, freq: float, duration: float, volume: float, shape: String) -> void:
	var first := int(start * RATE)
	for i in int(duration * RATE):
		var t := float(i) / RATE
		# Attaque et fin adoucies : pas de claquement.
		var envelope := minf(1.0, t / 0.004) * minf(1.0, (duration - t) / 0.01)
		envelope *= exp(-t * (4.0 if shape == "chip" else 6.0) / maxf(duration, 0.1))
		var phase := TAU * freq * t
		var value := 0.0
		match shape:
			"bell":
				value = 0.65 * sin(phase) + 0.25 * sin(phase * 2.76) * exp(-t * 12.0) + 0.1 * sin(phase * 2.0)
			"soft":
				value = 0.85 * sin(phase) + 0.15 * sin(phase * 2.0)
			"chip":
				value = 0.7 * sin(phase) + 0.2 * sin(phase * 3.0) + 0.1 * sin(phase * 5.0)
			"noise":
				value = randf_range(-1.0, 1.0)
		samples[first + i] += value * envelope * volume
