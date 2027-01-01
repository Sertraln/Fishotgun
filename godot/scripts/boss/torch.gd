class_name Torch
extends Node3D
## Une torche qu'on tient dans la patte : manche, chiffon ficelé, flammes en couches, braises qui restent en l'air
## derrière elle, fumée, lueur sur les murs et sur les lapins, crépitement. Éteinte tant qu'on n'appelle pas ignite().

const FLAME := Vector2(0.62, 0.86)
## Le bout qui brûle.
const TIP := 0.42

var power := 0.0
## Une salle très éclairée fait pâlir sa lumière.
var reach := 1.0
var _phase := randf() * 60.0
var _outer: QuadMesh
var _inner: QuadMesh
var _aura: ShaderMaterial
var _sparks: CPUParticles3D
var _smoke: Node3D
var _ember: MeshInstance3D
var _light: OmniLight3D
var _warm: OmniLight3D
var _sound: AudioStreamPlayer3D
## Le manche et le chiffon : la flamme est au-dessus d'eux, ils resteraient noirs. Allumés, ils ont leur propre clarté.
var _stick: Array[Node] = []


func _ready() -> void:
	# Le manche, un bâton un peu tordu, puis le chiffon et ses deux tours de ficelle.
	Props.root(self, PackedVector3Array([Vector3(0.015, -0.42, 0), Vector3(-0.012, -0.12, 0.01), Vector3(0.012, 0.12, -0.01), Vector3(0, 0.34, 0)]), 0.062, 0.078, Color("77453d"))
	for i in 3:
		var wrap := Props.part(self, "drum", Vector3(0, 0.27 + 0.075 * i, 0), Vector3(0.17 + 0.02 * (i % 2), 0.085, 0.17 + 0.02 * (i % 2)), Color("d9b18a") if i % 2 else Color("af5d5d"))
		wrap.rotation = Vector3(0.12 * (i - 1), i * 1.3, 0.1)
	_stick = get_children()
	for bit: MeshInstance3D in _stick:
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ember = Props.part(self, "ball", Vector3(0, TIP + 0.02, 0), Vector3(0.17, 0.13, 0.17), Color("2a1721"))
	_outer = _flame(1.0)
	# Un cœur plus petit et plus vif, à contretemps du reste.
	_inner = _flame(7.3)
	var halo := QuadMesh.new()
	halo.size = Vector2.ONE * 2.5
	_aura = _layer(halo, "campfire_glow", 0.0)
	_aura.set_shader_parameter("billboard", true)
	_aura.set_shader_parameter("day_part", 1.0)
	_aura.set_shader_parameter("strength", 0.0)
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.amount = 26
	_sparks.lifetime = 1.1
	_sparks.local_coords = false
	_sparks.position.y = TIP + 0.15
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.12
	_sparks.direction = Vector3.UP
	_sparks.spread = 32.0
	_sparks.gravity = Vector3(0, 0.6, 0)
	_sparks.initial_velocity_min = 0.5
	_sparks.initial_velocity_max = 1.5
	_sparks.mesh = spark_mesh(0.045)
	_sparks.color_ramp = cooling()
	add_child(_sparks)
	_light = Props.lamp(self, Vector3(0, TIP + 0.3, 0), Color("ff9a3c"), 14.0, 0.0)
	_light.light_cull_mask &= ~Toon.CHARACTERS
	_light.shadow_enabled = true
	_warm = Props.lamp(self, Vector3(0, TIP + 0.3, 0), Color("ff8a3c"), 8.0, 0.0)
	_warm.light_cull_mask = Toon.CHARACTERS
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = Campfire._crackle_sound()
	_sound.bus = "Effects"
	_sound.unit_size = 5.0
	_sound.volume_db = -5.0
	add_child(_sound)


