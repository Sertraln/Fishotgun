class_name PhotoMode
extends CanvasLayer
## Mode photo (P) : tout le jeu se fige, même l'eau, et la caméra vole librement autour du lapin.
## On choisit un filtre et une pose ; la photo part dans le dossier Images.

const FILTERS := ["Naturel", "Heure dorée", "Carte postale", "Encre", "Vieille console", "Nuit bleue", "Rêve", "Vieux film"]
const SPEED := 5.0
## Aussi loin que la caméra peut s'éloigner du lapin, en mètres.
const LEASH := 45.0
## Place gardée autour de la caméra.
const SKIN := 0.3
## Du milieu du corps au dos : la hauteur du lapin couché.
const BACK := 0.18

## Dossier des photos ; les tests le changent.
static var folder := ""

var world: Node3D
var filter := 0
var _eye: Camera3D
var _before: Camera3D
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _paused_before := false
var _pose: PhotoPose
var _rest: Transform3D
var _model: Node3D
## Les armes visibles en arrivant : celle du dos et, à la pêche, celle qui vise.
var _guns: Array[Node3D] = []
var _load_shown := true
var _hidden: Array[CanvasLayer] = []
var _tint: ColorRect
var _ui: Control
var _filter_name: Label
var _pose_name: Label
var _flash: ColorRect
var _notes: Notes
var _look := Vector2.ZERO
var _drift := Vector3.ZERO
var _turn := 0.0
var _spin := 0.0
var _last := 0
var _busy := false


## Le jeu montre-t-il le monde, sans rien d'ouvert par-dessus ?
static func allowed(w: Node3D) -> bool:
	# Une lettre tapée dans la console n'ouvre rien.
	var typing := w.get_viewport().gui_get_focus_owner() as LineEdit
	if typing and typing.is_visible_in_tree():
		return false
	return not (w.preview or w.has_node("PhotoMode") or w.travelling or w.interior or w._casino_screen or Transition.busy or Dialogue.active or is_instance_valid(w.hud.book))


static func open(w: Node3D) -> PhotoMode:
	var made := PhotoMode.new()
	made.world = w
	w.add_child(made)
	return made


func _ready() -> void:
	name = "PhotoMode"
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last = Time.get_ticks_usec()
	_before = get_viewport().get_camera_3d()
	_mouse_before = Input.mouse_mode
	_paused_before = get_tree().paused
	get_tree().paused = true
	# L'eau, les herbes et les lucioles bougent dans les shaders : leur horloge suit celle du jeu.
	Engine.time_scale = 0.0
	for other: CanvasLayer in world.find_children("*", "CanvasLayer", true, false):
		if other != self and other.visible:
			_hidden.append(other)
			other.hide()
	_eye = Camera3D.new()
	_eye.fov = _before.fov
	_eye.far = _before.far
	_eye.near = _before.near
	world.add_child(_eye)
	_eye.global_transform = _before.global_transform.orthonormalized()
	_eye.make_current()
	var angles := _eye.rotation
	_look = Vector2(angles.y, angles.x)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_grab_rabbit()
	_build_ui()


# --- Le lapin -----------------------------------------------------------------------

func _grab_rabbit() -> void:
	var player: CharacterBody3D = world.player
	_model = player.model
	_rest = _model.transform
	_spin = 0.0
	# Lui seul continue à s'animer : ses poses passent par son squelette.
	_model.process_mode = Node.PROCESS_MODE_ALWAYS
	_pose = PhotoPose.new()
	_model.find_children("*", "Skeleton3D", true, false)[0].add_child(_pose)
	for gun: Node3D in _model.find_children("Shotgun", "Node3D", true, false) + world.get_children().filter(func(c): return c is BaitHunt).map(func(c): return c._gun):
		if gun.visible:
			_guns.append(gun)
	_load_shown = player._load.visible if is_instance_valid(player._load) else false


func _next_pose(step: int) -> void:
	_pose.pose = posmod(_pose.pose + step, PhotoPose.POSES.size())
	# L'arme flotte devant le ventre : elle gêne dès que les bras bougent.
	for gun in _guns:
		gun.visible = _pose.pose < 2
	if is_instance_valid(world.player._load):
		world.player._load.visible = _load_shown and _pose.pose == 0
	_refresh()


