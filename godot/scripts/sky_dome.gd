class_name SkyDome
extends Node
## Ciel : couleurs selon l'heure et la météo, course du soleil et de la lune, phases,
## étoiles, étoiles filantes. Le dessin est fait par shaders/sky.gdshader.

## Couleurs aux moments clés (heure ; haut, milieu et bas du ciel ; nuages éclairés et à l'ombre ;
## lueur du côté du soleil et sa force). Entre deux moments, tout est interpolé.
const KEYS := [
	{"h": 0.0, "top": Color("150d38"), "mid": Color("2a1b5e"), "low": Color("4b3488"), "lit": Color("7462ae"), "dark": Color("382a70"), "glow": Color("4b3488"), "g": 0.0},
	{"h": 4.8, "top": Color("150d38"), "mid": Color("2a1b5e"), "low": Color("4b3488"), "lit": Color("7462ae"), "dark": Color("382a70"), "glow": Color("c0608c"), "g": 0.0},
	{"h": 6.3, "top": Color("41559f"), "mid": Color("b487ad"), "low": Color("f6b795"), "lit": Color("ffe0c4"), "dark": Color("a67aa4"), "glow": Color("ffd078"), "g": 0.8},
	{"h": 7.6, "top": Color("2c69b8"), "mid": Color("64a8d8"), "low": Color("f0e4c6"), "lit": Color("fff8e4"), "dark": Color("8db4cf"), "glow": Color("ffdf9c"), "g": 0.4},
	{"h": 9.6, "top": Color("1b52a8"), "mid": Color("358ed2"), "low": Color("9bd9dc"), "lit": Color("ffffff"), "dark": Color("7fb1d3"), "glow": Color("ffffff"), "g": 0.0},
	{"h": 15.5, "top": Color("1b52a8"), "mid": Color("358ed2"), "low": Color("9bd9dc"), "lit": Color("ffffff"), "dark": Color("7fb1d3"), "glow": Color("ffffff"), "g": 0.0},
	{"h": 17.8, "top": Color("6470b0"), "mid": Color("ec9c80"), "low": Color("f58a3e"), "lit": Color("ffe9b8"), "dark": Color("c27b5c"), "glow": Color("ffc94e"), "g": 0.7},
	{"h": 19.3, "top": Color("5b2f80"), "mid": Color("d34a78"), "low": Color("f4563f"), "lit": Color("ffa98e"), "dark": Color("93386f"), "glow": Color("ff9440"), "g": 0.85},
	{"h": 20.3, "top": Color("2d1a58"), "mid": Color("6a2d7c"), "low": Color("b04077"), "lit": Color("b8689c"), "dark": Color("52296c"), "glow": Color("d8505a"), "g": 0.6},
	{"h": 21.5, "top": Color("150d38"), "mid": Color("2a1b5e"), "low": Color("4b3488"), "lit": Color("7462ae"), "dark": Color("382a70"), "glow": Color("4b3488"), "g": 0.0},
	{"h": 24.0, "top": Color("150d38"), "mid": Color("2a1b5e"), "low": Color("4b3488"), "lit": Color("7462ae"), "dark": Color("382a70"), "glow": Color("4b3488"), "g": 0.0},
]
## Le ciel de chaque zone (haut, milieu, bas, nuages) : tant que son boss est là, puis une fois battu. Le centre garde celui de l'heure.
const PLACES := {
	Pays.VOLCAN: ["croque_magma", [Color("2e2329"), Color("5e3d3c"), Color("93574a"), Color("7d6664")], [Color("2b2a7e"), Color("9c58b4"), Color("ff9a7c"), Color("ffe0c4")]],
	Pays.GLACE: ["grand_surgele", [Color("6d86a8"), Color("9db4cc"), Color("dfe8f0"), Color("f2f6fa")], [Color("2a4f9c"), Color("4fa3c4"), Color("a4ead2"), Color("e4fff4")]],
	Pays.RUCHE: ["saumon_laque", [Color("c0762c"), Color("eba94a"), Color("ffdb8c"), Color("fff0c0")], [Color("3a86c8"), Color("8ccbd8"), Color("ffe6a0"), Color("fffdf0")]],
	Pays.DESERT: ["anguille_tandoori", [Color("8a2f2c"), Color("cc5a3a"), Color("f0985c"), Color("f8b888")], [Color("5a4a9c"), Color("d87a98"), Color("ffc890"), Color("ffe8c4")]],
	Pays.MINE: ["sardine_blindee", [Color("4a4b46"), Color("77745f"), Color("aba07c"), Color("9a937e")], [Color("3f6fa0"), Color("86b8c4"), Color("dff0e4"), Color("ffffff")]],
}
## Secondes pour passer d'un ciel à l'autre.
const PLACE_FADE := 5.0
## Un cycle de lune complet dure huit nuits, une phase par nuit.
const PHASES := 8
## Durée du passage du beau temps à la pluie, en secondes réelles.
const WEATHER_FADE := 6.0
## Attente entre deux étoiles filantes, en secondes réelles.
const METEOR_WAIT := Vector2(12.0, 40.0)
const METEOR_TIME := 0.9

