class_name Geyser
extends Node3D
## Un geyser : il fume, il gronde, puis il crache. Le lapin qui passe dessus à ce moment-là monte avec l'eau et flotte au
## sommet, en panique ; quand la colonne retombe, il plane, oreilles écartées (player.gd). Le dernier de Volcano.GEYSERS
## est la Théière, qui dépose sur le nuage (cloud_isle.gd). Celui de Volcano.DEAD dort tant qu'on lui laisse son œuf.
## L'heure de chacun vient de l'horloge du monde : en ligne, il crache chez tous au même moment.

const REST := 7.0
const GRUMBLE := 2.0
const BLOW := 5.0
const CYCLE := REST + GRUMBLE + BLOW
## De combien il faut être près du trou pour être emporté, et hauteur d'une colonne ordinaire.
const REACH := 1.75
const HIGH := 9.5
## Au-delà, on ne le regarde ni ne l'entend.
const FAR := 110.0
const NEAR := 32.0

var world: Node3D
## Hauteur de sa colonne, et son décalage dans le cycle.
var high := HIGH
var offset := 0.0
## Où il dépose ceux qu'il porte ; Vector3.INF : là où ils sautent.
var goal := Vector3.INF
## Celui qui couve un œuf ne crache pas.
var broods := false
var _column: Node3D
var _crown: Node3D
var _phase := 0.0
var _fits := 0.0
var _spat := false
## Ceux qui paniquent là-haut : leur lapin, et ses effets.
var _frights := {}


static func plant(w: Node3D) -> void:
	var all := Volcano.GEYSERS + [Volcano.DEAD]
	var vents: Array[Vector3] = []
	for i in all.size():
		var made := Geyser.new()
		made.name = "Geyser%d" % i
		made.world = w
		made.offset = i * CYCLE * 0.382
		w.add_child(made)
		w._place_on_ground(made, all[i].x, all[i].y)
		vents.append(made.global_position)
		made.broods = all[i] == Volcano.DEAD
		if i == Volcano.GEYSERS.size() - 1:
			var isle := CloudIsle.new()
			isle.plant(w, made.global_position)
			made.high = isle.global_position.y - made.global_position.y + 1.2
			made.goal = isle.global_position + Vector3(0, 0.1, 2.6)
	w.volcano._puffs("Vents", 90, {"period": 3.4, "rise": 3.0, "drift": 0.5, "wind": Vector2(-1.2, -0.5), "sizes": Vector2(0.5, 2.3),
		"young": Color(1, 1, 1, 0.75), "old": Color(0.96, 0.98, 1.0, 0.2)}, func(dice: RandomNumberGenerator) -> Vector3: return vents[dice.randi() % (vents.size() - 1)] + Vector3.UP * 0.3)


func _ready() -> void:
	_column = Node3D.new()
	add_child(_column)
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 12
	var sides := 12
	for r in rows + 1:
		var t := float(r) / rows
		for s in sides + 1:
			var a := TAU * s / sides
			# Plus large au pied et au sommet.
			var wide := 0.72 + 0.35 * pow(1.0 - t, 3.0) + 0.38 * pow(t, 4.0) + 0.05 * sin(a * 3.0 + t * 9.0)
			made.set_uv(Vector2(a, t))
			made.add_vertex(Vector3(cos(a) * wide, t, sin(a) * wide))
	for r in rows:
		for s in sides:
			var i := r * (sides + 1) + s
			for k: int in [i, i + 1, i + sides + 1, i + 1, i + sides + 2, i + sides + 1]:
				made.add_index(k)
	var water := MeshInstance3D.new()
	water.mesh = made.commit()
	water.extra_cull_margin = 20.0
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/waterfall.gdshader")
	paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	paint.set_shader_parameter("top_col", Vector3(0.42, 0.78, 0.86))
	paint.set_shader_parameter("low_col", Vector3(0.62, 0.91, 0.94))
	water.material_override = paint
	_column.add_child(water)
	# Le bouillon du sommet, sur lequel on flotte : de grosses boules d'écume qui roulent.
	_crown = Node3D.new()
	add_child(_crown)
	for i in 13:
		var a := i * 2.4
		var out := 0.45 * sqrt(float(i))
		Props.part(_crown, "ball", Vector3(cos(a) * out, -0.16 * out, sin(a) * out), Vector3.ONE * (1.25 - 0.32 * out), Color("ffffff") if i % 3 else Color("bdeef2"))
	Toon.outline(_crown)
	for one: MeshInstance3D in _crown.get_children():
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.hide()
	_crown.hide()