## Place le modèle : au sol, assis, couché ou décollé, même si le jeu s'est figé en plein saut.
func _settle(weight: float) -> void:
	var want: Dictionary = PhotoPose.POSES[_pose.pose]
	var goal := _rest
	var turn := Basis(Vector3.UP, _spin)
	if _pose.pose == 0:
		goal.basis = turn * _rest.basis
	else:
		var yaw := Basis(Vector3.UP, _rest.basis.get_euler().y)
		var tip: float = want.get("tip", 0.0)
		goal.basis = turn * yaw * Basis(Vector3.RIGHT, tip)
		var feet: float = world.player._model_base_y
		goal.origin = Vector3(0, _floor() - world.player.global_position.y + feet - want.get("under", 0.0) + want.get("lift", 0.0), 0)
		if tip:
			# Couché : le dos, à BACK de l'axe, touche le sol, et le corps reste centré.
			goal.origin.y = _floor() - world.player.global_position.y + BACK
			goal.origin += turn * yaw * Vector3(0, 0, -0.9)
	var now := _model.transform
	var spun := now.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), weight)
	_model.transform = Transform3D(Basis(spun).scaled_local(_rest.basis.get_scale()), now.origin.lerp(goal.origin, weight))


func _floor() -> float:
	var from: Vector3 = world.player.global_position + Vector3.UP * 0.6
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0, 1 | 128)
	ray.exclude = [world.player.get_rid()]
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if hit else world.player.global_position.y


# --- Boucle --------------------------------------------------------------------------

func _process(_delta: float) -> void:
	# Le temps du jeu est arrêté : on mesure le vrai.
	var now := Time.get_ticks_usec()
	var delta := minf((now - _last) / 1000000.0, 0.1)
	_last = now
	_fly(delta)
	_turn = lerpf(_turn, Input.get_axis("photo_turn_left", "photo_turn_right"), 1.0 - exp(-10.0 * delta))
	_spin += _turn * 2.6 * delta
	_pose.ease = 1.0 - exp(-11.0 * delta)
	_settle(_pose.ease)
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 3.2)
	_notes.tick(delta)


