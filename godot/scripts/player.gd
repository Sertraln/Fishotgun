extends CharacterBody3D
## Le lapin pêcheur : déplacement en 3e personne avec une vraie physique
## (gravité, saut, pentes, collisions), caméra et animations.
## La caméra le suit ; la souris ou le stick droit la tournent.

## Limite du bhop (la version d'origine plafonnait à 13,5 et 4 sauts enchaînés).
## La commande « speed » de la console l'enlève, « speed reset » la remet.
## Marge sous les pieds pour qu'ils ne s'enfoncent pas dans le sol.
const FOOT_LIFT := 0.045
## Arme dans le dos : redressée (degrés) et remontée (mètres) par rapport au modèle Blender,
## sinon le chat au bout du canon s'enfonce de 20 cm dans le sol.
const GUN_TILT := 25.0
const GUN_RAISE := 0.12
## Chute dans l'eau : le modèle descend jusqu'à disparaître, oreilles comprises.
const DIVE_DEPTH := 2.6
const DIVE_TIME := 0.3
## Modèles proposés par la commande « model » de la console (choix gardé dans Game.skin).
const SKINS := {
	"rabbit": "res://assets/models/pruneau.glb",
	"old_rabbit": "res://assets/models/player.glb",
	"shopkeeper": "res://assets/models/Shopkeeper_rounded.glb",
	"old_shopkeeper": "res://assets/models/Shopkeeper.glb",
}
var _skin := "rabbit"
## Le lapin de la portée que montre la peau « rabbit » (kin.gd).
var _hero := "pruneau"
## P1 à P4, de 0 à 3 (party.gd).
var seat := 0
## Ce qui colle aux pattes : 1 rien, 0,5 deux fois moins vite.
var mire := 1.0
var seated := false
var _seat_return := Vector3.ZERO
## Le geyser qui le porte (geyser.gd). Ensuite il plane, les pattes en l'air, jusqu'à toucher le sol ou l'eau.
var spout: Geyser
## Celui qu'il vient de quitter : il ne le reprend pas avant d'avoir touché le sol.
var left_spout: Geyser
var gliding := false
## Sur le nuage ou juste au-dessous (cloud_isle.gd) : aucun point de retour ne s'y note.
var aloft := false
## Vitesse de chute quand il plane, et avancée du vol qui le dépose sur le nuage (négatif : pas encore parti).
const GLIDE := 4.6
var _toss := -1.0
var _toss_from := Vector3.ZERO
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
## Inclinaison de la caméra au départ (degrés, négatif = vers le bas) : on voit le lapin en entier.
const PITCH := -28.0
## Commande « fly » de la console : il vole à travers tout.
var flying := false
## Hauteur minimale de la caméra au-dessus de l'eau calme : la houle monte de 9 cm.
@export var water_clearance := 0.3
## Vitesse à laquelle la caméra rattrape le lapin.
@export var camera_follow := 8.0
@export var min_pitch := -75.0
@export var max_pitch := 50.0
## Rotation à appliquer au modèle pour qu'il regarde vers l'avant (+Z local du modèle importé).
@export var model_yaw_offset := 180.0

signal fell_in_water
## Les pieds viennent de percer l'eau en « at » ; force vaut environ 1 pour un saut ordinaire.
signal splashed(at: Vector3, force: float)

## Hauteur de l'eau (réglée par le monde). Le lapin "tombe à l'eau" quand ses pieds
## passent sous ce niveau moins water_depth_limit.
var water_level := -INF
## Donne le niveau de l'eau en (x, z) : il change sur le plateau du volcan.
var water_level_at: Callable
@export var water_depth_limit := 0.35

## Désactivé pendant une scène (pêche, menu) : le lapin ne bouge plus.
var controls_enabled := true
## À plusieurs, il pêche dans son coin d'écran : une scène qui rend la main aux autres ne la lui rend pas.
var fishing := false
## Le FishoBus qu'il a appelé, à plusieurs sur le même écran : les autres jouent pendant son trajet.
var riding: Node3D
## Le monde le ramène sur le chemin : il marche par là tout seul.
var led := Vector3.ZERO
## Pendant un combat, ce qu'il ne quitte pas des yeux : il marche de côté sans lui tourner le dos.
var foe := Vector3.INF
var spawn_point := Vector3.ZERO

