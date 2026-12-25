class_name SitPose
## Pose assise pour les modèles lapin et marchand (même squelette pour les jambes).
## Le modèle regarde vers -Z : les cuisses partent vers l'avant, genoux pliés à 90 degrés,
## tibias pendants. Mesures à l'échelle 1, pieds du modèle à y = 0.

const HIP := -1.42
const KNEE := 1.38
## Les hanches descendent et avancent sous le ventre rond, sinon il cache les cuisses.
const HIP_SHIFT := Vector3(0.0, -0.07, -0.13)
## Hauteur du dessous du corps, qui se pose sur l'assise.
const BASE := 0.34


## « by » : 0 debout, 1 assis, pour passer de l'un à l'autre en douceur.
static func apply(model: Node, on: bool, by := 1.0) -> void:
	for skel in model.find_children("*", "Skeleton3D", true, false):
		var s := skel as Skeleton3D
		for b in s.get_bone_count():
			var bone := s.get_bone_name(b)
			var turn := 0.0
			var shift := Vector3.ZERO
			if bone.begins_with("Os.003"):
				turn = HIP
				shift = HIP_SHIFT
			elif bone.begins_with("Os.004"):
				turn = KNEE
			else:
				continue
			var rest := s.get_bone_rest(b)
			var turned := rest.basis.get_rotation_quaternion()
			s.set_bone_pose_rotation(b, turned * Quaternion(Vector3.RIGHT, turn * by) if on else turned)
			s.set_bone_pose_position(b, rest.origin + shift * by if on else rest.origin)


static func freeze(model: Node, on: bool) -> void:
	for ap in model.find_children("*", "AnimationPlayer", true, false):
		var player := ap as AnimationPlayer
		if on:
			player.play("reste")
			player.advance(0.0)
			player.pause()
		else:
			player.play("reste")
