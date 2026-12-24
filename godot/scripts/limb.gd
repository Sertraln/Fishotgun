class_name Limb
extends RefCounted
## Un bras en trois morceaux (Bras, AvantBras, Main) replié tout seul : on dit où va le poignet,
## le coude se place. Tous les gestes de Lionel et du Don passent d'une pose à l'autre par to().

## Une pose : poignet, sens des doigts, côté du pouce, et où pointe le coude.
class Pose:
	var wrist: Vector3
	var turn: Quaternion
	var elbow: Vector3

	func _init(at: Vector3, way: Vector3, up: Vector3, bend: Vector3) -> void:
		wrist = at
		turn = Basis.looking_at(way, up).get_rotation_quaternion()
		elbow = bend

var now: Pose
## Petit mouvement par-dessus la pose (respiration, balancement).
var sway := Vector3.ZERO
var hand: Node3D
var _upper: Node3D
var _fore: Node3D
var _a: float
var _b: float
var _moving: Tween


func _init(model: Node, side: String, upper: float, fore: float, start: Pose) -> void:
	_upper = model.find_child("Bras" + side, true, false)
	_fore = model.find_child("AvantBras" + side, true, false)
	hand = model.find_child("Main" + side, true, false)
	_a = upper
	_b = fore
	now = start
	settle()


## Glisse vers une autre pose ; « arc » : détour au milieu du geste.
func to(host: Node, goal: Pose, time: float, arc := Vector3.ZERO, ease_type := Tween.EASE_IN_OUT) -> Tween:
	if _moving:
		_moving.kill()
	var from := now
	_moving = host.create_tween()
	_moving.tween_method(func(t: float): now = mix(from, goal, t, arc), 0.0, 1.0, time).set_trans(Tween.TRANS_CUBIC if ease_type == Tween.EASE_IN_OUT else Tween.TRANS_BACK).set_ease(ease_type)
	return _moving


static func mix(a: Pose, b: Pose, t: float, arc := Vector3.ZERO) -> Pose:
	var made := Pose.new(a.wrist.lerp(b.wrist, t) + arc * sin(clampf(t, 0.0, 1.0) * PI), Vector3.FORWARD, Vector3.UP, a.elbow.lerp(b.elbow, t))
	made.turn = a.turn.slerp(b.turn, clampf(t, 0.0, 1.0))
	return made


## Pose les trois morceaux. À appeler à chaque image.
func settle() -> void:
	var from := _upper.position
	var wrist := now.wrist + sway
	var way := wrist - from
	var far := maxf(way.length(), 0.05)
	way /= far
	# Hors de portée, le bras s'étire un peu, comme dans un dessin animé.
	var stretch := maxf(1.0, far / ((_a + _b) * 0.985))
	var a := _a * stretch
	var b := _b * stretch
	var along := clampf((a * a - b * b + far * far) / (2.0 * far), -a, a)
	var out := now.elbow - way * now.elbow.dot(way)
	var bend := from + way * along + out.normalized() * sqrt(maxf(0.0, a * a - along * along))
	_aim(_upper, from, bend, stretch)
	_aim(_fore, bend, wrist, stretch)
	hand.position = wrist
	hand.basis = Basis(now.turn)


static func _aim(bone: Node3D, from: Vector3, to_point: Vector3, stretch: float) -> void:
	var way := (to_point - from).normalized()
	bone.position = from
	bone.basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK) * Basis.from_scale(Vector3(1, 1, stretch))
