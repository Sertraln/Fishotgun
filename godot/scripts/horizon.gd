class_name Horizon
extends Node
## Le monde s'enroule (shaders/curve.gdshaderinc) : passé une certaine distance, un bâtiment entier est sous l'horizon, mais
## la carte graphique le dessine quand même. On cherche donc, pour chaque caméra, ce qui a plongé, et on l'enlève.
## Ce qui est hors du champ, Godot l'enlève déjà tout seul. On retire le calque de l'objet, pas sa visibilité : celle-ci
## appartient aux scènes.

## Côté des paquets, en mètres : on juge un paquet d'un coup.
const CELL := 16.0
## Côté des carrés où l'on découpe les grands semis, et nombre de triangles à partir duquel ça vaut le coup.
const TILE := 32.0
const WORTH := 20000
## Le plus bas de ce qu'on voit du sol : la mer.
const GROUND := -0.4
## Ce qui dépasse un peu quand ça bouge.
const SPARE := 3.0
## Ce qui bouge ou se voit de partout ; s'y ajoutent les geysers, et les habitants : la scène de l'accident les rassemble.
const APART := ["Water", "Flore", "Player", "Airs", "Miroir", "Split", "Fishobus", "Pals", "Beetle", "Fireflies"]

## Une chose immobile s'efface quand elle ne fait plus que quelques pixels : à tant de fois sa taille, jamais avant NEAREST.
const SPECK := 150.0
const NEAREST := 45.0
## Plus petite que ça, son ombre ne se voit pas : le sol n'en reçoit pas.
const SHADELESS := 0.9
## Le tri de tous les paquets coûte cher : il s'étale sur tant d'images. Tourner la tête ne fait que cacher, et l'on avance
## moins vite que SPARE ; mais quand la caméra saute ailleurs (LEAP mètres), tout se refait d'un coup.
const TURNS := 6
const LEAP := 2.0

## [centre, rayon, sommet, objets, calques, caché]
var _packs: Array = []
var _curve := float(ProjectSettings.get_setting("shader_globals/world_curve").value)
var _seen: Array[Transform3D] = []
var _next := 0
var _left := 0


func watch(world: Node3D) -> void:
	name = "Horizon"
	# Après les caméras.
	process_priority = 900
	for lot: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
		_cut(lot)
	var apart := APART.map(world.get_node_or_null) + world.get_tree().get_nodes_in_group(Attention.GROUP).map(func(one): return one.who)
	var cells := {}
	for one: GeometryInstance3D in _still(world, apart):
		var box := one.global_transform * one.get_aabb()
		if not one is MultiMeshInstance3D:
			var size := box.size.length()
			if one.visibility_range_end == 0.0:
				one.visibility_range_end = maxf(NEAREST, size * SPECK)
			if size < SHADELESS:
				one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var middle := box.get_center()
		var top := box.end.y + SPARE
		var wide := Vector2(box.size.x, box.size.z).length() / 2.0
		var key := Vector3i(floori(middle.x / CELL), ceili(top / 4.0), floori(middle.z / CELL))
		var pack: Array = cells.get_or_add(key, [Vector2.ZERO, 0.0, 0.0, [], [], false])
		pack[1] = maxf(pack[1], wide + CELL * 0.71)
		pack[2] = maxf(pack[2], top)
		pack[3].append(one)
	for key: Vector3i in cells:
		cells[key][0] = Vector2(key.x + 0.5, key.z + 0.5) * CELL
	_packs = cells.values()


## Tout ce qui se dessine sous « root » et ne bouge pas.
func _still(root: Node, apart: Array) -> Array:
	var found := []
	for one in root.get_children():
		if one in apart or one is Geyser:
			continue
		# La fumée monte dans son shader, bien plus haut que sa boîte.
		var smoke: bool = one is MultiMeshInstance3D and one.multimesh and one.multimesh.use_custom_data
		if one is GeometryInstance3D and not (one is Label3D or one is GPUParticles3D or smoke):
			found.append(one)
		found.append_array(_still(one, apart))
	return found