@onready var model: Node3D = $Model
@onready var pivot: Node3D = $CameraPivot
## On entend depuis la tête du lapin, et non depuis la caméra, trop loin derrière lui
## pour distinguer la gauche de la droite.
@onready var ears: AudioListener3D = $CameraPivot/Ears
@onready var arm: SpringArm3D = $CameraPivot/SpringArm
@onready var camera: Camera3D = $CameraPivot/SpringArm/Camera

var _anim: AnimationPlayer
## Dernières positions sûres (sur la terre ferme), pour ramener le lapin après une chute dans l'eau.
var _safe_positions: Array[Vector3] = []
var _safe_timer := 0.0
var _jump_spot := Vector3.ZERO
## Vrai tant qu'on n'a pas retouché le sol depuis le dernier saut.
var _from_jump := false
## Recul choisi à la molette ; le bras se raccourcit si l'eau est en dessous.
var _zoom := 0.0
## Recul en plus, dans la bande basse d'un écran partagé (split.gd).
var room := 1.0
var _in_water := false
## Une seule éclaboussure par bain : remis à faux quand les pieds ressortent.
var _splashed := false
var _dive: Tween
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
## Sous terre, entre des parois qui ne sont pas pleines (galeries.gd).
var walled := false
## Il claque des dents, puis elles vibrent encore tant de secondes : sinon le noir n'existerait plus (echo.gd).
const CLAC := 3.0
var _clac := 0.0
var _wince := 0.0
## Le jeu n'explique ses dents qu'une fois.
static var _told := false


