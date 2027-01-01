class_name Voice
extends RefCounted
## Voix « charabia » propres à certains personnages, synthétisées une voyelle à la fois :
## une corde vocale (dents de scie) passée dans trois résonances, comme une vraie bouche.

## note : hauteur en Hz ; throat : taille de la gorge (plus petit = plus gros animal) ; growl : grondement ;
## breath : souffle ; long : durée d'une syllabe ; every : une syllabe toutes les tant de lettres ;
## slide : la note monte (+) ou descend (-) dans la syllabe ; swing : chant de la phrase.
const CAST := {
	"Lionel": {"note": 78.0, "throat": 0.74, "growl": 0.35, "breath": 0.05, "long": 0.13, "every": 4, "slide": -0.12, "swing": 0.07, "db": -3.0},
	"Le marchand": {"note": 205.0, "throat": 1.12, "growl": 0.0, "breath": 0.06, "long": 0.1, "every": 3, "slide": 0.1, "swing": 0.2, "db": -6.0},
	"Don Magouille": {"note": 142.0, "throat": 0.9, "growl": 0.12, "breath": 0.16, "long": 0.105, "every": 3, "slide": 0.22, "swing": 0.24, "db": -5.0},
}
## Résonances des voyelles, en Hz.
const VOWELS := {"a": [760.0, 1250.0, 2500.0], "e": [430.0, 1900.0, 2500.0], "i": [290.0, 2200.0, 2900.0], "o": [430.0, 850.0, 2350.0], "u": [310.0, 1500.0, 2300.0]}
const RATE := 22050
## Chaque note : demi-tons au-dessus de la première, durée, voyelle. Et de combien Papa la rate.
const SONG := [[0, 0.34, "a"], [4, 0.34, "a"], [7, 0.62, "o"], [5, 0.34, "e"], [4, 0.34, "a"], [2, 0.8, "u"]]
const MISSED := [0.0, -0.8, 1.1, 0.7, -1.2, 0.9]

static var _said := {}


static func of(who: String) -> Dictionary:
	return CAST.get(who, {})


## La syllabe de ce personnage pour cette lettre.
static func syllable(who: String, letter: int) -> AudioStreamWAV:
	var vowel: String = VOWELS.keys()[letter % VOWELS.size()]
	var key := who + vowel
	if not _said.has(key):
		var v: Dictionary = CAST[who]
		_said[key] = wav(speak(v, VOWELS[vowel], v.long, v.note, v.note * (1.0 + v.slide)))
	return _said[key]


## Un son de gorge : « from » et « to » sont les hauteurs de début et de fin.
static func speak(v: Dictionary, shape: Array, long: float, from: float, to: float, breath := -1.0) -> PackedFloat32Array:
	var count := int(RATE * long)
	var made := PackedFloat32Array()
	made.resize(count)
	var dice := RandomNumberGenerator.new()
	dice.seed = int(from * 10.0 + shape[0])
	var air: float = v.breath if breath < 0.0 else breath
	var phase := 0.0
	var y1 := [0.0, 0.0, 0.0]
	var y2 := [0.0, 0.0, 0.0]
	var c1 := []
	var c2 := []
	for k in 3:
		var r := exp(-PI * [90.0, 120.0, 190.0][k] / RATE)
		c1.append(2.0 * r * cos(TAU * shape[k] * v.throat / RATE))
		c2.append(-r * r)
	var peak := 0.001
	for i in count:
		var t := float(i) / count
		phase = fmod(phase + lerpf(from, to, t) / RATE, 1.0)
		var source := (1.0 - 2.0 * phase) * (1.0 - air) + dice.randf_range(-1.0, 1.0) * air * 1.6
		source *= 1.0 - v.growl * (0.5 + 0.5 * sin(TAU * 31.0 * i / RATE))
		var out := 0.0
		for k in 3:
			var y: float = source * [0.05, 0.035, 0.02][k] + c1[k] * y1[k] + c2[k] * y2[k]
			y2[k] = y1[k]
			y1[k] = y
			out += y
		out *= minf(1.0, t * 9.0) * pow(1.0 - t, 0.7)
		made[i] = out
		peak = maxf(peak, absf(out))
	for i in count:
		made[i] /= peak
	return made


static func wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 24000.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = RATE
	made.data = bytes
	return made


## La chanson des parents, une voyelle par note. Papa rate chaque note d'un demi-ton ou presque ; Maman chante plus haut, et juste.
static func song(father: bool) -> AudioStreamWAV:
	var key := "chanson %s" % father
	if not _said.has(key):
		var made := PackedFloat32Array()
		for k in SONG.size():
			var note: float = (147.0 if father else 392.0) * pow(2.0, (SONG[k][0] + (MISSED[k] if father else 0.0)) / 12.0)
			var v := {"throat": 0.95 if father else 1.2, "growl": 0.1 if father else 0.0, "breath": 0.08}
			made.append_array(speak(v, VOWELS[SONG[k][2]], SONG[k][1], note * (0.94 if father else 0.99), note))
		_said[key] = wav(made)
	return _said[key]


## Un « hé » de ricanement : du souffle, puis la voix qui retombe. « step » : son rang dans le rire.
static func chuckle(who: String, step: int) -> AudioStreamWAV:
	var key := "%s rire %d" % [who, step]
	if not _said.has(key):
		var v: Dictionary = CAST[who]
		var top: float = v.note * (1.75 - 0.1 * step)
		var puff := speak(v, VOWELS["e"], 0.045, top, top, 1.0)
		for i in puff.size():
			puff[i] *= 0.35
		puff.append_array(speak(v, VOWELS["e"], 0.15, top, top * 0.72))
		_said[key] = wav(puff)
	return _said[key]
