extends CharacterBody3D
## Le lapin pêcheur : déplacement en 3e personne avec une vraie physique
## (gravité, saut, pentes, collisions), caméra et animations.
## Caméra façon Animal Crossing par défaut : orientation fixe, elle suit le lapin sans tourner.
## Game.free_camera = true redonne la caméra libre à la souris.

## Limite du bhop (la version d'origine plafonnait à 13,5 et 4 sauts enchaînés).
## La commande « vitesse » de la console l'enlève.
## Marge sous les pieds pour qu'ils ne s'enfoncent pas dans le sol.
const FOOT_LIFT := 0.045
var seated := false
var _seat_return := Vector3.ZERO
const MAX_AIR_SPEED := 15.5
const MAX_CHAIN := 5
@export var walk_speed := 6.0
@export var sprint_multiplier := 1.6
@export var acceleration := 12.0     ## vitesse à laquelle on atteint la vitesse voulue (au sol)
@export var air_control := 0.35      ## part du contrôle gardée en l'air
@export var jump_velocity := 7.5
@export var gravity := 20.0
@export var turn_speed := 10.0       ## vitesse de rotation du modèle vers la direction de marche
@export var camera_distance := 11.7
@export var min_zoom := 7.0
@export var max_zoom := 16.0
## Hauteur du point visé par la caméra, en proportion de la taille du lapin.
@export var camera_height := 0.68
## Inclinaison de la caméra fixe (degrés, négatif = vers le bas).
## on voit le lapin en entier et le monde en rouleau devant lui.
@export var fixed_pitch := -35.0
## Orientation de la caméra fixe (degrés), réglée par le monde au départ.
var camera_yaw := 0.0
## Quand le lapin s'assoit, la caméra se rapproche, se baisse et se relève vers le ciel.
## seat_pitch : inclinaison du bras ; seat_tilt : angle du regard au-dessus de l'horizon.
@export var seat_pitch := -7.0
@export var seat_tilt := 9.0
@export var seat_distance := 8.0
## Au plus près du lapin, quand un sapin ou un panneau se trouve derrière lui.
@export var seat_near := 3.0
## Durées du mouvement vers le ciel et du retour, en secondes.
@export var seat_rise := 2.4
@export var seat_return := 1.5
## Vitesse à laquelle la caméra rattrape le lapin.
@export var camera_follow := 8.0
@export var min_pitch := -75.0
@export var max_pitch := 50.0
## Rotation à appliquer au modèle pour qu'il regarde vers l'avant (+Z local du modèle importé).
@export var model_yaw_offset := 180.0

signal fell_in_water

## Hauteur de l'eau (réglée par le monde). Le lapin "tombe à l'eau" quand ses pieds
## passent sous ce niveau moins water_depth_limit.
var water_level := -INF
## Donne le niveau de l'eau en (x, z) : il change sur le plateau du volcan.
var water_level_at: Callable
@export var water_depth_limit := 0.35

## Désactivé pendant une scène (pêche, menu) : le lapin ne bouge plus.
var controls_enabled := true
var spawn_point := Vector3.ZERO

@onready var model: Node3D = $Model
@onready var pivot: Node3D = $CameraPivot
@onready var arm: SpringArm3D = $CameraPivot/SpringArm
@onready var camera: Camera3D = $CameraPivot/SpringArm/Camera

var _anim: AnimationPlayer
## Dernières positions sûres (sur la terre ferme), pour ramener le lapin après une chute dans l'eau.
var _safe_positions: Array[Vector3] = []
var _safe_timer := 0.0
var _jump_spot := Vector3.ZERO
## Vrai tant qu'on n'a pas retouché le sol depuis le dernier saut.
var _from_jump := false
## Avancée du regard vers le ciel (0 = caméra de marche, 1 = caméra assise).
var _gaze := 0.0
## Regard choisi à la souris ou au stick droit pendant qu'on est assis (degrés : x = hauteur, y = côté).
var _gaze_look := Vector2.ZERO
## Orientation de la caméra de marche, à retrouver en se levant.
var _walk_view := Vector3.ZERO
var _zoom := 0.0
var _seat_room := 0.0
## Sapins et arrêts proches du siège (x, z, rayon), que la caméra ne doit pas traverser.
var _seat_blocks: Array[Vector3] = []
var _in_water := false
var _current_anim := ""
var _pivot_offset := Vector3.ZERO
var _shadow: MeshInstance3D
var _model_base_y := 0.0
var _bounce_t := 0.0
var _landing := 0.0
var _airborne := false
var _stride := 0.0
var _step := 0.0
var _chain := 0
var _last_ground := 0.0