var material: ShaderMaterial
## Part de pluie dans le ciel, de 0 à 1 (change en douceur).
var wet := -1.0
## Couleur du bas du ciel, reprise par le brouillard pour fondre l'horizon.
var horizon := Color.WHITE

## Le ciel de la zone, qui glisse vers celui d'à côté ; « placed » : sa force, 0 au centre.
var place: Array = PLACES[Pays.VOLCAN][1].duplicate()
var placed := 0.0
## Part de cendre dans l'air, de 0 à 1 (cendres.gd).
var soot := 0.0
## Au volcan guéri, on voit les étoiles en plein jour.
var _starry := 0.0

var _clock := 0.0
var _stars := 0.0
var _meteor := 0.0
var _next_meteor := 8.0


func _process(delta: float) -> void:
	if material == null:
		return
	_clock += delta
	material.set_shader_parameter("clock", _clock)
	wet = move_toward(wet, float(Game.is_raining()), delta / WEATHER_FADE)
	_run_meteors(delta)


## Fait glisser le ciel vers celui de cette zone. À zéro seconde, il y est tout de suite.
func move_to(zone: int, delta: float) -> void:
	var step := minf(1.0, delta / PLACE_FADE * 3.0)
	if PLACES.has(zone):
		var goal: Array = PLACES[zone][2 if int(Game.bosses.get(PLACES[zone][0], 0)) >= 2 else 1]
		for k in place.size():
			# Venu du centre, le ciel n'a pas de couleur à quitter.
			place[k] = place[k].lerp(goal[k], step) if placed > 0.02 else goal[k]
	_starry = lerpf(_starry, 0.7 if zone == Pays.VOLCAN and Cendres.cleared() else 0.0, step)
	placed = lerpf(placed, 0.8 if PLACES.has(zone) else 0.0, step)


## La zone donne la couleur, l'heure donne la lumière : une nuit à la Ruche est brune, une nuit sur la glace est bleue.
func _local(c: Color, k: int, light: float) -> Color:
	var here: Color = place[k]
	# La nuit garde surtout ses couleurs : mélangée à moitié, elle devenait grise.
	return c.lerp(Color(here.r * light, here.g * light, here.b * light), placed * lerpf(0.2, 1.0, light))