func _ready() -> void:
	arm.spring_length = camera_distance
	_zoom = camera_distance
	arm.add_excluded_object(get_rid())
	_fit_model_on_feet()
	_pivot_offset = pivot.position
	pivot.top_level = true
	pivot.global_position = global_position + _pivot_offset
	Toon.apply(model)
	Toon.as_character(model)
	Toon.outline(model)
	_give_arms()
	_raise_gun()
	_shadow = Toon.blob_shadow(0.9)
	_shadow.top_level = true
	add_child(_shadow)
	_anim = _find_anim_player(model)
	if _anim:
		for a in ["reste", "walk"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_play("reste")
	if seat == 0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	visibility_changed.connect(func():
		for one in _followers():
			# Qui prend le bus n'y emmène personne, et y reste caché.
			if not riding and not one.riding:
				one.visible = visible)
	Game.changed.connect(_refresh_hands)
	_refresh_hands()


## Ceux qui font comme lui, quand c'est lui qui agit : une scène arrête, cache ou déplace toute l'équipe.
func _followers() -> Array:
	return get_parent().players.filter(func(one): return one != self) if Party.several() and get_parent().get("player") == self else []


## Sa ligne est à l'eau, ou il est dans le bus : sa vue est à lui, et il ne marche pas.
func occupied() -> bool:
	return fishing or riding != null


## Son numéro, son lapin et où il regarde, pour la carte et la boussole (pal.gd dit la même chose).
func number() -> int:
	return Net.seat() if Net.on() else seat


func which() -> int:
	return Party.hero(seat)


func heading() -> Vector3:
	return -pivot.global_basis.z


## L'action de sa propre manette.
func _on(action: String) -> String:
	return Party.act(seat, action)


func _push() -> Vector2:
	return Input.get_vector(_on("move_left"), _on("move_right"), _on("move_forward"), _on("move_back"))


## Il tient son arme (pêche, boss) : rien dans le dos, même quand son équipement change.
var in_hand := false:
	set(now):
		in_hand = now
		if _arms:
			_arms.lean = 0.7 if now else 0.0
## Arme dans le dos et poisson dans les bras, selon ce qui est choisi.
var _gun_look := ""
var _load: Node3D
var _load_of := {}
var _arms: ArmsOut
var _neck: Attention.Neck
var _size := 1.0

func _refresh_hands() -> void:
	if seat >= Party.size():
		return
	# Les peaux de la console ne vont qu'à P1.
	var coat: String = Game.skin if seat == 0 else "rabbit"
	var id: String = Kin.LIST[Party.hero(seat)].id
	if (coat != _skin or id != _hero) and SKINS.has(coat):
		_skin = coat
		_hero = id
		set_skin(SKINS[_skin])
		return
	Tresors.wear(model)
	var gun := model.find_child("Shotgun", true, false) as MeshInstance3D
	var kit: Game.Kit = Game.kits[seat]
	var peel := Weapons.skin(kit.weapon, Weapons.level(kit.weapon)) if kit.weapon else 0
	var look := "%s%d" % [kit.weapon, peel]
	if gun:
		gun.visible = not kit.weapon.is_empty() and not in_hand
	if gun and kit.weapon and look != _gun_look:
		_gun_look = look
		Weapons.dress(gun, kit.weapon, peel)
	if gun:
		Weapons.ignite(gun, kit.flame > 0 and not kit.weapon.is_empty())
	update_cat()
	var fish: Dictionary = kit.bag[kit.held] if kit.held in range(kit.bag.size()) else {}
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
	_load = FishModel.build(fish)
	model.add_child(_load)
	_load.position = FishModel.hold(fish, _size)
	_load.scale = Vector3.ONE * 0.05
	_load.create_tween().tween_property(_load, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Lève les bras et les yeux au ciel, face à la caméra (scripts/obtained.gd), ou reprend sa pose.
func cheer(on: bool) -> void:
	_flail(on)
	var look := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _neck:
		look.tween_property(_neck, "pitch", 0.55 if on else 0.0, 0.3)
	if on:
		var facing := pivot.global_rotation.y + PI
		look.tween_property(model, "rotation:y", model.rotation.y + angle_difference(model.rotation.y, facing), 0.3)


## Les bras au ciel, ce qu'il porte rangé.
func _flail(on: bool) -> void:
	if is_instance_valid(_load):
		_load.visible = not on
	if _arms:
		_arms.skyward = on
		_arms.wanted = 1.0 if on or is_instance_valid(_load) else 0.0


## Deux coups de dents, « ta-clac ». Dans le noir, le son lui montre le décor.
func clac() -> void:
	_clac = CLAC
	Music.foley("dents")
	get_tree().call_group("echo", "ping", pivot.global_position)
	if Net.on():
		Net.clap.rpc(pivot.global_position)
	var alive := model.get_node_or_null("Alive") as Alive
	var bite := create_tween()
	for i in 2:
		if alive:
			bite.tween_callback(alive.gape.bind(0.045))
		bite.tween_property(_neck, "pitch", 0.09, 0.025)
		bite.tween_property(_neck, "pitch", 0.0, 0.05)
	_shiver(bite, 9, 0.05)


## Ses dents vibrent encore : un bruit sourd, la tête qui tremble, et rien ne se montre.
func _too_soon() -> void:
	_wince = 0.4
	Music.foley("dents", -9.0, 0.5)
	_shiver(create_tween(), 6, 0.09)
	if not _told:
		_told = true
		get_parent().hud.toast(Textes.one("clac.trop_tot"), seat)


## La tête tremble, de moins en moins.
func _shiver(on: Tween, times: int, wide: float) -> void:
	for i in times:
		on.tween_property(_neck, "roll", wide * (1.0 - float(i) / times) * (1.0 if i % 2 else -1.0), 0.035)
	on.tween_property(_neck, "roll", 0.0, 0.035)


## De 0, dès qu'il a claqué, à 1 : il peut recommencer.
func breath() -> float:
	return clampf(1.0 - _clac / CLAC, 0.0, 1.0)


## Un geyser l'emporte.
func soar(from: Geyser) -> void:
	spout = from
	gliding = false
	_toss = -1.0
	stop_momentum()
	velocity = Vector3.ZERO
	_flail(true)


## Porté : il flotte au sommet, tourne et se débat. L'eau qui retombe le lâche ; sauter fait partir plus tôt.
func _ride(delta: float) -> void:
	var top := spout.crest() - Vector3.UP * 0.2
	if _toss >= 0.0:
		_toss = minf(_toss + delta / 1.3, 1.0)
		global_position = _toss_from.lerp(spout.goal, _toss) + Vector3.UP * 3.2 * sin(_toss * PI)
		if _toss >= 1.0:
			_let_go()
	elif spout.holds_up() and not (controls_enabled and global_position.y > top.y - 1.0 and Input.is_action_just_pressed(_on("jump"))):
		global_position = global_position.lerp(top, 1.0 - exp(-13.0 * delta))
	elif spout.goal.is_finite():
		_toss = 0.0
		_toss_from = global_position
		Music.sfx("jump")
	else:
		var push := _push() if controls_enabled else Vector2.ZERO
		var yaw: float = get_parent().split.eye_of(self).global_basis.get_euler().y
		_let_go()
		velocity = Vector3(push.x, 0.0, push.y).rotated(Vector3.UP, yaw) * walk_speed * sprint_multiplier + Vector3.UP * jump_velocity
		Music.sfx("jump")
	var clock := Time.get_ticks_msec() * 0.001
	model.rotation = Vector3(0.18 * sin(clock * 11.0), model.rotation.y + delta * 3.4, 0.24 * sin(clock * 8.0)) if Game.motion else Vector3(0.0, model.rotation.y, 0.0)
	_play("walk")
	if _anim:
		_anim.speed_scale = 3.0
	_update_camera(delta)
	_update_shadow()


## Lâché en l'air : il plane jusqu'en bas.
func _let_go() -> void:
	left_spout = spout
	spout = null
	gliding = true
	velocity = Vector3.ZERO


## Le sol, l'eau ou un voyage : fini de planer.
func _touch_down() -> void:
	if gliding or spout:
		left_spout = null
		spout = null
		gliding = false
		_flail(false)


## Tend les deux bras devant lui par-dessus l'animation en cours, ou vers le ciel.
class ArmsOut extends SkeletonModifier3D:
	var wanted := 0.0
	var skyward := false
	## Les deux bras vers la droite, où est l’arme : la patte gauche passe devant lui.
	var lean := 0.0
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
			# Levé, le bras part d'abord sur le côté : la grosse tête descend jusqu'aux épaules, il la traverserait.
			var aim := Vector3(1.0 * side[1], 0.18, -0.42) if skyward else Vector3(-0.42 * side[1] + lean, -0.12, -1.0)
			var turn := Quaternion(pose.y, aim.normalized())
			var above := skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.get_rotation_quaternion()
			var ahead := above.inverse() * turn * pose.get_rotation_quaternion()
			var held := smoothstep(0.0, 1.0, _up)
			skel.set_bone_pose_rotation(b, now.slerp(ahead, held))
			# La course balance aussi l'épaule et l'avant-bras : chargés, ils restent en place.
			skel.set_bone_pose_position(b, skel.get_bone_pose_position(b).lerp(skel.get_bone_rest(b).origin, held))
			var fore := skel.find_bone(side[0].replace("005", "006"))
			var straight := skel.get_bone_rest(fore).basis.get_rotation_quaternion()
			if skyward:
				# Puis l'avant-bras monte le long de la joue, sans la toucher.
				var bent := (skel.get_bone_global_pose(b).basis.get_rotation_quaternion() * straight).inverse()
				var lift := bent * Vector3(0.55 * side[1], 1.0, -0.10).normalized()
				straight = straight * Quaternion(Vector3.UP, lift)
				# Bras courts, grosse tête : le coude doit dépasser la joue.
				skel.set_bone_pose_scale(b, Vector3.ONE.lerp(Vector3(1.0, 1.55, 1.0), _up))
				skel.set_bone_pose_scale(fore, Vector3.ONE.lerp(Vector3(1.0, 1.35, 1.0), _up))
			skel.set_bone_pose_rotation(fore, skel.get_bone_pose_rotation(fore).slerp(straight, held))


## Chat au bout du fusil (clin d'œil Postal 2), selon le choix fait dans le carnet.
func update_cat() -> void:
	CatGun.attach(model.find_child("Shotgun", true, false) as MeshInstance3D, Game.cat_gun)


## Coupe l'élan accumulé en enchaînant les sauts.
func stop_momentum() -> void:
	_chain = 0
	velocity.x = 0.0
	velocity.z = 0.0


## Change le modèle du joueur (console de triche). Le nouveau modèle garde
## les animations « reste » et « walk » s'il les possède.
func set_skin(path: String) -> void:
	for child in model.get_children():
		model.remove_child(child)
		child.queue_free()
	var family := _skin == "rabbit"
	var skin: Node3D = (Kin.LIST[Party.hero(seat)].model if family else load(path) as PackedScene).instantiate()
	model.add_child(skin)
	_size = Kin.LIST[Party.hero(seat)].size if family else 1.0
	skin.scale = Vector3.ONE * _size
	model.position.y = 0.0
	_fit_model_on_feet()
	# Le pivot de caméra est indépendant (top_level) : seule sa hauteur compte ici.
	_pivot_offset = Vector3(0, pivot.position.y, 0)
	snap_camera()
	Toon.apply(model)
	Toon.as_character(model)
	Toon.outline(model)
	_give_arms()
	_raise_gun()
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


## À plusieurs, son numéro flotte au-dessus de ses oreilles, à la couleur du joueur.
var _badge: Label3D

func wear_badge() -> void:
	if not _badge:
		_badge = Label3D.new()
		_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_badge.font_size = 64
		_badge.pixel_size = 0.0065
		_badge.outline_size = 22
		_badge.outline_modulate = Ink.DARK
		_badge.position.y = 2.75 * _size
		add_child(_badge)
		CurveFollow.attach(_badge)
	_badge.text = "P%d" % (number() + 1)
	_badge.modulate = Kin.SEATS[number()]
	_badge.visible = Party.crowd()
	# Juste devant la caméra d'un autre, il boucherait sa vue.
	_badge.visibility_range_begin = 5.0


func _give_arms() -> void:
	var skel := model.find_children("*", "Skeleton3D", true, false)
	if skel:
		_arms = ArmsOut.new()
		skel[0].add_child(_arms)
		_neck = Attention.neck(model)
	if _skin == "rabbit":
		Alive.give(model, _hero)


## Redresse l'arme à plat contre le dos. À appeler après _fit_model_on_feet, qui mesure le modèle d'origine.
func _raise_gun() -> void:
	var gun := model.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.rotate_object_local(Vector3.RIGHT, deg_to_rad(GUN_TILT))
		gun.position.y += GUN_RAISE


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


func _process(_delta: float) -> void:
	# À plat : l'inclinaison de la caméra ne doit pas fausser la gauche et la droite.
	ears.global_basis = Basis(Vector3.UP, pivot.global_rotation.y)
	# Bus, marchand, casino, fin : une autre caméra filme, c'est elle qui entend.
	if camera.current != ears.is_current():
		if camera.current:
			ears.make_current()
		else:
			ears.clear_current()


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or seat != Party.piloted:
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
	_clac -= delta
	_wince -= delta
	if controls_enabled and Input.is_action_just_pressed(_on("clac")):
		if _clac <= 0.0:
			clac()
		elif _wince <= 0.0:
			_too_soon()
	if seated:
		# Assis : un pas ou un saut suffit pour se relever.
		var push := _push() if controls_enabled else Vector2.ZERO
		if push.length() > 0.3 or (controls_enabled and Input.is_action_just_pressed(_on("jump"))):
			stand_up()
		else:
			_update_camera(delta)
			_update_shadow()
			return
	if flying and controls_enabled:
		var push := _push()
		var way := get_viewport().get_camera_3d().global_basis * Vector3(push.x, 0, push.y) + Vector3.UP * Input.get_axis("photo_down", "photo_up")
		global_position += way * (48.0 if Input.is_action_pressed(_on("sprint")) else 14.0) * delta
		velocity = Vector3.ZERO
		_update_model(Vector3(way.x, 0, way.z), delta)
		_update_camera(delta)
		_update_shadow()
		return
	if spout:
		_ride(delta)
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
		if aloft and not gliding and velocity.y < -GLIDE:
			gliding = true
			_flail(true)
		if gliding:
			velocity.y = maxf(velocity.y, -GLIDE)
	else:
		_touch_down()

	var input := Vector2.ZERO
	if controls_enabled:
		input = _push()
		# Maintenir Espace enchaîne les sauts automatiquement.
		if Input.is_action_pressed(_on("jump")) and is_on_floor():
			# Pas de plafond : chaque saut enchaîné ajoute de la vitesse (bhop).
			_chain = _chain+1 if _last_ground < 0.12 and input.length() > 0.7 else 0
			if Game.speed_cap:
				_chain = mini(_chain, MAX_CHAIN)
			velocity.y = jump_velocity + mini(_chain,4)*0.22
			Music.sfx("jump")
			# Point d'appel du saut : on y revient si ce saut finit dans l'eau.
			if global_position.y > water_level + 0.15 and not aloft:
				_jump_spot = global_position
				_from_jump = true

	# Direction relative à la caméra qui filme (fixe dans les salles), à plat ; pas plus rapide en diagonale.
	var yaw: float = get_parent().split.eye_of(self).global_basis.get_euler().y
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw) + led
	if dir.length() > 1.0:
		dir = dir.normalized()
	var speed := walk_speed * mire * (sprint_multiplier if controls_enabled and Input.is_action_pressed(_on("sprint")) else 1.0)
	var planar := Vector2(velocity.x,velocity.z)
	var wish := Vector2(dir.x,dir.z)
	if is_on_floor() and velocity.y <= 0.0:
		_last_ground += delta
		if _chain > 0 and controls_enabled and Input.is_action_pressed(_on("jump")) and planar.length() > speed:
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
	var plunge := -velocity.y
	move_and_slide()

	# Filet de sécurité : si on tombe sous la carte, retour au point de départ.
	if global_position.y < -40.0:
		global_position = spawn_point
		velocity = Vector3.ZERO

	_track_safe_position(delta)
	_touch_water(plunge)
	if not _in_water and global_position.y < water_level - water_depth_limit:
		_in_water = true
		_touch_down()
		fell_in_water.emit()

	_update_model(dir, delta)
	_update_camera(delta)
	_update_shadow()


## Éclaboussure à l'entrée dans l'eau : plus forte quand on tombe vite, petite dans une flaque.
func _touch_water(plunge: float) -> void:
	var depth := water_level - global_position.y
	if depth <= 0.0:
		_splashed = false
		return
	# Qui marche dans l'eau n'éclabousse qu'en perdant pied.
	if _splashed or (plunge < 2.0 and depth < water_depth_limit):
		return
	_splashed = true
	var force := clampf(remap(plunge, 2.0, 8.0, 0.5, 1.0), 0.5, 1.3)
	if is_on_floor():
		force = minf(force, 0.4 + depth)
	# Un peu devant, là où il s'enfonce.
	var at := global_position + Vector3(velocity.x, 0.0, velocity.z) * 0.05
	splashed.emit(Vector3(at.x, water_level, at.z), force)


## L'eau arrête son élan et l'avale, même là où le fond est trop haut pour le cacher.
func sink() -> void:
	velocity = Vector3(0.0, minf(velocity.y, 0.0), 0.0)
	if _dive:
		_dive.kill()
	_dive = create_tween()
	_dive.tween_property(model, "position:y", _model_base_y - DIVE_DEPTH, DIVE_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _update_camera(delta: float) -> void:
	if controls_enabled:
		# Stick droit de la manette.
		var look := Input.get_vector(_on("look_left"), _on("look_right"), _on("look_up"), _on("look_down"))
		if look.length() > 0.0:
			_turn_view(-look.x * 150.0 * delta, -look.y * 90.0 * delta)
	var target := global_position + _pivot_offset
	pivot.global_position = pivot.global_position.lerp(target, clampf(camera_follow * delta, 0.0, 1.0))
	_keep_above_water()


## Le bras évite le sol tout seul, mais pas l'eau, qui n'a pas de collision :
## on le raccourcit pour que la caméra reste au-dessus de la surface.
func _keep_above_water() -> void:
	var lowest := water_level + water_clearance
	pivot.global_position.y = maxf(pivot.global_position.y, lowest)
	arm.spring_length = _zoom * room
	var drop := -pivot.global_basis.z.y
	if drop > 0.0:
		arm.spring_length = minf(_zoom * room, (pivot.global_position.y - lowest) / drop)
	if walled:
		# La roche n'est qu'une peau : le bras, qui cherche sa place à tâtons, la traverserait. Un rayon le borne d'abord.
		var ray := PhysicsRayQueryParameters3D.create(pivot.global_position, pivot.global_position + pivot.global_basis.z * arm.spring_length, arm.collision_mask, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			arm.spring_length = maxf(0.1, pivot.global_position.distance_to(hit.position) - 0.35)


## Oriente la caméra d'un coup (degrés).
func set_view(view: Vector3) -> void:
	pivot.rotation_degrees = view


## Tourne la caméra (degrés).
func _turn_view(side: float, up: float) -> void:
	pivot.rotation_degrees.y += side
	pivot.rotation_degrees.x = clampf(pivot.rotation_degrees.x + up, min_pitch, max_pitch)
	# Le bras ne se règle qu'au prochain pas de physique : la caméra se rapproche tout de suite.
	_keep_above_water()
	camera.position.z = minf(camera.position.z, arm.spring_length)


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
	if not aloft and is_on_floor() and global_position.y > water_level + 0.15:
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
	if _dive:
		_dive.kill()
	model.position.y = _model_base_y
	snap_camera()


func _update_model(dir: Vector3, delta: float) -> void:
	var moving := Vector2(velocity.x, velocity.z).length() > 0.4
	var look := foe - global_position if foe.is_finite() else dir
	if look.length() > 0.1:
		var target_yaw := atan2(look.x, look.z) + deg_to_rad(model_yaw_offset)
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
	global_position = seat_top - Vector3.UP * (model.position.y + SitPose.BASE * _size + 0.015)


func stand_up() -> void:
	if not seated:
		return
	seated = false
	SitPose.apply(model, false)
	global_position = _seat_return
	velocity = Vector3.ZERO
	if _anim:
		_anim.play("reste")
		_current_anim = "reste"


## « alone » : lui seul s'arrête (il est tombé à l'eau), les autres continuent.
func set_controls_enabled(on: bool, alone := false) -> void:
	controls_enabled = on and not occupied()
	if not alone:
		if get_parent().get("player") == self:
			get_parent().hushed = not on
		for one in _followers():
			one.controls_enabled = on and not one.occupied()
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Les autres arrivent avec lui, à ses côtés.
func arrive(bank: Vector3, destination: Vector3, alone := false) -> void:
	_touch_down()
	var pals := [] if alone else _followers()
	for i in pals.size():
		get_parent().call_off(pals[i])
		pals[i].arrive(_beside(bank, destination, i), destination, true)
	if fishing:
		get_parent().call_off(self)
	_safe_positions.clear()
	_safe_positions.append(bank)
	global_position = bank
	velocity = Vector3.ZERO
	snap_camera()
	pivot.look_at(destination, Vector3.UP)
	pivot.rotation.x = deg_to_rad(PITCH)
	model.rotation.y = pivot.rotation.y


## Une place libre à côté de « bank », sur le même sol ; à défaut, la même.
func _beside(bank: Vector3, destination: Vector3, i: int) -> Vector3:
	var ahead := (destination - bank) * Vector3(1, 0, 1)
	var side := ahead.normalized().cross(Vector3.UP) if ahead.length() > 0.01 else Vector3.RIGHT
	var space := get_world_3d().direct_space_state
	for step: Vector3 in [side * [0.95, -0.95, 1.9][i], side * [-0.95, 1.9, -1.9][i], -ahead.normalized() * (0.9 + 0.5 * i), side * 0.5 * (i + 1)]:
		var there := bank + step
		var down := PhysicsRayQueryParameters3D.create(there + Vector3.UP * 1.2, there + Vector3.DOWN * 1.5, collision_mask)
		down.exclude = get_parent().players.map(func(one): return one.get_rid())
		var hit := space.intersect_ray(down)
		if hit and hit.position.y > (water_level_at.call(there.x, there.z) if water_level_at.is_valid() else -INF) + 0.1:
			return Vector3(there.x, hit.position.y + 0.1, there.z)
	return bank
