extends Node3D
## Monde principal : terrain, eau, arbres, boutique, marchand, points de pêche et joueur.
## Les positions viennent des mêmes fichiers CSV que la version Ursina ; la hauteur
## de chaque objet est calculée en lançant un rayon vers le sol.

const TERRAIN_MESH := "res://assets/models/terrain.obj"
const TREE_SCENE := "res://assets/models/Tree.glb"
const SHOP_SCENE := "res://assets/models/Shop.glb"
const SHOPKEEPER_SCENE := "res://assets/models/Shopkeeper.glb"
const PLAYER_SCENE := "res://scenes/player.tscn"
const TREES_CSV := "res://assets/data/trees.csv"
const SPOTS_CSV := "res://assets/data/pdpeche.csv"
const FISHING_SCENE := "res://scenes/fishing.tscn"

## Dans Ursina, la caméra héritait de l'étirement vertical x1,5 du joueur : tout le monde
## apparaissait écrasé d'un tiers en hauteur. On reproduit ce rendu en écrasant les hauteurs.
const HEIGHT_SQUASH := 1.0 / 1.5
## Niveau de l'eau (dessus du cube d'eau de la version Ursina, écrasé comme le reste).
const WATER_LEVEL := -0.5 * HEIGHT_SQUASH
## Positions reprises de la version Ursina (déjà converties dans le repère Godot).
const SPAWN_POS := Vector3(-28, 0, -1)
const SHOP_POS := Vector3(-28, 0, -10)
## Taille de la boutique : un peu plus petite qu'à l'origine, plus proche d'une maison d'Animal Crossing.
const SHOP_SCALE := 0.85
## Taille des sapins d'origine (x3 avant) : plus trapus, à l'échelle du lapin.
const PINE_SCALE := Vector3(1.9, 1.6, 1.9)
const SHOPKEEPER_POS := Vector3(-28, 0, -9)

var player: CharacterBody3D
var _terrain_body: StaticBody3D
var fishing := false
var day_night: DayNight
var rain: CPUParticles3D
const SHELL_COUNT := 25
## Arrêts du Fishobus : positions de la branche "bus" de la version Ursina (x inversé),
## plus un arrêt devant la boutique. Chaque arrêt est recalé sur la terre ferme la plus proche.
const BUS_STOPS := [
	{"name": "Boutique", "pos": Vector3(-20, 0, -6)},
	{"name": "Lac du sud", "pos": Vector3(20, 0, 100)},
	{"name": "Grand lac", "pos": Vector3(67, 0, 0)},
	{"name": "Forêt de l'ouest", "pos": Vector3(-120, 0, -25)},
	{"name": "Prairie du sud-ouest", "pos": Vector3(-100, 0, 50)},
]
var bus_stops: Array[BusStop] = []
const CASINO_POS := Vector3(-8, 0, -20)
const CASINO_SCENE := "res://scenes/casino.tscn"
var casino: CasinoBuilding
var _casino_screen: Node = null
var _fishing_screen: Node = null

@onready var hud: CanvasLayer = $HUD
@onready var prompt_label: Label = $HUD/Prompt
@onready var message_label: Label = $HUD/Message
var pause_menu: PauseMenu
## true : le monde sert de fond à l'écran d'accueil (pas de lapin, caméra qui tourne doucement).
var title_mode := false
var _title_camera: Camera3D
var _title_angle := 0.6
signal ready_done


func _ready() -> void:
	_build_terrain()
	_build_water()
	# Le moteur physique doit avoir enregistré le terrain avant les lancers de rayons.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_trees()
	await _spawn_shop()
	_spawn_fishing_spots()
	if title_mode:
		# Écran d'accueil : le village sert de décor, sans lapin ni interface.
		_spawn_bus_stops()
		_spawn_casino()
		_setup_day_night()
		hud.visible = false
		_title_camera = Camera3D.new()
		_title_camera.fov = 60
		add_child(_title_camera)
		_title_camera.current = true
		ready_done.emit()
		return
	_spawn_player()
	_spawn_tree_interactions()
	_spawn_bus_stops()
	_spawn_casino()
	_spawn_shells()
	_spawn_rain()
	_setup_day_night()
	pause_menu = PauseMenu.new(self)
	pause_menu.name = "Pause"
	hud.add_child(pause_menu)
	pause_menu.resume_pressed.connect(_on_resume_pressed)
	pause_menu.menu_pressed.connect(_on_menu_pressed)
	pause_menu.quit_pressed.connect(_on_quit_pressed)
	pause_menu.hide()
	Music.play_game()
	ready_done.emit()