## Un lot semé sur toute une zone est dessiné en entier dès qu'on en voit un bout : on le découpe en carrés. Le lot
## d'origine reste, sans calque : on y lit encore ses places, et ses corps solides sont ses enfants.
func _cut(lot: MultiMeshInstance3D) -> void:
	var many := lot.multimesh
	var box := lot.get_aabb().size
	if maxf(box.x, box.z) < TILE * 3.0 or many.use_custom_data or many.use_colors \
			or many.instance_count * many.mesh.get_faces().size() / 3 < WORTH:
		return
	var tiles := {}
	for i in many.instance_count:
		var pose := many.get_instance_transform(i)
		tiles.get_or_add(Vector2i((Vector2(pose.origin.x, pose.origin.z) / TILE).floor()), []).append(pose)
	for poses: Array in tiles.values():
		var part := MultiMesh.new()
		part.transform_format = MultiMesh.TRANSFORM_3D
		part.mesh = many.mesh
		part.instance_count = poses.size()
		for i in poses.size():
			part.set_instance_transform(i, poses[i])
		var view := MultiMeshInstance3D.new()
		view.multimesh = part
		view.material_override = lot.material_override
		view.cast_shadow = lot.cast_shadow
		view.extra_cull_margin = 16.0
		lot.add_child(view)
	lot.layers = 0


func _process(_delta: float) -> void:
	var eyes: Array[Camera3D] = CurveFollow.eyes
	if eyes.is_empty():
		eyes = [get_viewport().get_camera_3d()]
	if null in eyes:
		return
	var now: Array[Transform3D] = []
	for eye in eyes:
		now.append(eye.global_transform)
	if now != _seen:
		var leapt := now.size() != _seen.size() or range(now.size()).any(func(i): return now[i].origin.distance_to(_seen[i].origin) > LEAP)
		_seen = now
		_left = _packs.size()
		if leapt:
			_sort(_left)
	if _left > 0:
		_sort(mini(_left, ceili(_packs.size() / float(TURNS))))


## Juge les « many » paquets suivants.
func _sort(many: int) -> void:
	_left -= many
	var sights := _seen.map(_sight)
	for i in many:
		_next = (_next + 1) % _packs.size()
		var pack: Array = _packs[_next]
		var sunk := sights.all(func(sight): return _sunk(pack, sight))
		if sunk != pack[5]:
			pack[5] = sunk
			_turn(pack, sunk)


## Ce qu'il faut d'une caméra : sa place, son cap, et la ligne qui frôle le sol courbe, partie de son œil.
func _sight(eye: Transform3D) -> Array:
	var way := Vector2(-eye.basis.z.x, -eye.basis.z.z)
	way = way.normalized() if way.length() > 0.001 else Vector2(0, -1)
	var high := maxf(eye.origin.y - GROUND, 0.5)
	var flat := CurveFollow.FLAT_ZONE
	var slope := 2.0 * flat * _curve - sqrt(4.0 * flat * flat * _curve * _curve + 4.0 * _curve * high)
	return [Vector2(eye.origin.x, eye.origin.z), way, eye.origin.y, slope]


## Vrai si le sommet du paquet, enroulé, passe sous cette ligne.
func _sunk(pack: Array, sight: Array) -> bool:
	var far: float = (pack[0] - sight[0]).dot(sight[1]) - pack[1]
	var past := far - CurveFollow.FLAT_ZONE
	return past > -sight[3] / (2.0 * _curve) and pack[2] - past * past * _curve < sight[2] + sight[3] * far


func _turn(pack: Array, sunk: bool) -> void:
	var things: Array = pack[3]
	if sunk:
		pack[4] = things.map(func(one): return one.layers if is_instance_valid(one) else 0)
	for i in things.size():
		if is_instance_valid(things[i]):
			things[i].layers = 0 if sunk else pack[4][i]