func _flame(phase: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.001
	_layer(quad, "campfire_flame", phase).set_shader_parameter("grain", 22.0)
	return quad


func _layer(mesh: Mesh, shader: String, phase: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/%s.gdshader" % shader)
	paint.set_shader_parameter("phase", _phase + phase)
	paint.render_priority = 1
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = paint
	view.position.y = TIP - 0.06
	view.sorting_offset = 1.0 + 0.1 * phase
	view.extra_cull_margin = 3.0
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return paint


## Une étincelle : un petit carré vif, face à la caméra.
static func spark_mesh(size: float) -> QuadMesh:
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * size
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dot.material = glow
	return dot


## Blanc, jaune, orange, puis plus rien.
static func cooling() -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	ramp.colors = PackedColorArray([Color("fff3c0"), Color("ffd45d"), Color("e97d45"), Color("a8313100")])
	if Surge.tones:
		ramp.colors = PackedColorArray([Color.WHITE, Surge.tones[2], Surge.tones[1], Color(Surge.tones[1], 0.0)])
	return ramp


## Un coup de silex pour rien : trois étincelles, et un éclair qui montre un visage.
func strike() -> void:
	Music.play_file("res://assets/sfx/silex.ogg", -4.0, randf_range(0.9, 1.15))
	burst(self, Vector3(0, TIP, 0), 7, 1.8, 0.04, -5.0, 0.35)
	var blink := create_tween()
	blink.tween_property(_warm, "light_energy", 0.0, 0.3).from(1.5)


## Elle prend d'un coup : une gerbe d'étincelles, une flamme trop haute, puis elle se calme.
func ignite(quiet := false) -> void:
	if not quiet:
		Music.play_file("res://assets/sfx/torche.ogg", -3.0)
	_ember.material_override = Props.material(Color("ffb14a"), true)
	for i in _stick.size():
		_stick[i].material_override = Props.material([Color("a86a48"), Color("c98a5c")][i % 2] if i < _stick.size() - 3 else [Color("c8605a"), Color("e8c49a")][i % 2], true)
	_sparks.emitting = true
	_smoke = Don.puffs(self, 5, Color(0.30, 0.26, 0.32, 0.34), {"period": 2.4, "rise": 1.5, "drift": 0.12, "sizes": Vector2(0.10, 0.42)})
	_smoke.position.y = TIP + 0.6
	_sound.play(randf() * 3.0)
	burst(self, Vector3(0, TIP + 0.1, 0), 26, 2.6, 0.05)
	var up := create_tween().set_trans(Tween.TRANS_SINE)
	up.tween_property(self, "power", 1.75, 0.14)
	up.tween_property(self, "power", 0.85, 0.22)
	up.tween_property(self, "power", 1.0, 0.3)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0 + _phase
	var flicker := 0.5 * sin(t * 7.3) + 0.3 * sin(t * 13.7) + 0.2 * sin(t * 23.1)
	var tall := power * (1.0 + 0.09 * flicker)
	for one: Array in [[_outer, 1.0], [_inner, 0.55]]:
		var quad: QuadMesh = one[0]
		quad.size = Vector2(FLAME.x * power, FLAME.y * tall) * float(one[1]) + Vector2.ONE * 0.001
		quad.center_offset = Vector3(0, quad.size.y / 2.0, 0)
	_aura.set_shader_parameter("strength", 0.50 * power * reach)
	_light.light_energy = power * reach * (5.0 + 0.7 * flicker)
	if power > 0.0:
		_warm.light_energy = power * reach * (1.7 + 0.22 * flicker)
	# La flamme bouge : les ombres sur les murs aussi.
	_light.position.x = 0.05 * sin(t * 9.1)
	_light.position.z = 0.05 * sin(t * 6.7)


## Une gerbe d'étincelles, une seule fois.
static func burst(parent: Node3D, at: Vector3, count: int, speed: float, size: float, fall := -5.0, life := 0.8) -> void:
	var made := CPUParticles3D.new()
	made.one_shot = true
	made.explosiveness = 0.95
	made.amount = count
	made.lifetime = life
	made.local_coords = false
	made.position = at
	made.direction = Vector3.UP
	made.spread = 75.0
	made.gravity = Vector3(0, fall, 0)
	made.initial_velocity_min = speed * 0.4
	made.initial_velocity_max = speed
	made.scale_amount_min = 0.5
	made.mesh = spark_mesh(size)
	made.color_ramp = cooling()
	parent.add_child(made)
	made.emitting = true
	made.finished.connect(made.queue_free)
