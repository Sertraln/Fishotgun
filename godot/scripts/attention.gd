class_name Attention
extends Node3D
## Un personnage à qui on peut parler : quand le lapin approche, une petite bulle s'ouvre
## au-dessus de sa tête et son regard le suit.

const SEE := 9.0
const TALK := 7.0
## Il ne se dévisse pas la tête : au-delà de MAX_TURN il s'arrête, et dans son dos il laisse tomber.
const MAX_TURN := 1.05
const LOSE := 2.3

var world: Node3D
## Reçoit l'angle de la tête (radians, positif vers sa gauche).
var turn: Callable
var _yaw := 0.0
var _open := 0.0
var _clock := 0.0
var _bubble: Sprite3D


## Tourne l'os de la tête d'un modèle du lapin ou du marchand, par-dessus l'animation en cours.
class Neck extends SkeletonModifier3D:
	var yaw := 0.0
	var pitch := 0.0

	func _process_modification_with_delta(_delta: float) -> void:
		var skel := get_skeleton()
		var head := skel.find_bone("Os")
		if head < 0 or absf(yaw) + absf(pitch) < 0.001:
			return
		var pose := skel.get_bone_global_pose(head).basis.get_rotation_quaternion()
		var above := skel.get_bone_global_pose(skel.get_bone_parent(head)).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(head, above.inverse() * Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch) * pose)


static func neck(model: Node) -> Neck:
	var made := Neck.new()
	model.find_children("*", "Skeleton3D", true, false)[0].add_child(made)
	return made


## who regarde vers son -Z ; tall : hauteur de la bulle.
static func give(who: Node3D, w: Node3D, tall: float, turn_head: Callable) -> Attention:
	var made := Attention.new()
	made.name = "Attention"
	made.world = w
	made.turn = turn_head
	who.add_child(made)
	made.position.y = tall
	return made


func _ready() -> void:
	_bubble = Sprite3D.new()
	_bubble.texture = preload("res://assets/ui/bulle.png")
	_bubble.hframes = 3
	_bubble.pixel_size = 0.034
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Toujours lisible, même sous le toit de la boutique.
	_bubble.no_depth_test = true
	_bubble.render_priority = 5
	_bubble.hide()
	add_child(_bubble)


## Angle à donner à la tête pour regarder « at », en restant humain.
static func glance(who: Node3D, at: Vector3) -> float:
	var to := who.global_transform.affine_inverse() * at
	var angle := atan2(-to.x, -to.z)
	return 0.0 if absf(angle) > LOSE else clampf(angle, -MAX_TURN, MAX_TURN)


func _process(delta: float) -> void:
	if world.player == null:
		return
	_clock += delta
	var who := get_parent() as Node3D
	var at: Vector3 = world.player.global_position
	var far := who.global_position.distance_to(at)
	var goal := glance(who, at) if far < SEE and world.player.is_visible_in_tree() else 0.0
	_yaw = lerp_angle(_yaw, goal, 1.0 - exp(-7.0 * delta))
	turn.call(_yaw)
	var wanted: bool = far < TALK and not (world.preview or world.travelling or world.fishing or Dialogue.active)
	_open = move_toward(_open, 1.0 if wanted else 0.0, delta * (4.0 if wanted else 7.0))
	_bubble.visible = _open > 0.0
	# Elle gonfle un peu trop puis se pose.
	_bubble.scale = Vector3.ONE * maxf(0.01, _open * (1.0 + 0.7 * sin(_open * PI) * (1.0 - _open) * 2.0))
	_bubble.frame = int(_clock * 2.6) % 3
	_bubble.offset.y = 11.0 + 1.6 * sin(_clock * 2.6)
