class_name SitPose
## Pose assise pour les modèles lapin et marchand (même squelette pour les jambes).
## Les cuisses passent à l'horizontale vers l'avant et les tibias retombent.

const HIP := 1.45
const KNEE := -1.45
## Hauteur dont le modèle descend quand il est assis (à l'échelle 1).
const DROP := 0.27


static func apply(model: Node, on: bool) -> void:
	for skel in model.find_children("*", "Skeleton3D", true, false):
		var s := skel as Skeleton3D
		for b in s.get_bone_count():
			var bone := s.get_bone_name(b)
			var turn := 0.0
			if bone.begins_with("Os.003"):
				turn = HIP
			elif bone.begins_with("Os.004"):
				turn = KNEE
			else:
				continue
			var rest := s.get_bone_rest(b).basis.get_rotation_quaternion()
			s.set_bone_pose_rotation(b, rest * Quaternion(Vector3.RIGHT, turn) if on else rest)


static func freeze(model: Node, on: bool) -> void:
	for ap in model.find_children("*", "AnimationPlayer", true, false):
		var player := ap as AnimationPlayer
		if on:
			player.play("reste")
			player.advance(0.0)
			player.pause()
		else:
			player.play("reste")
