class_name Flore
extends Node3D
## Les plantes de la Ruche et du centre, en trois finesses choisies pied par pied : la vraie tout près, la version légère un peu plus
## loin, puis une image qui regarde la caméra (deux triangles, tools/bake_flore.gd). Les lots de Semis restent la seule
## liste des places : on les lit ici, et c'est Flore qui dessine.

## Plante : la vraie jusqu'à, la légère jusqu'à (autant : pas de légère), l'image jusqu'à.
const PLANTS := {
	"fleur_a": [13.0, 27.0, 170.0], "fleur_b": [13.0, 27.0, 160.0], "fleur_c": [13.0, 27.0, 150.0], "fleur_d": [13.0, 27.0, 180.0],
	"fleur_e": [13.0, 27.0, 160.0], "fleur_f": [13.0, 27.0, 170.0], "fleur_g": [13.0, 27.0, 170.0], "fleur_h": [13.0, 27.0, 160.0],
	"fleur_i": [13.0, 27.0, 160.0], "feuillage": [17.0, 17.0, 95.0], "bouton": [17.0, 17.0, 95.0], "champignon": [20.0, 20.0, 80.0],
	"champ_lavande": [11.0, 11.0, 95.0], "champ_tournesol": [11.0, 11.0, 95.0], "champ_coquelicot": [11.0, 11.0, 95.0],
	"champ_tulipe_a": [11.0, 11.0, 95.0], "champ_tulipe_b": [11.0, 11.0, 95.0], "champ_tulipe_c": [11.0, 11.0, 95.0],
	"fougere": [14.0, 14.0, 60.0], "fleurettes_a": [12.0, 12.0, 50.0], "fleurettes_b": [12.0, 12.0, 50.0], "touffe_miel": [14.0, 14.0, 45.0],
	# Le centre (tools/verger.py).
	"arbre_chene": [27.0, 27.0, 220.0], "arbre_bouleau": [27.0, 27.0, 220.0], "arbre_cerisier": [27.0, 27.0, 220.0], "arbre_pommier": [27.0, 27.0, 200.0],
	"arbre_saule": [27.0, 27.0, 220.0], "buisson_baies": [18.0, 18.0, 110.0], "buisson_rose": [18.0, 18.0, 110.0], "buisson_bleu": [18.0, 18.0, 110.0],
	"herbe_haute": [15.0, 15.0, 48.0], "herbe_folle": [14.0, 14.0, 60.0], "fleurs_pre_a": [14.0, 14.0, 70.0], "fleurs_pre_b": [14.0, 14.0, 70.0],
	"fleurs_pre_c": [14.0, 14.0, 70.0], "roseaux": [16.0, 16.0, 90.0]}
## Combien de côtés chaque plante a dans l'image, et la case de l'un d'eux, en pixels.
const SIDES := 8
const CASE := Vector2i(96, 128)
const LOOK := "res://assets/textures/flore.res"
const RELIEF := "res://assets/textures/flore_relief.res"
const CELL := 14.0
const TILE := 40.0
## On refait le choix quand l'œil a bougé ou tourné d'autant ; d'ici là, les marges suffisent.
const STRIDE := 1.2
const TURN := 0.14
const FAR := 28.5

## Vrai quand Semis a couché ou relevé des plantes.
static var stale := false

var _cells := {}
var _near := {}
var _seen: Array[Transform3D] = []


func plant(world: Node3D, lots: Node3D) -> void:
	name = "Flore"
	process_priority = 900
	world.add_child(self)
	var rows := PLANTS.keys()
	var tiles := {}
	for lot in lots.get_children():
		var model := String(lot.name).rsplit("_", true, 2)[0]
		if not PLANTS.has(model):
			continue
		lot.visible = false
		for i in lot.multimesh.instance_count:
			var pose: Transform3D = lot.multimesh.get_instance_transform(i)
			var at := Vector2(pose.origin.x, pose.origin.z)
			_cells.get_or_add(Vector2i((at / CELL).floor()), []).append([model, lot.multimesh, i, at])
			tiles.get_or_add(Vector2i((at / TILE).floor()), []).append([pose, rows.find(model)])
	_panels(tiles)
	for model: String in PLANTS:
		var far: Array = PLANTS[model]
		for tier in 1 if far[0] == far[1] else 2:
			var view := MultiMeshInstance3D.new()
			view.multimesh = MultiMesh.new()
			view.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			view.multimesh.mesh = Bourgs.mesh(model + ("_loin" if tier else ""))
			# Une petite plante n'a pas d'ombre, une lointaine non plus.
			if tier or model in ["feuillage", "champignon", "bouton"] or Bourgs.THIN.any(func(one: String) -> bool: return model.begins_with(one)):
				view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Le tri ci-dessous fait mieux que celui du moteur, qui ne connaît que la boîte entière.
			view.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
			add_child(view)
			_near[[model, tier]] = view.multimesh


