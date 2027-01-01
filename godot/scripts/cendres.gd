class_name Cendres
extends MultiMeshInstance3D
## L'air du volcan. Tant que le Croque-Magma boit la lave : la cendre tombe et couvre le sol, l'air est sale, la montagne
## gronde, le brasier et les fenêtres de Scarabourg sont presque éteints. Une fois battu, tout s'éclaircit : des étincelles
## montent, la fumée blanchit, le village se rallume et sa musique reprend un ton plus haut.
## Le ciel est dans sky_dome.gd, la lumière et la brume dans day_night.gd ; le sol et les lueurs lisent « soot ».

const ASH := 900
const SPARKS := 90
## Secondes pour que la cendre retombe après le combat, et pour entrer dans la zone ou en sortir.
const CLEAR := 9.0
const FADE := 3.0
## Un grondement de temps en temps, en secondes.
const RUMBLE := Vector2(24.0, 50.0)

var world: Node3D
## Part de saleté du volcan, et part de volcan autour du joueur, de 0 à 1.
var foul := 0.0
var _here := 0.0
var _next := 12.0


func plant(w: Node3D) -> void:
	name = "Cendres"
	world = w
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = ASH + SPARKS
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in ASH + SPARKS:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(dice.randf(), dice.randf(), dice.randf(), dice.randf() if i < ASH else 2.0))
	# La boîte suit la caméra : elle est toujours en vue.
	custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/cendre.gdshader")
	material_override = paint
	w.add_child(self)
	foul = 0.0 if cleared() else 1.0
	_show()


static func cleared() -> bool:
	return int(Game.bosses.get("croque_magma", 0)) >= 2


func _process(delta: float) -> void:
	if world.player == null or world.travelling:
		return
	foul = move_toward(foul, 0.0 if cleared() else 1.0, delta / CLEAR)
	# shortcut: l'air de tout l'écran est celui de P1, comme le ciel (day_night.gd).
	var at: Vector3 = world.players[0].global_position
	var outside: bool = world.interior == null and world.cave == null and Pays.zone(at.x, at.z) == Pays.VOLCAN
	_here = move_toward(_here, 1.0 if outside else 0.0, delta / FADE)
	Music.lift = 1.1225 if outside and cleared() and Vector2(at.x, at.z).distance_to(Volcano.TOWN_PLAZA) < 32.0 else 1.0
	_show()
	_next -= delta * _here * foul
	if _next <= 0.0:
		_next = randf_range(RUMBLE.x, RUMBLE.y)
		Music.play_file("res://assets/sfx/eruption.ogg", -20.0, 0.55)


func _show() -> void:
	visible = _here > 0.0
	material_override.set_shader_parameter("ash", _here * foul)
	material_override.set_shader_parameter("spark", _here * (1.0 - foul))
	material_override.set_shader_parameter("alive", 1.0 if Game.motion else 0.0)
	world.day_night.sky.soot = _here * foul
	RenderingServer.global_shader_parameter_set("soot", foul)
	var smoke: ShaderMaterial = (world.volcano.get_node("Smoke") as MultiMeshInstance3D).material_override
	smoke.set_shader_parameter("young", Color(0.97, 0.88, 0.90, 0.85).lerp(Color(0.13, 0.11, 0.13, 0.95), foul))
	smoke.set_shader_parameter("old", Color(1.0, 0.95, 0.96, 0.35).lerp(Color(0.36, 0.34, 0.37, 0.55), foul))