func _fly(delta: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_look -= stick * Vector2(2.4, 1.7) * delta * (_eye.fov / 60.0)
	_look.y = clampf(_look.y, -1.5, 1.5)
	_eye.rotation = Vector3(_look.y, _look.x, 0.0)
	var push := Input.get_vector("photo_left", "photo_right", "photo_forward", "photo_back")
	var way := _eye.global_basis * Vector3(push.x, 0.0, push.y) + Vector3.UP * Input.get_axis("photo_down", "photo_up")
	_drift = _drift.lerp(way * SPEED * (3.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0), 1.0 - exp(-9.0 * delta))
	var from := _eye.global_position
	var to := from + _drift * delta
	var home: Vector3 = world.player.global_position
	to = home + (to - home).limit_length(LEASH)
	# Elle glisse sur les murs et le sol au lieu de les traverser, et ne plonge pas sous l'eau.
	for i in 2:
		var step := to - from
		if step.length() < 0.0001:
			break
		var ray := PhysicsRayQueryParameters3D.create(from, to + step.normalized() * SKIN, 1 | 128)
		ray.exclude = [world.player.get_rid()]
		var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			break
		to = from + step.slide(hit.normal) + hit.normal * 0.01
	if home.y > world.water_level(to.x, to.z) - 1.0:
		to.y = maxf(to.y, world.water_level(to.x, to.z) + SKIN)
	_eye.global_position = to


func _input(event: InputEvent) -> void:
	if _busy:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_look -= event.relative * deg_to_rad(Game.mouse_sensitivity) * (_eye.fov / 60.0)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _eye.fov = maxf(12.0, _eye.fov - 3.0)
			MOUSE_BUTTON_WHEEL_DOWN: _eye.fov = minf(95.0, _eye.fov + 3.0)
			MOUSE_BUTTON_LEFT: shoot()
	elif event.is_action_pressed("photo") or event.is_action_pressed("pause"):
		close()
	elif event.is_action_pressed("photo_filter_next"):
		_next_filter(1)
	elif event.is_action_pressed("photo_filter_back"):
		_next_filter(-1)
	elif event.is_action_pressed("photo_pose_next"):
		_next_pose(1)
	elif event.is_action_pressed("photo_pose_back"):
		_next_pose(-1)
	elif event.is_action_pressed("photo_hide"):
		_ui.visible = not _ui.visible
	elif event.is_action_pressed("photo_shoot"):
		shoot()
	# Rien ne doit atteindre le jeu figé dessous.
	get_viewport().set_input_as_handled()


func _next_filter(step: int) -> void:
	filter = posmod(filter + step, FILTERS.size())
	_tint.visible = filter > 0
	_tint.material.set_shader_parameter("look", filter)
	_refresh()


# --- La photo ----------------------------------------------------------------------------

func shoot() -> void:
	if _busy:
		return
	_busy = true
	visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	visible = true
	var place := folder if folder else OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Fishotgun")
	DirAccess.make_dir_recursive_absolute(place)
	var file := place.path_join("photo_%s.png" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"))
	var err := image.save_png(file)
	_flash.color.a = 0.85
	Music.sfx("knock")
	_notes.add("Photo rangée dans tes Images, dossier Fishotgun." if err == OK else "Impossible d'enregistrer la photo.")
	_busy = false


func close() -> void:
	_busy = true
	_pose.queue_free()
	_model.transform = _rest
	_model.process_mode = Node.PROCESS_MODE_INHERIT
	for gun in _guns:
		gun.show()
	if is_instance_valid(world.player._load):
		world.player._load.visible = _load_shown
	for other in _hidden:
		other.show()
	_before.make_current()
	_eye.queue_free()
	Engine.time_scale = 1.0
	get_tree().paused = _paused_before
	Input.mouse_mode = _mouse_before
	queue_free()


## Quitter le jeu ou changer de scène depuis ici ne doit pas laisser le temps arrêté.
func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if is_instance_valid(_tint):
		_tint.get_parent().queue_free()


# --- Affichage ------------------------------------------------------------------------------

func _build_ui() -> void:
	# Le filtre passe après le rendu en gros pixels (DSScreen, calque -100) et sous les interfaces.
	var under := CanvasLayer.new()
	under.layer = -50
	world.add_child(under)
	_tint = ColorRect.new()
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.material = ShaderMaterial.new()
	_tint.material.shader = preload("res://shaders/photo.gdshader")
	_tint.hide()
	under.add_child(_tint)
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pad := Pad.showing()
	var move := "Stick G" if pad else "%s%s%s%s" % [Game.key_name("photo_forward"), Game.key_name("photo_left"), Game.key_name("photo_back"), Game.key_name("photo_right")]
	var rows := [
		[move, "Voler"], ["Stick D" if pad else "Souris", "Regarder"],
		["%s / %s" % [Game.pad_word("RT"), Game.pad_word("LT")] if pad else "Espace / Ctrl", "Monter, descendre"],
		["Flèches", "Tourner le lapin"],
	]
	if not pad:
		rows.insert(3, ["Maj", "Aller plus vite"])
		rows.insert(4, ["Molette", "Zoomer"])
	rows += [[Game.pad_word("Y") if pad else Game.key_name("photo_hide"), "Cacher l'interface"], [Game.pad_word("B") if pad else Game.key_name("photo"), "Quitter"]]
	var high := 52.0 + rows.size() * 24.0 + 14.0
	var card := Ink.scrap(_ui, 22, 20, 346, high)
	Ink.label(card, "Mode photo", 23, Ink.RUST).position = Vector2(20, 12)
	for i in rows.size():
		Ink.place(Ink.label(card, rows[i][0], 15, Ink.BLUE), 22, 50 + i * 24, 126, 22)
		Ink.label(card, rows[i][1], 15, Ink.INK).position = Vector2(156, 50 + i * 24)
	_filter_name = _chooser(Game.pad_word("LB") if pad else Game.key_name("photo_filter_back"), Game.pad_word("RB") if pad else Game.key_name("photo_filter_next"), -330.0)
	_pose_name = _chooser("↑", "↓", 30.0)
	var snap := Ink.label(_ui, "[%s]   Prendre la photo" % (Game.pad_word("A") if pad else "Clic gauche"), 21, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.tag(snap)
	snap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	snap.offset_top = -136
	snap.offset_bottom = -108
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.98, 0.92, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_notes = Notes.new()
	_ui.add_child(_notes)
	_refresh()


## Une fiche « touche — choix — touche » en bas de l'écran.
func _chooser(back: String, next: String, x: float) -> Label:
	var card := Ink.scrap(_ui, 0, 0, 300, 66)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = x
	card.offset_right = x + 300.0
	card.offset_top = -88
	card.offset_bottom = -22
	for side: Array in [[back, 12.0], [next, 252.0]]:
		Ink.place(Ink.label(card, side[0], 34 if side[0] in ["↑", "↓"] else 20, Ink.BLUE, HORIZONTAL_ALIGNMENT_CENTER), side[1], 9 if side[0] in ["↑", "↓"] else 20, 36, 26)
	var l := Ink.label(card, "", 18, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(l, 48, 9, 204, 50)
	return l


func _refresh() -> void:
	_filter_name.text = "Filtre  %d / %d\n%s" % [filter + 1, FILTERS.size(), FILTERS[filter]]
	_pose_name.text = "Pose  %d / %d\n%s" % [_pose.pose + 1, PhotoPose.POSES.size(), PhotoPose.POSES[_pose.pose].name]