## Règle tout le ciel pour cette heure et ce jour.
func apply(hour: float, day: int) -> void:
	if wet < 0.0:
		wet = float(Game.is_raining())
	var i := 0
	while i < KEYS.size() - 2 and hour > KEYS[i + 1].h:
		i += 1
	var a: Dictionary = KEYS[i]
	var b: Dictionary = KEYS[i + 1]
	var t := smoothstep(a.h, b.h, hour)
	# Clarté de l'heure, rapportée à celle de midi (KEYS[4]).
	var light := clampf(a.mid.lerp(b.mid, t).get_luminance() / KEYS[4].mid.get_luminance(), 0.3, 1.0)
	horizon = _rainy(_local(a.low.lerp(b.low, t), 2, light))
	if material == null:
		return
	material.set_shader_parameter("top_col", _rainy(_local(a.top.lerp(b.top, t), 0, light)))
	material.set_shader_parameter("mid_col", _rainy(_local(a.mid.lerp(b.mid, t), 1, light)))
	material.set_shader_parameter("low_col", horizon)
	material.set_shader_parameter("cloud_lit", _rainy(_local(a.lit.lerp(b.lit, t), 3, light), 0.72))
	material.set_shader_parameter("cloud_dark", _rainy(_local(a.dark.lerp(b.dark, t), 1, light), 0.72))
	material.set_shader_parameter("glow_col", a.glow.lerp(b.glow, t))
	material.set_shader_parameter("glow", lerpf(a.g, b.g, t) * (1.0 - wet))
	material.set_shader_parameter("wet", wet)
	material.set_shader_parameter("sun_dir", sun_direction(hour))
	# Orangé près de l'horizon, jaune pâle au plus haut.
	var height := clampf(sun_direction(hour).y * 1.6, 0.0, 1.0)
	material.set_shader_parameter("sun_col", Color("ff7a3a").lerp(Color("ffd95e"), height))
	material.set_shader_parameter("moon_dir", moon_direction(hour))
	material.set_shader_parameter("moon_phase", moon_phase(hour, day))
	_stars = smoothstep(19.6, 21.8, hour) if hour > 12.0 else 1.0 - smoothstep(4.2, 6.0, hour)
	material.set_shader_parameter("stars", maxf(_stars, _starry))


## Même trajet que la lumière (est, sud, ouest), mais l'astre descend jusque sous l'horizon.
static func sun_direction(hour: float) -> Vector3:
	return _course((hour - DayNight.SUNRISE) / (DayNight.SUNSET - DayNight.SUNRISE))


static func moon_direction(hour: float) -> Vector3:
	var length := 24.0 - DayNight.SUNSET + DayNight.SUNRISE
	return _course(fposmod(hour - DayNight.SUNSET, 24.0) / length)


## p va de 0 (lever) à 1 (coucher). En dehors, l'astre reste sous l'horizon.
static func _course(p: float) -> Vector3:
	var el := deg_to_rad(62.0 * sin(p * PI)) if p >= 0.0 and p <= 1.0 else deg_to_rad(-62.0 * minf(1.0, 4.0 * maxf(-p, p - 1.0)))
	var az := lerpf(PI / 2.0, -PI / 2.0, p)
	el -= deg_to_rad(6.0) # Lever et coucher se font derrière l'horizon, sans apparition brusque.
	return Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))


## 0 = nouvelle lune, 0.5 = pleine lune. La phase change à midi, quand la lune est couchée :
## elle reste la même toute la nuit. La première nuit est un premier croissant.
static func moon_phase(hour: float, day: int) -> float:
	var night := day if hour >= 12.0 else day - 1
	return posmod(night, PHASES) / float(PHASES)


## Sous la pluie, la couleur tire vers un gris bleuté de même clarté, un peu assombri.
func _rainy(c: Color, dim := 0.8) -> Color:
	var g := c.get_luminance()
	return c.lerp(Color(g * 0.93, g, g * 1.1).lerp(c, 0.25) * dim, wet)


func _run_meteors(delta: float) -> void:
	if _meteor > 0.0:
		_meteor += delta / METEOR_TIME
		if _meteor >= 1.0:
			_meteor = 0.0
		material.set_shader_parameter("meteor", _meteor)
		return
	if _stars < 0.9 or wet > 0.2:
		return
	_next_meteor -= delta
	if _next_meteor <= 0.0:
		_next_meteor = randf_range(METEOR_WAIT.x, METEOR_WAIT.y)
		shoot_star(randf() * TAU, randf_range(0.4, 0.9), randf_range(0.35, 0.8) * (1.0 if randf() < 0.5 else -1.0))


## Lance une étoile filante. az : azimut, el : hauteur, slope : pente et sens de la chute (radians).
func shoot_star(az: float, el: float, slope: float) -> void:
	var from := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	var right := from.cross(Vector3.UP).normalized()
	var up := right.cross(from)
	material.set_shader_parameter("meteor_from", from)
	material.set_shader_parameter("meteor_way", right * cos(slope) * signf(slope) - up * absf(sin(slope)))
	_meteor = 0.001
