class_name KeeperIdle
## Respiration du marchand au repos.
## Son export s'arrête à la moitié du mouvement : les bras repartaient en arrière en plein élan et
## le corps s'enfonçait dans des jambes raides. Il a les mêmes os que le lapin : on reprend donc
## la respiration complète de celui-ci (2 s, en boucle), avec le balancement de tête du marchand.
## Dans les deux exports, tout ralentit et s'arrête en même temps au raccord : chaque os suit donc
## une onde régulière, et la tête est décalée pour qu'il y ait toujours quelque chose en mouvement.

const RABBIT := preload("res://assets/models/player_rounded.glb")
const HEAD := "Os"
const BODY := "Os_007"
## Décalage de la tête par rapport au corps (secondes).
const HEAD_LAG := 0.35
const STEPS := 48


static func setup(keeper: Node3D) -> void:
	var skel := keeper.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := keeper.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_tie_belt(keeper, skel)
	var lib := player.get_animation_library("")
	# Un second appel (retour dans le monde) retrouve l'animation déjà préparée.
	if not lib.has_animation("respire"):
		lib.add_animation("respire", _breath(player.get_animation("reste"), skel))
	player.play("respire")


## Visages dessinés par tools/bake_moods.gd ; "" pour celui de tous les jours.
static func wear(look: String, keeper: Node3D) -> void:
	var head := keeper.find_child("head", true, false) as MeshInstance3D
	if not head.has_meta("plain"):
		# Sa matière est partagée avec le corps : la tête prend sa propre copie.
		head.set_surface_override_material(0, head.get_active_material(0).duplicate())
		head.set_meta("plain", head.get_active_material(0).get_shader_parameter("albedo_tex"))
	head.get_active_material(0).set_shader_parameter("albedo_tex", load("res://assets/textures/faces/marchand_%s.png" % look) if look else head.get_meta("plain"))


static func _breath(own: Animation, skel: Skeleton3D) -> Animation:
	var rabbit := RABBIT.instantiate()
	var source := rabbit.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var breath := source.get_animation("reste").duplicate(true) as Animation
	rabbit.free()
	breath.loop_mode = Animation.LOOP_LINEAR
	for t in range(breath.get_track_count() - 1, -1, -1):
		var bone := breath.track_get_path(t).get_concatenated_subnames()
		# Le marchand n'a pas les os d'oreilles du lapin, et sa tête a son propre mouvement.
		if skel.find_bone(bone) < 0 or bone == HEAD:
			breath.remove_track(t)
	# La tête fait un aller-retour complet dans l'export : on l'étale sur toute la respiration.
	var slow := breath.length / own.length
	for t in own.get_track_count():
		if own.track_get_path(t).get_concatenated_subnames() != HEAD:
			continue
		var to := breath.add_track(own.track_get_type(t))
		breath.track_set_path(to, own.track_get_path(t))
		var last := own.track_get_key_count(t) - 1
		for k in last + 1:
			# La dernière clé reprend la première, pour que la boucle ne saute pas.
			breath.track_insert_key(to, own.track_get_key_time(t, k) * slow, own.track_get_key_value(t, k if k < last else 0))
	for t in breath.get_track_count():
		_even_out(breath, t, HEAD_LAG if breath.track_get_path(t).get_concatenated_subnames() == HEAD else 0.0)
	return breath


## Remplace une piste par sa première harmonique : même amplitude, sans pause en bout de course.
static func _even_out(anim: Animation, t: int, lag: float) -> void:
	if anim.track_get_key_count(t) < 3:
		return
	var turning := anim.track_get_type(t) == Animation.TYPE_ROTATION_3D
	var mean := Vector4.ZERO
	var c := Vector4.ZERO
	var s := Vector4.ZERO
	for i in STEPS:
		var at := anim.length * i / STEPS
		var v := Vector4.ZERO
		if turning:
			var q := anim.rotation_track_interpolate(t, at)
			v = Vector4(q.x, q.y, q.z, q.w)
			# q et -q sont la même rotation : on reste du même côté pour pouvoir les moyenner.
			if v.dot(mean) < 0.0:
				v = -v
		else:
			var p: Vector3 = anim.position_track_interpolate(t, at) if anim.track_get_type(t) == Animation.TYPE_POSITION_3D else anim.scale_track_interpolate(t, at)
			v = Vector4(p.x, p.y, p.z, 0.0)
		mean += v
		c += v * cos(TAU * i / STEPS)
		s += v * sin(TAU * i / STEPS)
	mean /= STEPS
	c *= 2.0 / STEPS
	s *= 2.0 / STEPS
	for k in range(anim.track_get_key_count(t) - 1, -1, -1):
		anim.track_remove_key(t, k)
	for i in STEPS + 1:
		var a := TAU * (float(i) / STEPS - lag / anim.length)
		var v := mean + c * cos(a) + s * sin(a)
		var value: Variant = Quaternion(v.x, v.y, v.z, v.w).normalized() if turning else Vector3(v.x, v.y, v.z)
		anim.track_insert_key(t, anim.length * i / STEPS, value)


## La ceinture était posée à côté du squelette : elle restait immobile pendant que le corps bougeait.
static func _tie_belt(keeper: Node3D, skel: Skeleton3D) -> void:
	var belt := keeper.get_node_or_null("Cylinder_001") as Node3D
	var body := skel.get_node_or_null(BODY) as BoneAttachment3D
	if belt == null or body == null:
		return
	var at := Transform3D.IDENTITY
	var node: Node3D = skel
	while node != keeper:
		at = node.transform * at
		node = node.get_parent()
	at *= skel.get_bone_global_rest(skel.find_bone(body.bone_name))
	var place := at.affine_inverse() * belt.transform
	belt.reparent(body, false)
	belt.transform = place