func _ready() -> void:
	arm.spring_length = camera_distance
	_zoom = camera_distance
	arm.add_excluded_object(get_rid())
	_fit_model_on_feet()
	_pivot_offset = pivot.position
	pivot.top_level = true
	pivot.global_position = global_position + _pivot_offset
	Toon.apply(model)
	Toon.keep_textures(model)
	Toon.outline(model)
	_give_arms()
	_shadow = Toon.blob_shadow(0.9)
	_shadow.top_level = true
	add_child(_shadow)
	_anim = _find_anim_player(model)
	if _anim:
		for a in ["reste", "walk"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_play("reste")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.changed.connect(_refresh_hands)
	_refresh_hands()


## Arme dans le dos et poisson dans les bras, selon ce qui est choisi.
var _gun_look := ""
var _load: Node3D
var _load_of := {}
var _arms: ArmsOut

func _refresh_hands() -> void:
	var gun := model.find_child("Shotgun", true, false) as MeshInstance3D
	var peel := Weapons.skin(Game.weapon, Weapons.level(Game.weapon))
	var look := "%s%d" % [Game.weapon, peel]
	if gun and look != _gun_look:
		_gun_look = look
		Weapons.dress(gun, Game.weapon, peel)
	update_cat()
	var fish: Dictionary = Game.bag[Game.held] if Game.held in range(Game.bag.size()) else {}
	if is_same(fish, _load_of) or (fish.is_empty() and _load_of.is_empty()):
		return
	_load_of = fish
	if is_instance_valid(_load):
		_load.queue_free()
		_load = null
	if _arms:
		_arms.wanted = 0.0 if fish.is_empty() else 1.0
	if fish.is_empty():
		return
	# Serré contre le ventre, à sa vraie taille : devant le museau, et jamais dans le sol.
	_load = FishModel.build(fish)
	model.add_child(_load)
	var bulk := FishModel.bulk(fish)
	_load.position = Vector3(0.0, maxf(0.85, bulk.y * 0.5 + 0.12), -0.48 - bulk.z * 0.5)
	_load.scale = Vector3.ONE * 0.05
	_load.create_tween().tween_property(_load, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Tend les deux bras devant lui par-dessus l'animation en cours.
class ArmsOut extends SkeletonModifier3D:
	var wanted := 0.0
	var _up := 0.0

	func _process_modification_with_delta(delta: float) -> void:
		_up = move_toward(_up, wanted, delta * 5.0)
		if _up <= 0.0:
			return
		var skel := get_skeleton()
		for side: Array in [["Os.005.R", 1.0], ["Os.005.L", -1.0]]:
			var b := skel.find_bone(side[0])
			if b < 0:
				continue
			var now := skel.get_bone_pose_rotation(b)
			var pose := skel.get_bone_global_pose(b).basis.orthonormalized()
			var turn := Quaternion(pose.y, Vector3(-0.42 * side[1], -0.12, -1.0).normalized())
			var above := skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.get_rotation_quaternion()
			var ahead := above.inverse() * turn * pose.get_rotation_quaternion()
			skel.set_bone_pose_rotation(b, now.slerp(ahead, smoothstep(0.0, 1.0, _up)))


## Chat au bout du fusil (clin d'œil Postal 2), selon le choix fait dans le carnet.
func update_cat() -> void:
	CatGun.attach(model.find_child("Shotgun", true, false) as Node3D, Game.cat_gun)


## Change le modèle du joueur (console de triche). Le nouveau modèle garde
## les animations « reste » et « walk » s'il les possède.
func set_skin(path: String) -> void:
	for child in model.get_children():
		model.remove_child(child)
		child.queue_free()
	var skin: Node3D = (load(path) as PackedScene).instantiate()
	model.add_child(skin)
	model.position.y = 0.0
	_fit_model_on_feet()
	# Le pivot de caméra est indépendant (top_level) : seule sa hauteur compte ici.
	_pivot_offset = Vector3(0, pivot.position.y, 0)
	snap_camera()
	Toon.apply(model)
	Toon.keep_textures(model)
	Toon.outline(model)
	_give_arms()
	_anim = _find_anim_player(model)
	_current_anim = ""
	if _anim:
		for a in ["reste", "walk"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_play("reste")
	_gun_look = ""
	_load_of = {}
	_refresh_hands()


func _give_arms() -> void:
	var skel := model.find_children("*", "Skeleton3D", true, false)
	if skel:
		_arms = ArmsOut.new()
		skel[0].add_child(_arms)


## Place les pieds du modèle sur l'origine du corps physique, quelle que soit
## l'origine choisie dans Blender.
func _fit_model_on_feet() -> void:
	var box := _merged_aabb(model, model.global_transform.affine_inverse())
	if box.size != Vector3.ZERO:
		# Petite marge : l'animation de repos abaisse les pieds de 2 à 3 cm.
		model.position.y -= box.position.y - FOOT_LIFT
		_model_base_y = model.position.y
		pivot.position.y = box.size.y * camera_height


func _merged_aabb(node: Node, to_local: Transform3D) -> AABB:
	var result := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var box: AABB = (to_local * mi.global_transform) * mi.get_aabb()
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)
	return result


func _find_anim_player(node: Node) -> AnimationPlayer:
	var found := node.find_children("*", "AnimationPlayer", true, false)
	return found[0] if found.size() > 0 else null


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(min_zoom, _zoom - 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(max_zoom, _zoom + 0.5)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn_view(-event.relative.x * Game.mouse_sensitivity, -event.relative.y * Game.mouse_sensitivity)


func _physics_process(delta: float) -> void:
	if water_level_at.is_valid():
		water_level = water_level_at.call(global_position.x, global_position.z)
	if seated:
		# Assis : un pas ou un saut suffit pour se relever.
		var push := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if controls_enabled else Vector2.ZERO
		if push.length() > 0.3 or (controls_enabled and Input.is_action_just_pressed("jump")):
			stand_up()
		else:
			_update_camera(delta)
			return
	if not is_on_floor():
		velocity.y -= gravity * delta

	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		# Maintenir Espace enchaîne les sauts automatiquement.
		if Input.is_action_pressed("jump") and is_on_floor():
			# Pas de plafond : chaque saut enchaîné ajoute de la vitesse (bhop).
			_chain = _chain+1 if _last_ground < 0.12 and input.length() > 0.7 else 0
			if Game.speed_cap:
				_chain = mini(_chain, MAX_CHAIN)
			velocity.y = jump_velocity + mini(_chain,4)*0.22
			Music.sfx("jump")
			# Point d'appel du saut : on y revient si ce saut finit dans l'eau.
			if global_position.y > water_level + 0.15:
				_jump_spot = global_position
				_from_jump = true

	# Direction relative à la caméra, à plat (vecteur normalisé : pas plus rapide en diagonale).
	var yaw := pivot.global_basis.get_euler().y
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var speed := walk_speed * (sprint_multiplier if controls_enabled and Input.is_action_pressed("sprint") else 1.0)
	var planar := Vector2(velocity.x,velocity.z)
	var wish := Vector2(dir.x,dir.z)
	if is_on_floor() and velocity.y <= 0.0:
		_last_ground += delta
		if _chain > 0 and controls_enabled and Input.is_action_pressed("jump") and planar.length() > speed:
			# Atterrissage d'un bhop : on garde l'élan, on ne fait que l'orienter.
			planar = minf(planar.length(), MAX_AIR_SPEED if Game.speed_cap else INF) * planar.normalized().slerp(wish.normalized() if wish.length() > 0.1 else planar.normalized(), minf(acceleration*delta,1.0))
		else:
			planar = planar.lerp(wish*speed, minf(acceleration*delta,1.0))
		if _last_ground > 0.14:
			_chain = 0
		if planar.length() > 1.4:
			_step -= delta*planar.length()
			if _step <= 0:
				Music.sfx("step")
				_step = 2.45
	else:
		_last_ground = 0.0
		var limit := speed + 0.95*_chain
		var gain := minf(26.0*delta,maxf(0.0,limit-planar.dot(wish)))
		planar = planar + wish*gain
		if Game.speed_cap:
			planar = planar.limit_length(MAX_AIR_SPEED)
	velocity.x = planar.x
	velocity.z = planar.y
	move_and_slide()

	# Filet de sécurité : si on tombe sous la carte, retour au point de départ.
	if global_position.y < -40.0:
		global_position = spawn_point
		velocity = Vector3.ZERO

	_track_safe_position(delta)
	if not _in_water and global_position.y < water_level - water_depth_limit:
		_in_water = true
		fell_in_water.emit()

	_update_model(dir, delta)
	_update_camera(delta)
	_update_shadow()


func _update_camera(delta: float) -> void:
	if controls_enabled:
		# Stick droit de la manette.
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if look.length() > 0.0:
			_turn_view(-look.x * 150.0 * delta, -look.y * 90.0 * delta)
	var target := global_position + _pivot_offset
	pivot.global_position = pivot.global_position.lerp(target, clampf(camera_follow * delta, 0.0, 1.0))
	if not Game.free_camera:
		_walk_view = Vector3(fixed_pitch, camera_yaw, 0.0)
	_gaze = move_toward(_gaze, 1.0 if seated else 0.0, delta / (seat_rise if seated else seat_return))
	var t := smoothstep(0.0, 1.0, _gaze)
	var seat_view := Vector3(seat_pitch, _walk_view.y + _gaze_look.y, 0.0)
	pivot.rotation_degrees = _walk_view.lerp(seat_view, t)
	camera.rotation_degrees.x = (seat_tilt + _gaze_look.x - seat_pitch) * t
	if _gaze > 0.0:
		_seat_room = lerpf(_seat_room, _free_room(pivot.global_position), minf(delta * 5.0, 1.0))
	arm.spring_length = lerpf(_zoom, _seat_room, t)


## Recul possible derrière le lapin avant de toucher un sapin ou un panneau.
func _free_room(from: Vector3) -> float:
	var back := deg_to_rad(_walk_view.y + _gaze_look.y)
	var dir := Vector2(sin(back), cos(back))
	var room := seat_distance
	for b in _seat_blocks:
		var to := Vector2(b.x - from.x, b.y - from.z)
		var along := to.dot(dir)
		var aside := absf(to.cross(dir))
		if along > 0.0 and aside < b.z:
			room = minf(room, along - sqrt(b.z * b.z - aside * aside))
	return maxf(room, seat_near)


func _find_blocks() -> void:
	_seat_blocks.clear()
	for group in [["Trees", 2.6], ["Groves", 2.6], ["BusStops", 1.6]]:
		var parent := get_parent().get_node_or_null(NodePath(group[0]))
		if parent == null:
			continue
		for child in parent.get_children():
			if child is Node3D and child.global_position.distance_to(global_position) < seat_distance + 4.0:
				_seat_blocks.append(Vector3(child.global_position.x, child.global_position.z, group[1]))


## Oriente la caméra de marche d'un coup (degrés).
func set_view(view: Vector3) -> void:
	_walk_view = view
	_gaze = 0.0
	pivot.rotation_degrees = view
	camera.rotation_degrees.x = 0.0


## Tourne la vue (degrés). Assis, on promène le regard dans le ciel, même en caméra fixe.
func _turn_view(side: float, up: float) -> void:
	if seated:
		_gaze_look.y += side
		_gaze_look.x = clampf(_gaze_look.x + up, -15.0, 50.0)
	elif Game.free_camera:
		_walk_view.y += side
		_walk_view.x = clampf(_walk_view.x + up, min_pitch, max_pitch)


## Place la caméra derrière le lapin d'un coup (après un retour sur la terre ferme, par exemple).
func snap_camera() -> void:
	pivot.global_position = global_position + _pivot_offset


## L'ombre ronde reste collée au sol sous le lapin, même pendant un saut.
func _update_shadow() -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 20.0)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		_shadow.visible = true
		_shadow.global_position = hit.position + Vector3.UP * 0.03
		var h: float = global_position.y - hit.position.y
		_shadow.scale = Vector3.ONE * clampf(1.0 - h * 0.15, 0.5, 1.0)
	else:
		_shadow.visible = false


func _track_safe_position(delta: float) -> void:
	if is_on_floor() and velocity.y <= 0.0 and global_position.y > water_level + 0.15:
		_from_jump = false
	_safe_timer += delta
	if _safe_timer < 0.25:
		return
	_safe_timer = 0.0
	if is_on_floor() and global_position.y > water_level + 0.15:
		_safe_positions.append(global_position)
		if _safe_positions.size() > 8:
			_safe_positions.pop_front()


## Ramène le lapin sur la terre ferme : au point du dernier saut s'il est tombé
## en sautant (bhop compris), sinon environ une seconde avant sa chute.
func return_to_safe_ground() -> void:
	var target := spawn_point
	if _from_jump:
		target = _jump_spot
	elif _safe_positions.size() > 0:
		target = _safe_positions[maxi(0, _safe_positions.size() - 4)]
	global_position = target + Vector3.UP * 0.3
	velocity = Vector3.ZERO
	_safe_positions.clear()
	_from_jump = false
	_in_water = false
	snap_camera()


func _update_model(dir: Vector3, delta: float) -> void:
	var moving := Vector2(velocity.x, velocity.z).length() > 0.4
	if dir.length() > 0.1:
		var target_yaw := atan2(dir.x, dir.z) + deg_to_rad(model_yaw_offset)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))
	var speed := Vector2(velocity.x, velocity.z).length()
	var running := speed > walk_speed + 0.25
	var air := not is_on_floor()
	if _airborne and not air:
		_landing = 1.0
	_airborne = air
	_landing = move_toward(_landing, 0.0, delta * 4.3)
	_stride += delta * speed * 2.3
	var squash := sin(PI * _landing) * 0.09
	var stretch := clampf(velocity.y / jump_velocity, -1.0, 1.0) * 0.05 if air else -squash
	model.scale = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)
	var lean := -0.21 if running else -0.055 if moving else 0.0
	model.rotation.x = lerpf(model.rotation.x, lean + (velocity.y * 0.035 if air else 0.0), minf(delta * 12.0, 1.0))
	model.rotation.z = sin(_stride) * 0.045 if moving and not air else 0.0
	if is_instance_valid(_load):
		_load.rotation.z = sin(_stride * 0.5) * 0.09 if moving else sin(Time.get_ticks_msec() * 0.002) * 0.03
	camera.fov = lerpf(camera.fov, 53.0 if running and Game.motion else 48.0, minf(delta * 6.0, 1.0))
	if _anim:
		_play("walk" if moving or air else "reste")
		_anim.speed_scale = 0.25 if air else clampf(speed * 0.24, 0.65, 2.2) if moving else 1.0