func _setup_day_night() -> void:
	var clock := Label.new()
	clock.name = "Clock"
	clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	clock.offset_left = -320
	clock.offset_right = -20
	clock.offset_top = 16
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock.add_theme_font_size_override("font_size", 30)
	clock.add_theme_color_override("font_outline_color", Color.BLACK)
	clock.add_theme_constant_override("outline_size", 8)
	hud.add_child(clock)
	day_night = DayNight.new()
	day_night.name = "DayNight"
	day_night.sun = $Sun
	day_night.environment = $WorldEnvironment.environment
	day_night.clock_label = clock
	add_child(day_night)
	day_night.apply(Game.time_of_day)


# --- Construction du monde --------------------------------------------------

func _build_terrain() -> void:
	var mesh: Mesh = load(TERRAIN_MESH)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.scale = Vector3(Game.WORLD_SCALE, Game.WORLD_SCALE * HEIGHT_SQUASH, Game.WORLD_SCALE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("grass_tex", load("res://assets/textures/terrain/grass.png"))
	mat.set_shader_parameter("rock_tex", load("res://assets/textures/terrain/rock.png"))
	mat.set_shader_parameter("sand_tex", load("res://assets/textures/terrain/sand.png"))
	mat.set_shader_parameter("sand_height", WATER_LEVEL + 0.15)
	mi.material_override = mat
	mi.extra_cull_margin = 50.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Collision exacte sur le maillage du terrain (ce qui manquait à la version Ursina).
	mi.create_trimesh_collision()
	_terrain_body = mi.get_child(0) as StaticBody3D


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	# Assez de sommets pour que l'eau suive la courbure du monde en rouleau.
	plane.size = Vector2(700, 700)
	plane.subdivide_width = 140
	plane.subdivide_depth = 140
	water.mesh = plane
	water.extra_cull_margin = 50.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	water.material_override = mat
	water.position.y = WATER_LEVEL
	add_child(water)


## Hauteur du sol sous (x, z), ou null si rien n'est touché.
func ground_height(x: float, z: float, from_y := 400.0) -> Variant:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -100, z))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else null


func _place_on_ground(node: Node3D, x: float, z: float, offset := 0.0) -> void:
	var h: Variant = ground_height(x, z)
	node.global_position = Vector3(x, (h if h != null else 0.0) + offset, z)


## Décalage pour poser le bas d'un modèle sur le sol, quelle que soit son origine.
func _bottom_offset(node: Node3D) -> float:
	var lowest := INF
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var box: AABB = (node.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		lowest = minf(lowest, box.position.y)
	return 0.0 if lowest == INF else -lowest * node.scale.y


func _spawn_trees() -> void:
	var scene: PackedScene = load(TREE_SCENE)
	var parent := Node3D.new()
	parent.name = "Trees"
	add_child(parent)
	var i := 0
	for row in Game.read_csv(TREES_CSV):
		var p := _csv_to_world(row)
		var t: Node3D
		# Deux arbres sur trois deviennent des arbres ronds façon Animal Crossing,
		# les sapins d'origine restent pour la variété (et l'hiver plus tard).
		if i % 3 != 0:
			t = RoundTree.new()
			parent.add_child(t)
			t.rotation_degrees.y = -float(row["rotation_z_deg"])
			_place_on_ground(t, p.x, p.z, -0.1)
			t.add_to_group("shakable_tree")
		else:
			t = scene.instantiate()
			parent.add_child(t)
			t.scale = PINE_SCALE
			t.rotation_degrees.y = -float(row["rotation_z_deg"])
			_place_on_ground(t, p.x, p.z, _bottom_offset(t) - 0.2)
			Toon.apply(t)
		i += 1
		_add_trunk_collision(t)
		var blob := Toon.blob_shadow(3.0)
		blob.top_level = true
		t.add_child(blob)
		var h: Variant = ground_height(p.x, p.z)
		blob.global_position = Vector3(p.x, (h if h != null else 0.0) + 0.04, p.z)


func _add_trunk_collision(tree: Node3D) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = 6.0
	shape.shape = cyl
	shape.position.y = 3.0
	body.add_child(shape)
	add_child(body)
	body.global_position = tree.global_position - Vector3(0, maxf(_bottom_offset(tree) - 0.2, 0.0), 0)


## Les CSV sont en unités Blender : x3, et l'axe Y du fichier devient -Z.
func _csv_to_world(row: Dictionary) -> Vector3:
	return Vector3(float(row["x"]) * Game.WORLD_SCALE, 0.0, -float(row["y"]) * Game.WORLD_SCALE)


func _spawn_shop() -> void:
	# Hauteur du terrain sous le marchand, mesurée avant que la boutique ait des collisions.
	var terrain_h: Variant = ground_height(SHOPKEEPER_POS.x, SHOPKEEPER_POS.z)
	var shop: Node3D = (load(SHOP_SCENE) as PackedScene).instantiate()
	shop.name = "Shop"
	add_child(shop)
	# Façade tournée vers le sud (+Z), face à la caméra fixe qui regarde vers le nord.
	shop.rotation_degrees.y = 180
	shop.scale = Vector3.ONE * SHOP_SCALE
	_place_on_ground(shop, SHOP_POS.x, SHOP_POS.z, _bottom_offset(shop))
	for child in shop.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).create_trimesh_collision()
	Toon.apply(shop)

	# On attend que les collisions de la boutique existent pour poser le marchand sur son plancher.
	await get_tree().physics_frame
	var keeper: Node3D = (load(SHOPKEEPER_SCENE) as PackedScene).instantiate()
	keeper.name = "Shopkeeper"
	add_child(keeper)
	keeper.scale = Vector3(1.0, 1.0 * HEIGHT_SQUASH, 1.0)
	keeper.rotation_degrees.y = 180
	Toon.apply(keeper)
	var floor_h: Variant = ground_height(SHOPKEEPER_POS.x, SHOPKEEPER_POS.z, (terrain_h if terrain_h != null else 0.0) + 2.0)
	keeper.global_position = Vector3(SHOPKEEPER_POS.x, (floor_h if floor_h != null else 0.0), SHOPKEEPER_POS.z)
	var anims := keeper.find_children("*", "AnimationPlayer", true, false)
	if anims.size() > 0:
		var ap := anims[0] as AnimationPlayer
		if ap.has_animation("reste"):
			ap.get_animation("reste").loop_mode = Animation.LOOP_LINEAR
			ap.play("reste")

	var talk := Interactable.new()
	talk.name = "ShopkeeperTalk"
	talk.prompt = "Appuyez sur E pour parler au marchand"
	talk.radius = 4.0
	add_child(talk)
	talk.global_position = keeper.global_position + Vector3(0, 1, 0)
	talk.interacted.connect(func(_by): _talk_to_shopkeeper())


