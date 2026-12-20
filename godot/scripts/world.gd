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
const SPAWN_POS := Vector3(-20, 0, -6)
const SHOP_POS := Vector3(-28, 0, -10)
const SHOPKEEPER_POS := Vector3(-27, 0, -10)

var player: CharacterBody3D
var _terrain_body: StaticBody3D
var fishing := false
var day_night: DayNight
var _fishing_screen: Node = null

@onready var hud: CanvasLayer = $HUD
@onready var prompt_label: Label = $HUD/Prompt
@onready var message_label: Label = $HUD/Message
@onready var pause_menu: Control = $HUD/Pause


func _ready() -> void:
	_build_terrain()
	_build_water()
	# Le moteur physique doit avoir enregistré le terrain avant les lancers de rayons.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_trees()
	await _spawn_shop()
	_spawn_fishing_spots()
	_spawn_player()
	_setup_day_night()
	pause_menu.hide()
	Music.play_game()


func _setup_day_night() -> void:
	var clock := Label.new()
	clock.name = "Clock"
	clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	clock.offset_left = -140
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
	add_child(mi)
	# Collision exacte sur le maillage du terrain (ce qui manquait à la version Ursina).
	mi.create_trimesh_collision()
	_terrain_body = mi.get_child(0) as StaticBody3D


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 1600)
	water.mesh = plane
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
	for row in Game.read_csv(TREES_CSV):
		var t: Node3D = scene.instantiate()
		parent.add_child(t)
		t.scale = Vector3.ONE * Game.WORLD_SCALE
		t.rotation_degrees.y = -float(row["rotation_z_deg"])
		var p := _csv_to_world(row)
		_place_on_ground(t, p.x, p.z, _bottom_offset(t) - 0.2)
		_add_trunk_collision(t)


func _add_trunk_collision(tree: Node3D) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.6
	cyl.height = 6.0
	shape.shape = cyl
	shape.position.y = 3.0
	body.add_child(shape)
	add_child(body)
	body.global_position = tree.global_position - Vector3(0, _bottom_offset(tree) - 0.2, 0)


## Les CSV sont en unités Blender : x3, et l'axe Y du fichier devient -Z.
func _csv_to_world(row: Dictionary) -> Vector3:
	return Vector3(float(row["x"]) * Game.WORLD_SCALE, 0.0, -float(row["y"]) * Game.WORLD_SCALE)


func _spawn_shop() -> void:
	# Hauteur du terrain sous le marchand, mesurée avant que la boutique ait des collisions.
	var terrain_h: Variant = ground_height(SHOPKEEPER_POS.x, SHOPKEEPER_POS.z)
	var shop: Node3D = (load(SHOP_SCENE) as PackedScene).instantiate()
	shop.name = "Shop"
	add_child(shop)
	shop.rotation_degrees.y = -90
	_place_on_ground(shop, SHOP_POS.x, SHOP_POS.z, _bottom_offset(shop))
	for child in shop.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).create_trimesh_collision()

	# On attend que les collisions de la boutique existent pour poser le marchand sur son plancher.
	await get_tree().physics_frame
	var keeper: Node3D = (load(SHOPKEEPER_SCENE) as PackedScene).instantiate()
	keeper.name = "Shopkeeper"
	add_child(keeper)
	keeper.scale = Vector3(1.2, 1.2 * HEIGHT_SQUASH, 1.2)
	keeper.rotation_degrees.y = -90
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
	talk.interacted.connect(func(_by): show_message("Le marchand : « Reviens avec des poissons ! » (boutique à l'étape 3)"))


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
	player.get_node("CameraPivot").look_at(Vector3(SHOP_POS.x, spawn.y + 1.6, SHOP_POS.z) , Vector3.UP)
	player.get_node("CameraPivot").rotation.x = deg_to_rad(-8)


# --- Interactions, HUD et pause ---------------------------------------------

func _process(_delta: float) -> void:
	var target := _current_interactable()
	if target and not get_tree().paused and not fishing:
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
	if fishing:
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