func _play(anim_name: String, speed := 1.0) -> void:
	if _anim == null or _current_anim == anim_name or not _anim.has_animation(anim_name):
		return
	_current_anim = anim_name
	# Fondu de 0,2 s : remplace les animations de transition dont Ursina avait besoin.
	_anim.play(anim_name, 0.2, speed)


## Assis sur un banc ou une souche : seat_top est le dessus de l'assise,
## facing la direction que le lapin regarde.
func sit_on(seat_top: Vector3, facing: Vector3) -> void:
	if seated:
		return
	seated = true
	_gaze_look = Vector2.ZERO
	_find_blocks()
	_seat_room = _free_room(global_position + _pivot_offset)
	_seat_return = global_position
	velocity = Vector3.ZERO
	_current_anim = ""
	if _anim and _anim.has_animation("reste"):
		_anim.play("reste")
		_anim.seek(0.0, true)
		_anim.pause()
	SitPose.apply(model, true)
	model.scale = Vector3.ONE
	model.rotation = Vector3(0.0, atan2(facing.x, facing.z) + deg_to_rad(model_yaw_offset), 0.0)
	# Le dessous du corps se pose sur l'assise, très légèrement enfoncé.
	global_position = seat_top - Vector3.UP * (model.position.y + SitPose.BASE + 0.015)


func stand_up() -> void:
	if not seated:
		return
	seated = false
	# Retour par le plus court chemin.
	_gaze_look.y = wrapf(_gaze_look.y, -180.0, 180.0)
	SitPose.apply(model, false)
	global_position = _seat_return
	velocity = Vector3.ZERO
	if _anim:
		_anim.play("reste")
		_current_anim = "reste"


func set_controls_enabled(on: bool) -> void:
	controls_enabled = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func arrive(bank: Vector3, destination: Vector3) -> void:
	_safe_positions.clear()
	_safe_positions.append(bank)
	global_position = bank
	velocity = Vector3.ZERO
	snap_camera()
	if Game.free_camera:
		pivot.look_at(destination, Vector3.UP)
		pivot.rotation.x = deg_to_rad(-28)
	else:
		pivot.rotation_degrees = Vector3(fixed_pitch,0,0)
	set_view(pivot.rotation_degrees)
	model.rotation.y = pivot.rotation.y