func _spawn_fishing_spots() -> void:
	var parent := Node3D.new()
	parent.name = "FishingSpots"
	add_child(parent)
	for row in Game.read_csv(SPOTS_CSV):
		var spot := FishingSpot.new()
		parent.add_child(spot)
		var p := _csv_to_world(row)
		# Certains points du CSV sont à plus de 20 m de la rive (d'où la portée de 35 m
		# dans la version Ursina). On rapproche chaque point de la rive la plus proche.
		var shore: Variant = _nearest_shore(p, 30.0)
		if shore != null:
			var to_water: Vector3 = (p - shore)
			to_water.y = 0.0
			p = shore + to_water.normalized() * minf(3.0, to_water.length())
		spot.global_position = Vector3(p.x, WATER_LEVEL + 0.05, p.z)
		spot.interacted.connect(func(_by): start_fishing())


## Point de terre ferme le plus proche (balayage en étoile), ou null.
func _nearest_shore(center: Vector3, max_dist: float) -> Variant:
	var best: Variant = null
	var best_d := INF
	for i in 48:
		var a := TAU * i / 48.0
		var d := 0.5
		while d <= max_dist and d < best_d:
			var x := center.x + cos(a) * d
			var z := center.z + sin(a) * d
			var h: Variant = ground_height(x, z)
			if h != null and h > WATER_LEVEL + 0.1:
				best = Vector3(x, 0.0, z)
				best_d = d
				break
			d += 0.5
	return best


func _spawn_player() -> void:
	player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	add_child(player)
	var h: Variant = ground_height(SPAWN_POS.x, SPAWN_POS.z)
	var spawn := Vector3(SPAWN_POS.x, (h if h != null else 0.0) + 0.5, SPAWN_POS.z)
	player.global_position = spawn
	player.spawn_point = spawn
	player.water_level = WATER_LEVEL
	player.fell_in_water.connect(_on_player_fell_in_water)
	# La caméra regarde vers la boutique au départ.
	# Caméra tournée vers le nord, comme dans Animal Crossing : le haut de l'écran = le haut de la carte.
	player.camera_yaw = 0.0
	player.get_node("CameraPivot").rotation_degrees = Vector3(player.fixed_pitch, player.camera_yaw, 0)


# --- Interactions, HUD et pause ---------------------------------------------

