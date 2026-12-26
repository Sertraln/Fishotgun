class_name Campfire
extends Node3D
## Feu de camp : bûches croisées et pierres (modèle Blender), flammes, lueur, étincelles,
## fumée et crépitement. Avec fish = true, deux poissons grillent sur des piques.

## Distance au lapin à partir de laquelle on n'entend plus le feu.
const CRACKLE_RANGE := 22.0
## Force de la lueur du feu sur les personnages.
const WARMTH := 2.6
## Poissons sur les piques : dessin, longueur, centre, demi-tour (ventres vers le feu) et angle
## autour de la pique, pour qu'on en voie toujours au moins un.
const GRILLED := [
	["bar_commun_grille", 1.0, Vector3(-0.947, 1.17, -0.02), 0.0, 0.35],
	["sardine_grillee", 0.94, Vector3(0.947, 1.17, -0.02), PI, 0.35],
]
## Inclinaison des piques.
const SPIT_TILT := deg_to_rad(75.0)

static var _crackle: AudioStreamWAV

var fish := false
var world: Node3D
var _phase := randf() * 60.0
var _light: OmniLight3D
## Lampe réservée aux personnages : la première, plus forte, blanchirait le lapin.
var _warm: OmniLight3D
var _unblue: OmniLight3D
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	add_child(preload("res://assets/models/campfire.glb").instantiate())
	# Aussi haut que les flammes : on ne se tient pas debout dans le feu.
	Props.pillar(self, Vector3.ZERO, 0.95, 1.6)
	if fish:
		var spits: Node3D = preload("res://assets/models/campfire_spits.glb").instantiate()
		add_child(spits)
		Props.hull(self, spits)
	Toon.apply(self)
	if fish:
		for f: Array in GRILLED:
			var body := FishSprite.make(f[0], f[1], 0, 0.1)
			body.basis = Basis(Vector3.UP, f[3]) * Basis(Vector3.BACK, SPIT_TILT) * Basis(Vector3.RIGHT, f[4]) * Basis.from_scale(body.scale)
			body.position = f[2]
			add_child(body)
	var shadow := Toon.blob_shadow(2.5)
	shadow.position.y = 0.03
	add_child(shadow)
	# Halo au sol (découpé pour suivre la courbure du monde), puis halo autour des flammes.
	var disc := PlaneMesh.new()
	disc.size = Vector2(7.5, 7.5)
	disc.subdivide_width = 5
	disc.subdivide_depth = 5
	_layer(disc, "campfire_glow", Vector3(0, 0.07, 0), 0.0, {"strength": 0.8})
	var aura := QuadMesh.new()
	aura.size = Vector2(3.4, 3.4)
	_layer(aura, "campfire_glow", Vector3(0, 0.85, 0), 0.0, {"strength": 0.42, "day_part": 0.25, "billboard": true})
	var flame := QuadMesh.new()
	flame.size = Vector2(1.75, 1.7)
	flame.center_offset = Vector3(0, 0.85, 0)
	_layer(flame, "campfire_flame", Vector3(0, 0.16, 0), 1.0)
	_layer(_sparks_mesh(), "campfire_sparks", Vector3.ZERO, 2.0)
	_light = Props.lamp(self, Vector3(0, 1.1, 0), Color("ff9a3c"), 9.0, 4.5)
	_light.light_cull_mask &= ~Toon.CHARACTERS
	_warm = Props.lamp(self, Vector3(0, 1.1, 0), Color("ff7a30"), 9.0, WARMTH)
	_warm.light_cull_mask = Toon.CHARACTERS
	# Retire du bleu de la nuit près du feu : sinon, rouge et bleu donnent un lapin rose vif.
	_unblue = Props.lamp(self, Vector3(0, 1.1, 0), Color("0050ff"), 9.0, 0.0)
	_unblue.light_negative = true
	_unblue.light_cull_mask = Toon.CHARACTERS
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = _crackle_sound()
	_sound.bus = "Effects"
	_sound.unit_size = 4.0
	_sound.max_distance = CRACKLE_RANGE
	_sound.volume_db = -4.0
	_sound.max_db = -4.0
	_sound.position.y = 0.4
	add_child(_sound)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0 + _phase
	var flicker := 0.4 * sin(t * 5.3) + 0.25 * sin(t * 11.7)
	_light.light_energy = 4.5 + flicker
	_warm.light_energy = WARMTH * (1.0 + flicker / 4.5)
	_unblue.light_energy = 0.5 * world.day_night.night
	var near: bool = world.player != null and world.nearest(global_position).global_position.distance_to(global_position) < CRACKLE_RANGE
	# Silence sur l'écran titre, pendant la pêche et dans le casino.
	var heard: bool = near and not (world.preview or world.fishing or world.interior)
	if heard != _sound.playing:
		if heard:
			_sound.play(randf() * 3.0)
		else:
			_sound.stop()


func _layer(mesh: Mesh, shader: String, at: Vector3, order: float, params := {}) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % shader)
	mat.set_shader_parameter("phase", _phase)
	for key in params:
		mat.set_shader_parameter(key, params[key])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.sorting_offset = order
	mi.extra_cull_margin = 4.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 12 étincelles et 5 bouffées de fumée : un carré chacune, animé dans le shader.
func _sparks_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 17:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(c)
			st.set_uv2(Vector2(fmod(i * 0.618, 1.0), 1.0 if i >= 12 else 0.0))
			st.add_vertex(Vector3(c.x * 2.0 - 1.0, c.y * 2.0 - 1.0, 0))
	return st.commit()


## Crépitement synthétique de 4 s, en boucle : souffle grave et petits claquements secs.
static func _crackle_sound() -> AudioStreamWAV:
	if _crackle:
		return _crackle
	var rate := 22050
	var count := rate * 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var wave := PackedFloat32Array()
	wave.resize(count)
	var low := 0.0
	for i in count:
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.05)
		# Le souffle s'efface aux deux bouts pour boucler sans clic.
		wave[i] = low * 0.35 * minf(1.0, minf(i, count - i) / 2000.0)
	for k in 46:
		var at := rng.randi_range(0, count - 1500)
		var power := rng.randf_range(0.12, 0.6) * (1.0 if k % 5 == 0 else 0.55)
		var decay := rng.randf_range(90.0, 420.0)
		var last := 0.0
		for i in int(decay * 3.0):
			var hiss := rng.randf_range(-1.0, 1.0)
			wave[at + i] += (hiss - last * 0.5) * power * exp(-i / decay)
			last = hiss
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(wave[i], -1.0, 1.0) * 30000.0))
	_crackle = AudioStreamWAV.new()
	_crackle.format = AudioStreamWAV.FORMAT_16_BITS
	_crackle.mix_rate = rate
	_crackle.data = data
	_crackle.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_crackle.loop_end = count
	return _crackle