## Où en est la colonne, de 0 (rien) à 1 (au plus haut).
func power() -> float:
	var t := _phase - REST - GRUMBLE
	if broods or t < 0.0:
		return 0.0
	return smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(BLOW - 0.9, BLOW, t))


## Le sommet, là où l'on flotte.
func crest() -> Vector3:
	return global_position + Vector3.UP * (high * power() + 0.12 * sin(_phase * 5.0))


## Elle porte encore ; ensuite, elle retombe.
func holds_up() -> bool:
	return not broods and _phase > REST + GRUMBLE and _phase < CYCLE - 0.9


## Il se réveille d'un coup (l'œuf qu'il couvait vient de partir).
func burst_now() -> void:
	broods = false
	offset += REST + GRUMBLE - 0.7 - _phase


func _physics_process(_delta: float) -> void:
	if world.player == null:
		return
	if broods and Game.eggs.has("geyser") and not world.travelling:
		burst_now()
	_phase = fposmod(Time.get_unix_time_from_system() + offset, CYCLE)
	if not holds_up() or world.preview or world.travelling:
		return
	for one: CharacterBody3D in world.players:
		var gap: Vector3 = one.global_position - global_position
		if one.spout == null and one.visible and not one.occupied() and not one.seated and not one.flying and Vector2(gap.x, gap.z).length() < REACH and gap.y > -2.0 and gap.y < high * power() + 0.6:
			one.soar(self)


func _process(delta: float) -> void:
	if world.player == null:
		return
	var near := INF
	for one in world.players:
		near = minf(near, one.global_position.distance_to(global_position))
	var up := power()
	var seen := near < FAR and up > 0.0
	_column.visible = seen
	_crown.visible = seen
	if near > FAR or world.preview:
		return
	if up > 0.0:
		_column.scale = Vector3(1.0, maxf(high * up, 0.05), 1.0)
		_crown.position = crest() - global_position
		_crown.rotation.y += delta * 2.2
		_crown.scale = Vector3.ONE * (0.9 + 0.12 * sin(_phase * 17.0) if Game.motion else 0.95)
		if not _spat:
			_spat = true
			Splash.burst(self, Vector3.UP * 0.3, 1.8)
			if near < NEAR:
				Music.sfx("splash", self, 2.0)
				Music.sfx("water", self, 1.0)
	else:
		_spat = false
		if _phase > REST and not broods:
			# Il gronde : de petites gerbes, de plus en plus serrées.
			if _fits <= 0.0:
				_fits = 0.42 - 0.12 * (_phase - REST)
				Splash.burst(self, Vector3(randf_range(-0.4, 0.4), 0.25, randf_range(-0.4, 0.4)), 0.45)
				if near < NEAR:
					Music.sfx("knock", self, 0.5)
			_fits -= delta
	_scare()


## Tous ceux que l'on voit au sommet, amis en ligne compris, ont leurs effets de panique.
func _scare() -> void:
	var top := crest()
	for one: Node3D in world.company():
		var gap := one.global_position - top
		var there := power() > 0.45 and Vector2(gap.x, gap.z).length() < 1.3 and absf(gap.y) < 1.6
		if there and not _frights.has(one):
			_frights[one] = Fright.new(one)
			one.add_child(_frights[one])
		elif not there and _frights.has(one):
			_frights[one].fade()
			_frights.erase(one)
	for one in _frights.keys():
		if not is_instance_valid(one):
			_frights.erase(one)


