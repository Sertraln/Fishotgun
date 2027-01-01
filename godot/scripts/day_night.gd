class_name DayNight
extends Node
## Cycle jour/nuit : fait tourner le soleil (ou la lune) et règle lumière, ciel, brouillard et eau.
## L'heure est gardée dans Game.time_of_day pour ne pas repartir de zéro après la pêche.

## Moments clés de la journée (heure, lumière du soleil, ambiance, teinte du ciel et de l'eau, part de nuit).
## Entre deux moments, tout est interpolé. L'écart entre soleil et ambiance fait la force des ombres sur les modèles.
const KEYS := [
	{"h": 0.0, "sun": Color(0.55, 0.65, 1.0), "sun_e": 0.25, "amb": Color(0.35, 0.42, 0.75), "amb_e": 0.37, "tint": Color(0.38, 0.45, 0.75), "night": 1.0},
	{"h": 5.0, "sun": Color(0.55, 0.65, 1.0), "sun_e": 0.25, "amb": Color(0.35, 0.42, 0.75), "amb_e": 0.37, "tint": Color(0.38, 0.45, 0.75), "night": 1.0},
	{"h": 6.5, "sun": Color(1.0, 0.75, 0.55), "sun_e": 0.51, "amb": Color(0.85, 0.72, 0.68), "amb_e": 0.38, "tint": Color(1.0, 0.72, 0.6), "night": 0.25},
	{"h": 8.0, "sun": Color(1.0, 0.96, 0.88), "sun_e": 0.6, "amb": Color(0.8, 0.78, 0.75), "amb_e": 0.47, "tint": Color(1, 1, 1), "night": 0.0},
	{"h": 17.0, "sun": Color(1.0, 0.96, 0.88), "sun_e": 0.6, "amb": Color(0.8, 0.78, 0.75), "amb_e": 0.47, "tint": Color(1, 1, 1), "night": 0.0},
	{"h": 19.0, "sun": Color(1.0, 0.68, 0.45), "sun_e": 0.51, "amb": Color(0.88, 0.7, 0.62), "amb_e": 0.38, "tint": Color(1.0, 0.65, 0.5), "night": 0.15},
	{"h": 20.5, "sun": Color(0.55, 0.65, 1.0), "sun_e": 0.25, "amb": Color(0.35, 0.42, 0.75), "amb_e": 0.37, "tint": Color(0.38, 0.45, 0.75), "night": 1.0},
	{"h": 24.0, "sun": Color(0.55, 0.65, 1.0), "sun_e": 0.25, "amb": Color(0.35, 0.42, 0.75), "amb_e": 0.37, "tint": Color(0.38, 0.45, 0.75), "night": 1.0},
]
## Heures de lever et de coucher du soleil (la lune prend le relais entre les deux).
const SUNRISE := 6.0
const SUNSET := 20.0
## Épaisseur de la brume, partout, puis sous la cendre du volcan.
const CLEAR_AIR := 0.0028
const ASHEN_AIR := 0.010

@export var sun: DirectionalLight3D
@export var environment: Environment

var sky := SkyDome.new()
## Part de nuit (0 = plein jour, 1 = nuit).
var night := 0.0


func _ready() -> void:
	sky.name = "SkyDome"
	if environment and environment.sky:
		sky.material = environment.sky.sky_material as ShaderMaterial
	add_child(sky)


func _process(delta: float) -> void:
	var before := Game.time_of_day
	Game.time_of_day = fmod(Game.time_of_day + delta * 24.0 / Game.day_length_seconds, 24.0)
	if Game.time_of_day < before - 12.0:
		Game.start_new_day()
	# En film ou en voyage, le ciel reste celui d'où l'on part.
	# shortcut: un seul ciel pour tout l'écran, celui de P1 ; un par vue quand la coop se partagera vraiment entre deux zones.
	var world := get_parent()
	if not world.players.is_empty() and not world.travelling:
		var at: Vector3 = world.players[0].global_position
		sky.move_to(Pays.zone(at.x, at.z), delta)
	apply(Game.time_of_day)


func apply(hour: float) -> void:
	var a: Dictionary = KEYS[0]
	var b: Dictionary = KEYS[1]
	for i in KEYS.size() - 1:
		if hour >= KEYS[i].h and hour <= KEYS[i + 1].h:
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var t: float = 0.0 if b.h == a.h else (hour - a.h) / (b.h - a.h)
	t = smoothstep(0.0, 1.0, t)
	var tint: Color = a.tint.lerp(b.tint, t)
	night = lerpf(a.night, b.night, t)
	var sun_energy: float = lerp(a.sun_e, b.sun_e, t)
	sky.apply(hour, Game.day)
	# Averse : lumière plus grise et plus faible, au rythme du ciel qui se couvre.
	tint *= Color.WHITE.lerp(Color(0.72, 0.75, 0.82), sky.wet)
	sun_energy *= lerpf(1.0, 0.5, sky.wet)
	# Au volcan, tant que la cendre tombe : une lumière sale, et on voit moins loin.
	tint *= Color.WHITE.lerp(Color(0.80, 0.75, 0.76), sky.soot)
	sun_energy *= lerpf(1.0, 0.7, sky.soot)
	RenderingServer.global_shader_parameter_set("day_tint", tint)
	RenderingServer.global_shader_parameter_set("night_amount", night)
	if sun:
		sun.light_color = a.sun.lerp(b.sun, t)
		sun.light_energy = sun_energy
		sun.basis = _light_basis(hour)
	if environment:
		environment.ambient_light_color = a.amb.lerp(b.amb, t)
		environment.ambient_light_energy = lerp(a.amb_e, b.amb_e, t)
		environment.fog_light_color = sky.horizon
		environment.fog_density = lerpf(CLEAR_AIR, ASHEN_AIR, sky.soot)


## Le soleil se lève à l'est (+x), passe au sud et se couche à l'ouest ; la nuit, la lune fait le même trajet.
## On garde entre 15° et 42° de hauteur : assez bas pour que toits et têtes dessinent une ombre
## bien visible sur les façades et les corps, assez haut pour qu'elle ne soit pas interminable.
func _light_basis(hour: float) -> Basis:
	var p: float
	if hour >= SUNRISE and hour <= SUNSET:
		p = (hour - SUNRISE) / (SUNSET - SUNRISE)
	else:
		var night_len := 24.0 - SUNSET + SUNRISE
		p = fmod(hour - SUNSET + 24.0, 24.0) / night_len
	var elevation := deg_to_rad(15.0 + 27.0 * sin(p * PI))
	# La caméra regarde vers le nord : un soleil plein sud éclairerait tout de face, sans ombre visible.
	# Il reste donc de côté (au moins 48°) et change de côté en une heure environ, au milieu de sa course.
	var side := 1.0 - 2.0 * smoothstep(0.46, 0.54, p)
	var azimuth := deg_to_rad(48.0 + 42.0 * absf(1.0 - 2.0 * p)) * side
	# Direction vers laquelle la lumière éclaire (du ciel vers le sol).
	var to_ground := -Vector3(sin(azimuth) * cos(elevation), sin(elevation), cos(azimuth) * cos(elevation))
	return Basis.looking_at(to_ground, Vector3.UP)