func _process(delta: float) -> void:
	if title_mode:
		if _title_camera:
			# Lent travelling autour de la boutique, comme l'écran titre d'Animal Crossing.
			_title_angle += delta * 0.04
			var center := Vector3(SHOP_POS.x + 6, 0, SHOP_POS.z + 4)
			_title_camera.global_position = center + Vector3(sin(_title_angle) * 24.0, 7.0, cos(_title_angle) * 24.0)
			_title_camera.look_at(center + Vector3(0, 2.5, 0), Vector3.UP)
		return
	_update_weather()
	var target := _current_interactable()
	if target and not get_tree().paused and not fishing and not Dialogue.active:
		prompt_label.text = target.prompt
		prompt_label.show()
	else:
		prompt_label.hide()


func _current_interactable() -> Interactable:
	if player == null:
		return null
	var best: Interactable = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("interactable"):
		var it := node as Interactable
		if it.player_inside():
			var d := it.global_position.distance_to(player.global_position)
			if d < best_d:
				best = it
				best_d = d
	return best


func _unhandled_input(event: InputEvent) -> void:
	if title_mode or player == null or pause_menu == null:
		return
	if fishing or Dialogue.active:
		return
	if event.is_action_pressed("skip_hour"):
		Game.time_of_day = fmod(Game.time_of_day + 1.0, 24.0)
		return
	if event.is_action_pressed("pause"):
		_set_paused(not get_tree().paused)
	elif event.is_action_pressed("interact") and not get_tree().paused:
		var target := _current_interactable()
		if target:
			target.interact(player)


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	pause_menu.visible = on
	if on:
		pause_menu.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func show_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	message_label.show()
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(message_label, "modulate:a", 0.0, 0.5)


func _on_player_fell_in_water() -> void:
	player.set_controls_enabled(false)
	await Transition.play(func(): player.return_to_safe_ground())
	player.set_controls_enabled(true)


# --- Personnages et petites activités ----------------------------------------

func _talk_to_shopkeeper() -> void:
	var lines := PackedStringArray(["Bienvenue à la boutique !"])
	var total := 0
	for n in Game.inventory:
		total += n
	if total > 0:
		lines.append("Oh, tu as déjà %d poisson%s ! Je pourrai bientôt te les acheter." % [total, "s" if total > 1 else ""])
	else:
		lines.append("Va donc pêcher un peu, les ombres dans l'eau ne trompent pas.")
	if Game.shells > 0:
		lines.append("Et ces %d coquillage%s, garde-les bien !" % [Game.shells, "s" if Game.shells > 1 else ""])
	lines.append("La boutique ouvre très bientôt. Repasse me voir !")
	await _dialogue("Le marchand", lines, 0.8)


## Bloque le lapin pendant un dialogue.
func _dialogue(speaker: String, lines: PackedStringArray, pitch := 1.0) -> void:
	player.set_controls_enabled(false)
	await Dialogue.say(speaker, lines, pitch)
	player.set_controls_enabled(true)


func _shake_tree(tree: RoundTree) -> void:
	tree.shake()
	var key := tree.get_instance_id()
	if Game.shaken_today.has(key):
		return
	Game.shaken_today[key] = true
	if randf() < 0.35:
		var found := randi_range(2, 6) * 10
		Game.scales += found
		show_message("Des écailles tombent de l'arbre : +%d !" % found)


func _spawn_tree_interactions() -> void:
	for tree in get_tree().get_nodes_in_group("shakable_tree"):
		var it := Interactable.new()
		it.prompt = "Appuyez sur E pour secouer l'arbre"
		it.radius = 2.6
		add_child(it)
		it.global_position = (tree as Node3D).global_position + Vector3.UP
		it.interacted.connect(func(_by): _shake_tree(tree))


## Coquillages et étoiles de mer posés sur le sable, au bord de l'eau.
func _spawn_shells() -> void:
	var parent := Node3D.new()
	parent.name = "Shells"
	add_child(parent)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42 + Game.day
	var placed := 0
	var tries := 0
	while placed < SHELL_COUNT and tries < 4000:
		tries += 1
		var x := rng.randf_range(-150.0, 150.0)
		var z := rng.randf_range(-150.0, 150.0)
		var h: Variant = ground_height(x, z, 60.0)
		if h == null or h < WATER_LEVEL + 0.02 or h > WATER_LEVEL + 0.15:
			continue
		var shell := Shell.new()
		parent.add_child(shell)
		shell.global_position = Vector3(x, h + 0.05, z)
		shell.picked.connect(_on_shell_picked)
		placed += 1