## La panique, en grand, comme dans Tomodachi Life : des rayons criards qui tournent derrière lui, un cri qui s'écrit au-dessus
## de ses oreilles, des gouttes qui volent, et le visage qui va avec.
class Fright extends Node3D:
	const CRY := "AAAAAAH !"
	const TINTS := [Color("ff5d8f"), Color("ffd02e"), Color("6fe3f0"), Color("ff8a3c")]
	var _who: Node3D
	var _letters: Array[Label3D] = []
	var _rays: ShaderMaterial
	var _clock := 0.0
	var _yell := 0.0
	var _gone := false

	func _init(one: Node3D) -> void:
		_who = one

	func _ready() -> void:
		var back := MeshInstance3D.new()
		var disc := QuadMesh.new()
		disc.size = Vector2.ONE * 7.5
		back.mesh = disc
		_rays = ShaderMaterial.new()
		_rays.shader = preload("res://shaders/rays.gdshader")
		_rays.render_priority = -1
		_rays.set_shader_parameter("tint", Color("ff4f9a"))
		_rays.set_shader_parameter("shown", 0.0)
		back.material_override = _rays
		add_child(back)
		back.position.y = 1.3
		for i in CRY.length():
			var l := Props.label(self, CRY[i], Vector3.ZERO, 0.62, TINTS[i % TINTS.size()])
			l.outline_size = 20
			l.outline_modulate = Ink.DARK
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			# Elles bougent à chaque image : ce suivi les ramènerait à leur point de départ.
			l.get_node("CurveFollow").queue_free()
			_letters.append(l)
		var sweat := CPUParticles3D.new()
		sweat.name = "Sueur"
		sweat.amount = 16
		sweat.lifetime = 0.75
		sweat.position.y = 1.9
		sweat.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sweat.emission_sphere_radius = 0.45
		sweat.direction = Vector3.UP
		sweat.spread = 75.0
		sweat.gravity = Vector3(0, -9, 0)
		sweat.initial_velocity_min = 3.0
		sweat.initial_velocity_max = 5.0
		sweat.local_coords = true
		sweat.mesh = Torch.spark_mesh(0.2)
		sweat.color = Color("8fe6ff")
		add_child(sweat)
		_wear("wide", "big")
		create_tween().tween_property(_rays, "shader_parameter/shown", 0.85, 0.25)

	func _wear(eyes: String, mouth: String) -> void:
		var life := _who.find_child("Alive", true, false) as Alive
		if life:
			life.eyes = eyes
			life.mouth = mouth

	func _process(delta: float) -> void:
		_clock += delta
		# Le cri : une voix qui grimpe et qui tremble.
		_yell -= delta
		if _yell <= 0.0 and _clock < 1.7 and not _gone:
			_yell = 0.085
			Music.cue(620 + 45 * int(_clock * 9.0) + (70 if int(_clock * 23.0) % 2 else 0), 1.12)
		var eye := get_viewport().get_camera_3d()
		if eye == null:
			return
		var side := eye.global_basis.x
		for i in _letters.size():
			var t := (i - (_letters.size() - 1) / 2.0)
			var pop := smoothstep(0.0, 1.0, clampf(_clock * 5.0 - i * 0.35, 0.0, 1.0)) * (1.0 + 0.5 * maxf(0.0, 1.0 - absf(_clock * 5.0 - i * 0.35 - 1.0)))
			var shake := Vector3(sin(_clock * 31.0 + i * 2.0), sin(_clock * 37.0 + i * 3.1), 0) * (0.05 if Game.motion else 0.0)
			_letters[i].global_position = global_position + Vector3.UP * (3.35 - 0.035 * t * t + shake.y) + side * (t * 0.52 + shake.x)
			_letters[i].scale = Vector3.ONE * maxf(0.01, pop * (1.0 + 0.10 * sin(_clock * 9.0 + i)))

	func fade() -> void:
		_gone = true
		_wear("open", "own")
		($Sueur as CPUParticles3D).emitting = false
		var out := create_tween().set_parallel()
		out.tween_property(_rays, "shader_parameter/shown", 0.0, 0.25)
		for l in _letters:
			out.tween_property(l, "modulate:a", 0.0, 0.2)
			out.tween_property(l, "outline_modulate:a", 0.0, 0.2)
		out.chain().tween_callback(queue_free)
