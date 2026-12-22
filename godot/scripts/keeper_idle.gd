class_name KeeperIdle
## Respiration du marchand au repos.
## Son export s'arrête à la moitié du mouvement : les bras repartaient en arrière en plein élan et
## le corps s'enfonçait dans des jambes raides. Il a les mêmes os que le lapin : on reprend donc
## la respiration complète de celui-ci (2 s, en boucle), avec le balancement de tête du marchand.

const RABBIT := preload("res://assets/models/player_rounded.glb")
const HEAD := "Os"
const BODY := "Os_007"


static func setup(keeper: Node3D) -> void:
	var skel := keeper.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var player := keeper.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_tie_belt(keeper, skel)
	var lib := player.get_animation_library("")
	# Un second appel (retour dans le monde) retrouve l'animation déjà préparée.
	if not lib.has_animation("respire"):
		lib.add_animation("respire", _breath(player.get_animation("reste"), skel))
	player.play("respire")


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
	return breath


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
