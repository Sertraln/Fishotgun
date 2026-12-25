class_name Grip
extends SkeletonModifier3D
## Pose les pattes là où elles doivent être : chacune rejoint son repère, coude plié vers le bas et l'extérieur.
## Pour tenir une aiguille, une canne, un livre… Un repère est un nœud, qui peut bouger ; sans repère, le bras reste
## à l'animation. Avec deux repères, chaque patte prend celui de son côté : les bras ne se croisent jamais.

## Longueurs du bras et de l'avant-bras, jusqu'au milieu de la patte, à l'échelle 1.
const UPPER := 0.2957
const FORE := 0.25
## Un bras court peut s'étirer un peu, comme dans un dessin animé.
const STRETCH := 1.45

var right: Node3D
var left: Node3D
## De 0, bras de l'animation, à 1 ; atteint en douceur.
var wanted := 1.0
var held := 0.0
## Où pointent les coudes (x vers l'extérieur).
var elbow := Vector3(0.75, -1.0, 0.15)


static func give(who: Node3D, at_right: Node3D, at_left: Node3D, soft := false) -> Grip:
	var made := Grip.new()
	made.right = at_right
	made.left = at_left
	made.held = 0.0 if soft else 1.0
	who.find_children("*", "Skeleton3D", true, false)[0].add_child(made)
	return made


func _process_modification_with_delta(delta: float) -> void:
	held = move_toward(held, wanted, delta * 4.0)
	if held <= 0.0:
		return
	var skel := get_skeleton()
	var hands: Array = [right, left]
	if hands.all(is_instance_valid) and skel.to_local(right.global_position).x > skel.to_local(left.global_position).x:
		hands.reverse()
	for arm: Array in [["Os.005.R", "Os.006.R", hands[0], -1.0], ["Os.005.L", "Os.006.L", hands[1], 1.0]]:
		if not is_instance_valid(arm[2]):
			continue
		var upper := skel.find_bone(arm[0])
		var fore := skel.find_bone(arm[1])
		skel.set_bone_pose_position(upper, skel.get_bone_pose_position(upper).lerp(skel.get_bone_rest(upper).origin, held))
		var from := skel.get_bone_global_pose(upper).origin
		var to: Vector3 = skel.global_transform.affine_inverse() * (arm[2] as Node3D).global_position - from
		var far := maxf(to.length(), 0.08)
		var way := to / far
		var longer := clampf(far / (UPPER + FORE - 0.004), 1.0, STRETCH)
		var a := UPPER * longer
		var b := FORE * longer
		far = clampf(far, absf(a - b) + 0.01, a + b - 0.002)
		# Loi des cosinus : l'angle à l'épaule, dans le plan du coude.
		var bend := acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
		var pole := Vector3(elbow.x * arm[3], elbow.y, elbow.z)
		pole = (pole - way * pole.dot(way)).normalized()
		var first := way * cos(bend) + pole * sin(bend)
		_aim(skel, upper, first)
		_aim(skel, fore, (way * far - first * a).normalized())
		if longer > 1.0:
			skel.set_bone_pose_scale(upper, Vector3.ONE.lerp(Vector3(1.0, longer, 1.0), held))


func _aim(skel: Skeleton3D, bone: int, way: Vector3) -> void:
	var now := skel.get_bone_pose_rotation(bone)
	var pose := skel.get_bone_global_pose(bone).basis.orthonormalized()
	var above := skel.get_bone_global_pose(skel.get_bone_parent(bone)).basis.orthonormalized().get_rotation_quaternion()
	skel.set_bone_pose_rotation(bone, now.slerp(above.inverse() * Quaternion(pose.y, way) * pose.get_rotation_quaternion(), held))
