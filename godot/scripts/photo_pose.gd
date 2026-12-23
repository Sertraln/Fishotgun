class_name PhotoPose
extends SkeletonModifier3D
## Les poses du mode photo, posées par-dessus l'animation gelée. Le modèle regarde vers -Z.
## Directions des membres : x vers l'extérieur, y vers le haut, z vers l'arrière.

## arms et legs : [côté droit, côté gauche], chacun [haut du membre, bout du membre] ; lean : le buste (x en
## arrière, z sur le côté) ; head : la tête (x lève, y tourne, z penche) ; stretch : longueur des bras.
## under : hauteur du modèle à poser au sol (0 : les pieds) ; lift : décollage ; tip : corps couché sur le dos.
const POSES := [
	{"name": "Naturel"},
	{"name": "Debout", "arms": [[Vector3(0.35, -1, 0), Vector3(0.3, -1, 0)], [Vector3(0.35, -1, 0), Vector3(0.3, -1, 0)]],
		"legs": [[Vector3(0, -1, 0), Vector3(0, -1, 0)], [Vector3(0, -1, 0), Vector3(0, -1, 0)]]},
	# Jambes tendues en V, bras en arrière qui le soutiennent, regard un peu vers le ciel.
	{"name": "Assis", "arms": [[Vector3(0.75, -0.62, 0.75), Vector3(0.4, -1, 0.35)], [Vector3(0.75, -0.62, 0.75), Vector3(0.4, -1, 0.35)]],
		"legs": [[Vector3(0.55, 0, -1), Vector3(0.55, 0, -1)], [Vector3(0.55, 0, -1), Vector3(0.55, 0, -1)]],
		"lean": Vector3(0.26, 0, 0), "head": Vector3(0.1, 0, 0), "stretch": 1.35, "under": SitPose.BASE},
	{"name": "Coucou", "arms": [[Vector3(1, 0.45, -0.4), Vector3(0.6, 1, -0.4)], [Vector3(0.45, -1, 0), Vector3(0.3, -1, 0)]],
		"legs": [[Vector3(0.12, -1, 0), Vector3(0.12, -1, 0)], [Vector3(0.12, -1, 0), Vector3(0.12, -1, 0)]],
		"lean": Vector3(0, 0, 0.08), "head": Vector3(0.05, 0, 0.16), "stretch": 1.6},
	{"name": "Victoire", "arms": [[Vector3(0.9, 0.95, -0.2), Vector3(0.6, 1, -0.2)], [Vector3(0.9, 0.95, -0.2), Vector3(0.6, 1, -0.2)]],
		"legs": [[Vector3(0.3, -1, 0), Vector3(0.3, -1, 0)], [Vector3(0.3, -1, 0), Vector3(0.3, -1, 0)]],
		"head": Vector3(0.28, 0, 0), "stretch": 1.7},
	{"name": "En l'air", "arms": [[Vector3(1, 0.55, -0.1), Vector3(1, 0.7, -0.1)], [Vector3(1, 0.55, -0.1), Vector3(1, 0.7, -0.1)]],
		"legs": [[Vector3(0.75, -0.8, -0.35), Vector3(0.35, -0.8, 0.7)], [Vector3(0.75, -0.8, 0.3), Vector3(0.35, -0.7, 0.9)]],
		"lean": Vector3(-0.1, 0, -0.1), "head": Vector3(0.2, 0, -0.08), "stretch": 1.45, "lift": 1.0},
	{"name": "Pensif", "arms": [[Vector3(0.25, -0.25, -1), Vector3(-0.35, 0.9, -0.3)], [Vector3(0.6, -0.5, -0.7), Vector3(-0.9, -0.1, -0.6)]],
		"legs": [[Vector3(0.1, -1, 0), Vector3(0.1, -1, 0)], [Vector3(0.2, -1, -0.1), Vector3(0.2, -1, -0.1)]],
		"lean": Vector3(-0.05, 0, 0), "head": Vector3(0.12, 0.3, -0.14), "stretch": 1.3},
	{"name": "Allongé", "arms": [[Vector3(1, 0.1, 0.35), Vector3(1, 0.35, 0.1)], [Vector3(1, 0.1, 0.35), Vector3(1, 0.35, 0.1)]],
		"legs": [[Vector3(0.3, -1, 0.05), Vector3(0.3, -1, 0.05)], [Vector3(0.15, -0.8, -0.65), Vector3(0.1, -0.85, 0.6)]],
		"stretch": 1.5, "tip": 1.3},
]