func _on_shell_picked(kind: String) -> void:
	Game.shells += 1
	show_message("Tu ramasses %s ! (%d en tout)" % [kind, Game.shells])


func _spawn_rain() -> void:
	rain = CPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 900
	rain.lifetime = 1.2
	rain.preprocess = 1.2
	rain.local_coords = false
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 0.5, 18)
	rain.direction = Vector3(0.1, -1, 0)
	rain.spread = 2.0
	rain.initial_velocity_min = 16.0
	rain.initial_velocity_max = 20.0
	rain.gravity = Vector3(0, -10, 0)
	var drop := QuadMesh.new()
	drop.size = Vector2(0.03, 0.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.85, 1.0, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = mat
	rain.mesh = drop
	add_child(rain)


func _update_weather() -> void:
	if rain == null or player == null:
		return
	rain.emitting = Game.weather == "pluie"
	rain.global_position = player.global_position + Vector3(0, 12, 0)


# --- Fishobus ----------------------------------------------------------------

func _spawn_bus_stops() -> void:
	var parent := Node3D.new()
	parent.name = "BusStops"
	add_child(parent)
	for info in BUS_STOPS:
		var p: Vector3 = _nearest_land(info.pos)
		var stop := BusStop.new()
		stop.stop_name = info.name
		parent.add_child(stop)
		stop.global_position = p
		stop.interacted.connect(func(_by): _take_bus(stop))
		bus_stops.append(stop)


## Point de terre ferme le plus proche (cherche en cercles de plus en plus grands).
func _nearest_land(p: Vector3) -> Vector3:
	for r in [0.0, 3.0, 6.0, 10.0, 15.0, 20.0, 30.0, 40.0]:
		var steps: int = 1 if r == 0.0 else 24
		for i in steps:
			var a := TAU * i / steps
			var q: Vector3 = p + Vector3(cos(a), 0, sin(a)) * r
			var h: Variant = ground_height(q.x, q.z, 60.0)
			if h != null and h > WATER_LEVEL + 0.3:
				return Vector3(q.x, h, q.z)
	return p


func _take_bus(from: BusStop) -> void:
	var others: Array[BusStop] = []
	var names := PackedStringArray()
	for s in bus_stops:
		if s != from:
			others.append(s)
			names.append(s.stop_name)
	names.append("Rester ici")
	player.set_controls_enabled(false)
	var pick := await Dialogue.ask("Fishobus", "Tchou tchou ! Où veux-tu aller ?", names, 1.25)
	if pick < 0 or pick >= others.size():
		player.set_controls_enabled(true)
		return
	var dest := others[pick]
	await Transition.play(func():
		player.global_position = dest.arrival_point()
		player.velocity = Vector3.ZERO
		player.snap_camera())
	player.set_controls_enabled(true)
	show_message("Arrivée : %s" % dest.stop_name)


# --- Casino ------------------------------------------------------------------

func _spawn_casino() -> void:
	casino = CasinoBuilding.new()
	casino.name = "Casino"
	add_child(casino)
	casino.global_position = _nearest_land(CASINO_POS)
	casino.interacted.connect(func(_by): _enter_casino())


func _enter_casino() -> void:
	if fishing or Transition.busy:
		return
	fishing = true  # même blocage des contrôles que pendant la pêche
	player.set_controls_enabled(false)
	await Transition.play(func():
		_casino_screen = (load(CASINO_SCENE) as PackedScene).instantiate()
		_casino_screen.closed.connect(_leave_casino)
		add_child(_casino_screen)
		hud.visible = false
		Music.play_casino())


func _leave_casino() -> void:
	await Transition.play(func():
		_casino_screen.queue_free()
		_casino_screen = null
		hud.visible = true
		Music.resume_game()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	fishing = false
	player.set_controls_enabled(true)


# --- Pêche -------------------------------------------------------------------

func start_fishing() -> void:
	if fishing or Transition.busy:
		return
	fishing = true
	player.set_controls_enabled(false)
	await Transition.play(func():
		_fishing_screen = (load(FISHING_SCENE) as PackedScene).instantiate()
		_fishing_screen.finished.connect(_on_fishing_finished)
		add_child(_fishing_screen)
		hud.visible = false)


func _on_fishing_finished(caught_index: int) -> void:
	await Transition.play(func():
		_fishing_screen.queue_free()
		_fishing_screen = null
		hud.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	fishing = false
	player.set_controls_enabled(true)
	if caught_index >= 0:
		show_message("%s ajouté à ton Fishodex !" % FishDB.get_fish(caught_index).name)


func _on_resume_pressed() -> void:
	_set_paused(false)


func _on_menu_pressed() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
