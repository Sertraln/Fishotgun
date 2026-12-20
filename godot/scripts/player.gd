extends CharacterBody3D
## Le lapin pêcheur : déplacement en 3e personne avec une vraie physique
## (gravité, saut, pentes, collisions), caméra orbitale et animations.

@export var walk_speed := 6.0
@export var sprint_multiplier := 1.6
@export var acceleration := 12.0     ## vitesse à laquelle on atteint la vitesse voulue (au sol)
@export var air_control := 0.35      ## part du contrôle gardée en l'air
@export var jump_velocity := 7.5
@export var gravity := 20.0
@export var turn_speed := 10.0       ## vitesse de rotation du modèle vers la direction de marche
@export var camera_distance := 7.3
## Hauteur du point visé par la caméra, en proportion de la taille du lapin.
@export var camera_height := 0.9
@export var min_pitch := -75.0
@export var max_pitch := 50.0
## Rotation à appliquer au modèle pour qu'il regarde vers l'avant (+Z local du modèle importé).
@export var model_yaw_offset := 180.0

signal fell_in_water

## Hauteur de l'eau (réglée par le monde). Le lapin "tombe à l'eau" quand ses pieds
## passent sous ce niveau moins water_depth_limit.
var water_level := -INF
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
var _in_water := false
var _current_anim := ""
var _landing := 0.0
var _airborne := false
var _stride := 0.0


func _ready() -> void:
	arm.spring_length = camera_distance
	arm.add_excluded_object(get_rid())
	_fit_model_on_feet()
	_anim = _find_anim_player(model)
	if _anim:
		for a in ["reste", "walk"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_play("reste")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Place les pieds du modèle sur l'origine du corps physique, quelle que soit
## l'origine choisie dans Blender.
func _fit_model_on_feet() -> void:
	var box := _merged_aabb(model, model.global_transform.affine_inverse())
	if box.size != Vector3.ZERO:
		model.position.y -= box.position.y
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
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation_degrees.y -= event.relative.x * Game.mouse_sensitivity
		var pitch: float = pivot.rotation_degrees.x - event.relative.y * Game.mouse_sensitivity
		pivot.rotation_degrees.x = clampf(pitch, min_pitch, max_pitch)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		# Maintenir Espace enchaîne les sauts automatiquement.
		if Input.is_action_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

	# Direction relative à la caméra, à plat (vecteur normalisé : pas plus rapide en diagonale).
	var yaw := pivot.global_basis.get_euler().y
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var speed := walk_speed * (sprint_multiplier if controls_enabled and Input.is_action_pressed("sprint") else 1.0)
	var target := dir * speed
	var accel := acceleration * (1.0 if is_on_floor() else air_control)
	velocity.x = lerpf(velocity.x, target.x, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target.z, clampf(accel * delta, 0.0, 1.0))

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


func _track_safe_position(delta: float) -> void:
	_safe_timer += delta
	if _safe_timer < 0.25:
		return
	_safe_timer = 0.0
	if is_on_floor() and global_position.y > water_level + 0.15:
		_safe_positions.append(global_position)
		if _safe_positions.size() > 8:
			_safe_positions.pop_front()


## Ramène le lapin sur la terre ferme, environ une seconde avant sa chute.
func return_to_safe_ground() -> void:
	var target := spawn_point
	if _safe_positions.size() > 0:
		target = _safe_positions[maxi(0, _safe_positions.size() - 4)]
	global_position = target + Vector3.UP * 0.3
	velocity = Vector3.ZERO
	_safe_positions.clear()
	_in_water = false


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
	camera.fov = lerpf(camera.fov, 82.0 if running and Game.motion else 77.0, minf(delta * 6.0, 1.0))
	if _anim:
		_play("walk" if moving or air else "reste")
		_anim.speed_scale = 0.25 if air else clampf(speed * 0.24, 0.65, 2.2) if moving else 1.0


func _play(anim_name: String, speed := 1.0) -> void:
	if _anim == null or _current_anim == anim_name or not _anim.has_animation(anim_name):
		return
	_current_anim = anim_name
	# Fondu de 0,2 s : remplace les animations de transition dont Ursina avait besoin.
	_anim.play(anim_name, 0.2, speed)


func set_controls_enabled(on: bool) -> void:
	controls_enabled = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func arrive(bank: Vector3, destination: Vector3) -> void:
	_safe_positions.clear()
	_safe_positions.append(bank)
	global_position = bank
	velocity = Vector3.ZERO
	pivot.look_at(destination, Vector3.UP)
	pivot.rotation.x = deg_to_rad(-26.0 if bank.distance_to(spawn_point)>1.0 else -12.0)
	model.rotation.y = pivot.rotation.y
	# Ignore le déplacement artificiel lors de la recapture de la souris.
	Input.flush_buffered_events()