## Remontée des hanches quand il est assis par terre, pour que les jambes reposent sur le sol.
const HIP_RISE := 0.12

var pose := 0
## Part du chemin vers la pose, faite en une image (le temps du jeu est arrêté).
var ease := 1.0
## Dernières rotations montrées, pour passer d'une pose à l'autre en douceur.
var _shown := {}


func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	var want: Dictionary = POSES[pose]
	var natural := pose == 0
	var lean: Vector3 = want.get("lean", Vector3.ZERO)
	var body := skel.find_bone("Os.007")
	_turn(skel, body, skel.get_bone_rest(body).basis.get_rotation_quaternion() if not natural else skel.get_bone_pose_rotation(body), lean)
	var head := skel.find_bone("Os")
	_turn(skel, head, skel.get_bone_rest(head).basis.get_rotation_quaternion() if not natural else skel.get_bone_pose_rotation(head), want.get("head", Vector3.ZERO))
	for limb: Array in [["arms", "Os.005.", "Os.006."], ["legs", "Os.003.", "Os.004."]]:
		for side in 2:
			for part in 2:
				var b := skel.find_bone(limb[part + 1] + "RL"[side])
				if natural:
					_show(skel, b, skel.get_bone_pose_rotation(b))
					continue
				var aim: Vector3 = want[limb[0]][side][part]
				# Le côté droit du squelette est du côté des x négatifs.
				aim.x *= -1.0 if side == 0 else 1.0
				var shift := Vector3.ZERO
				if limb[0] == "legs" and part == 0 and want.has("under"):
					# Plus haut que sur un banc, où les cuisses rentrent dans l'assise.
					shift = Vector3(0, HIP_RISE, SitPose.HIP_SHIFT.z)
				skel.set_bone_pose_position(b, skel.get_bone_rest(b).origin + shift)
				var rest := skel.get_bone_global_rest(b).basis.orthonormalized()
				var turned := Quaternion(rest.y, aim.normalized()) * rest.get_rotation_quaternion()
				var over := skel.get_bone_parent(b)
				var above := skel.get_bone_global_pose(over).basis.get_rotation_quaternion() if over >= 0 else Quaternion.IDENTITY
				_show(skel, b, above.inverse() * turned)
				if limb[0] == "arms" and part == 0:
					skel.set_bone_pose_scale(b, Vector3(1.1, want.get("stretch", 1.0), 1.1))
				elif want.has("under") and part == 0:
					skel.set_bone_pose_scale(b, Vector3(1.0, 1.35, 1.0))


## Tourne un os depuis sa pose « from », selon des angles donnés dans le repère du modèle.
func _turn(skel: Skeleton3D, b: int, from: Quaternion, by: Vector3) -> void:
	var over := skel.get_bone_parent(b)
	var above := skel.get_bone_global_pose(over).basis.get_rotation_quaternion() if over >= 0 else Quaternion.IDENTITY
	_show(skel, b, above.inverse() * Quaternion.from_euler(by) * above * from)


func _show(skel: Skeleton3D, b: int, goal: Quaternion) -> void:
	var now: Quaternion = _shown.get(b, skel.get_bone_pose_rotation(b))
	_shown[b] = now.slerp(goal.normalized(), ease)
	skel.set_bone_pose_rotation(b, _shown[b])