## Les images : un lot par carré, toutes plantes mêlées.
func _panels(tiles: Dictionary) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/flore.gdshader")
	paint.set_shader_parameter("look", load(LOOK))
	paint.set_shader_parameter("relief", load(RELIEF))
	paint.set_shader_parameter("rows", float(PLANTS.size()))
	var frames := PackedVector4Array()
	for model: String in PLANTS:
		var size := frame(model)
		frames.append(Vector4(size.x, size.y, PLANTS[model][1], PLANTS[model][2]))
	paint.set_shader_parameter("frames", frames)
	var quad := QuadMesh.new()
	quad.material = paint
	for one: Array in tiles.values():
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = quad
		many.instance_count = one.size()
		var box := AABB(one[0][0].origin, Vector3.ZERO)
		for i in one.size():
			var pose: Transform3D = one[i][0]
			many.set_instance_transform(i, pose)
			many.set_instance_custom_data(i, Color(one[i][1], 0, 0, 0))
			var tall: float = frames[one[i][1]].y * pose.basis.y.length()
			box = box.merge(AABB(pose.origin - Vector3(tall, 1.0, tall) * 0.5, Vector3(tall, tall + 1.0, tall)))
		var view := MultiMeshInstance3D.new()
		view.multimesh = many
		view.custom_aabb = box
		view.extra_cull_margin = 16.0
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)


## Ce que couvre l'image d'une plante, quel que soit le côté : son bas et sa hauteur (la largeur suit la case).
static func frame(model: String) -> Vector2:
	var box := Bourgs.mesh(model).get_aabb()
	var wide := 2.0 * Vector2(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z)).length()
	var low := minf(box.position.y, 0.0)
	var tall := maxf(box.end.y - low, wide * CASE.y / CASE.x) * 1.05
	return Vector2(low - 0.02 * tall, tall)


func _process(_delta: float) -> void:
	var eyes: Array[Camera3D] = CurveFollow.eyes
	if eyes.is_empty():
		eyes = [get_viewport().get_camera_3d()]
	if null in eyes:
		return
	var same := not stale and eyes.size() == _seen.size()
	for i in eyes.size() if same else 0:
		same = same and eyes[i].global_position.distance_to(_seen[i].origin) < STRIDE and eyes[i].global_basis.z.angle_to(_seen[i].basis.z) < TURN
	if same:
		return
	stale = false
	_seen.clear()
	for eye in eyes:
		_seen.append(eye.global_transform)
	_choose(eyes)


func _choose(eyes: Array[Camera3D]) -> void:
	var picked := {}
	for key: Array in _near:
		picked[key] = PackedFloat32Array()
	var done := {}
	for eye in eyes:
		var at := Vector2(eye.global_position.x, eye.global_position.z)
		var way := Vector2(-eye.global_basis.z.x, -eye.global_basis.z.z).normalized()
		var size := eye.get_viewport().get_visible_rect().size
		var half := atan(tan(deg_to_rad(eye.fov) * 0.5) * size.x / size.y) + TURN + 0.1
		# Penchée, la caméra voit bien plus large à ses pieds.
		var all := absf(eye.global_basis.z.y) > 0.6
		var from := Vector2i(((at - Vector2.ONE * FAR) / CELL).floor())
		var to := Vector2i(((at + Vector2.ONE * FAR) / CELL).floor())
		for x in range(from.x, to.x + 1):
			for z in range(from.y, to.y + 1):
				for one: Array in _cells.get(Vector2i(x, z), []):
					var far: float = at.distance_to(one[3])
					var reach: Array = PLANTS[one[0]]
					if far > reach[1] + STRIDE or not all and far > 6.0 and absf(way.angle_to(one[3] - at)) > half + 2.5 / far or done.has(one):
						continue
					if eyes.size() > 1:
						done[one] = true
					var pose: Transform3D = one[1].get_instance_transform(one[2])
					if pose.basis.y.length() < 0.01:
						continue
					var b := pose.basis
					picked[[one[0], 1 if far > reach[0] and reach[1] > reach[0] else 0]].append_array([b.x.x, b.y.x, b.z.x, pose.origin.x, b.x.y, b.y.y, b.z.y, pose.origin.y, b.x.z, b.y.z, b.z.z, pose.origin.z])
	for key: Array in _near:
		var many: MultiMesh = _near[key]
		var list: PackedFloat32Array = picked[key]
		@warning_ignore("integer_division")
		var count := list.size() / 12
		if many.instance_count < count:
			many.instance_count = count + 24
		many.visible_instance_count = count
		if count:
			list.resize(many.instance_count * 12)
			many.buffer = list
