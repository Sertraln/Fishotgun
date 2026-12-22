extends Node3D
## Monde principal : terrain, eau, arbres, boutique, marchand, points de pêche et joueur.
## Les arbres utilisent les coordonnées Blender. Les flotteurs et les berges sont
## précalculés en coordonnées monde dans pdpeche.csv.

const TERRAIN_MESH := "res://assets/models/terrain.obj"
const SHOP_SCENE := "res://assets/models/Shop.glb"
const SHOPKEEPER_SCENE := "res://assets/models/Shopkeeper_rounded.glb"
const PLAYER_SCENE := "res://scenes/player.tscn"
const TREES_CSV := "res://assets/data/trees.csv"
## Sapins ajoutés (bosquets et bords de chemin), en coordonnées monde : tools/bake_paths.gd.
const GROVES_CSV := "res://assets/data/groves.csv"
const SPOTS_CSV := "res://assets/data/pdpeche.csv"
const FISHING_SCENE := "res://scenes/fishing.tscn"

## Facteur de relief historique réservé au terrain et au niveau de l'eau.
const HEIGHT_SQUASH := 1.0 / 1.5
## Niveau de l'eau (dessus du cube d'eau de la version Ursina, écrasé comme le reste).
const WATER_LEVEL := -0.5 * HEIGHT_SQUASH
## Positions reprises de la version Ursina (déjà converties dans le repère Godot).
const SPAWN_POS := Vector3(-28, 0, -2)
const SHOP_SCALE := 0.94
const SHOP_POS := Vector3(-28, 0, -10)
const SHOPKEEPER_POS := Vector3(-28, 0, -9)

var day_night: DayNight
var rain: CPUParticles3D
var travelling := false
var swarm: Node3D
var interior: Node3D
var _outside := Vector3.ZERO
var _casino_screen: Node
var village_pause: PauseMenu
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
const CASINO_POS := Vector3(-12, 0, -23)
const CASINO_SCENE := "res://scenes/casino.tscn"
var casino: CasinoBuilding

var spots: Array[FishingSpot] = []
var player: CharacterBody3D
var _terrain_body: StaticBody3D
var fishing := false
var preview := false
signal built
var _fishing_screen: Node = null

@onready var hud: CanvasLayer = $HUD
@onready var prompt_label: Label = $HUD/Prompt


func _ready() -> void:
	_build_terrain()
	_build_water()
	# Le moteur physique doit avoir enregistré le terrain avant les lancers de rayons.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_trees()
	_spawn_groves()
	await _spawn_shop()
	_spawn_fishing_spots()
	_spawn_bus_stops()
	_spawn_casino()
	preload("res://scripts/undergrowth.gd").new().plant(self)
	preload("res://scripts/decor.gd").new().plant(self)
	preload("res://scripts/fireflies.gd").new().plant(self)
	preload("res://scripts/curios.gd").new().plant(self)
	preload("res://scripts/fences.gd").new().plant(self)
	_setup_day_night()
	_spawn_player()
	Toon.apply($Shop)
	Toon.apply($Shopkeeper)
	Toon.keep_textures($Shopkeeper)
	day_night.set_process(not preview)
	_follow_curve(self)
	if preview:
		hud.hide()
		$BusStops.hide()
		$FishingSpots.hide()
		player.set_controls_enabled(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		built.emit()
		return
	enter_game()


## Textes et sprites 3D : suivent la courbure du monde (voir CurveFollow).
func _follow_curve(root: Node) -> void:
	for n in root.find_children("*", "Label3D", true, false) + root.find_children("*", "Sprite3D", true, false):
		CurveFollow.attach(n as Node3D)


func enter_game() -> void:
	preview = false
	if not has_node("CheatConsole"):
		var console := preload("res://scripts/cheat_console.gd").new(self)
		console.name = "CheatConsole"
		add_child(console)
	$BusStops.show()
	$FishingSpots.show()
	day_night.set_process(true)
	_spawn_tree_interactions()
	_spawn_shells()
	Game.new_day_started.connect(_respawn_shells)
	_spawn_rain()
	village_pause = PauseMenu.new(self)
	hud.add_child(village_pause)
	village_pause.hide()
	village_pause.resume_pressed.connect(_on_resume_pressed)
	village_pause.menu_pressed.connect(_on_menu_pressed)
	village_pause.quit_pressed.connect(_on_quit_pressed)
	village_pause.ending_pressed.connect(play_ending)
	player.set_controls_enabled(true)
	hud.show()
	hud.setup()
	Music.play_game()
	if Game.pending_index() >= 0:
		hud.present_catch()


# --- Construction du monde --------------------------------------------------

func _build_terrain() -> void:
	var mesh: Mesh = load(TERRAIN_MESH)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.scale = Vector3(Game.WORLD_SCALE, Game.WORLD_SCALE * HEIGHT_SQUASH, Game.WORLD_SCALE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("sand_tex", load("res://assets/textures/terrain/sand.png"))
	mat.set_shader_parameter("sand_height", WATER_LEVEL + 0.30)
	mat.set_shader_parameter("water_level", WATER_LEVEL)
	mat.set_shader_parameter("shore_map", Trails.SHORE)
	mat.set_shader_parameter("paving_mosaic", Trails.PAVING_MOSAIC)
	mat.set_shader_parameter("paved", PackedVector4Array(Trails.PAVED))
	mat.set_shader_parameter("stones", Trails.STONES)
	mat.set_shader_parameter("stone_cells", Trails.STONE_CELLS)
	mat.set_shader_parameter("path_mask", Trails.MASK)
	mat.set_shader_parameter("path_span", Trails.SPAN)
	mat.set_shader_parameter("grass_mosaic", Trails.GRASS_MOSAIC)
	mat.set_shader_parameter("dirt_mosaic", Trails.DIRT_MOSAIC)
	mi.material_override = mat
	add_child(mi)
	# Collision exacte sur le maillage du terrain (ce qui manquait à la version Ursina).
	# Appliquer l'échelle aux sommets, pour garder un corps physique sans déformation.
	_terrain_body = StaticBody3D.new()
	add_child(_terrain_body)
	var faces := mesh.get_faces()
	for i in faces.size():
		faces[i] *= mi.scale
	var collider := ConcavePolygonShape3D.new()
	collider.backface_collision = true
	collider.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = collider
	_terrain_body.add_child(shape)
	mi.extra_cull_margin = 60.0
	_terrain_body.set_collision_layer_value(8,true)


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
	mat.set_shader_parameter("shore_map", Trails.SHORE)
	mat.set_shader_parameter("tide_map", Trails.TIDE)
	mat.set_shader_parameter("shore_span", Trails.SPAN)
	mat.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	water.material_override = mat
	water.position.y = WATER_LEVEL
	add_child(water)


## Hauteur du sol sous (x, z), ou null si rien n'est touché.
func ground_height(x: float, z: float, from_y := 400.0, include_props := false) -> Variant:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -100, z))
	q.collision_mask = 1 if include_props else 128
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
	var parent := Node3D.new()
	parent.name = "Trees"
	add_child(parent)
	for row in Game.read_csv(TREES_CSV):
		var p := _csv_to_world(row)
		var h: Variant = ground_height(p.x,p.z)
		if h == null or h < WATER_LEVEL or p.distance_to(SHOP_POS) < 6.0 or p.distance_to(CASINO_POS) < 8.0:
			continue
		if absf(p.x-CASINO_POS.x)<4. and p.z>CASINO_POS.z and p.z<CASINO_POS.z+12.:
			continue
		# Orientation et taille légèrement différentes d'un sapin à l'autre.
		var n := parent.get_child_count()
		_plant_pine(parent, Vector3(p.x, h, p.z), n * 2.4, 0.9 + 0.2 * fmod(n * 0.618, 1.0))


## Bosquets et sapins de bord de chemin, à part des arbres de l'équipe :
## la scène de fin choisit l'arbre de l'accident parmi ceux du noeud « Trees ».
func _spawn_groves() -> void:
	var parent := Node3D.new()
	parent.name = "Groves"
	add_child(parent)
	for row in Game.read_csv(GROVES_CSV):
		var x := float(row["x"])
		var z := float(row["z"])
		var h: Variant = ground_height(x, z)
		if h != null:
			_plant_pine(parent, Vector3(x, h, z), parent.get_child_count() * 2.4, float(row["size"]))


func _plant_pine(parent: Node3D, at: Vector3, yaw: float, size: float) -> void:
	var t := PineTree.new()
	t.position = at - Vector3(0, 0.06, 0)
	t.rotation.y = yaw
	t.scale = Vector3.ONE * size
	parent.add_child(t)
	t.add_to_group("shakable_tree")
	_add_trunk_collision(t)
	var shadow := Toon.blob_shadow(3.0)
	shadow.position.y = 0.14
	t.add_child(shadow)


func _add_trunk_collision(tree: Node3D) -> void:
	var body := StaticBody3D.new()
	# Couche 5, vue par le lapin mais pas par le bras de la caméra : sinon chaque tronc la fait sauter.
	body.collision_layer = 1 << 4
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
	shop.rotation_degrees.y = 180
	shop.scale = Vector3.ONE*SHOP_SCALE
	_place_on_ground(shop, SHOP_POS.x, SHOP_POS.z, _bottom_offset(shop))
	for child in shop.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).create_trimesh_collision()

	# On attend que les collisions de la boutique existent pour poser le marchand sur son plancher.
	await get_tree().physics_frame
	var keeper: Node3D = (load(SHOPKEEPER_SCENE) as PackedScene).instantiate()
	keeper.name = "Shopkeeper"
	add_child(keeper)
	keeper.scale = Vector3.ONE * 0.96
	keeper.rotation_degrees.y = 180
	var floor_h: Variant = ground_height(SHOPKEEPER_POS.x, SHOPKEEPER_POS.z, (terrain_h if terrain_h != null else 0.0) + 2.0,true)
	keeper.global_position = Vector3(SHOPKEEPER_POS.x, (floor_h if floor_h != null else 0.0) + 0.04, SHOPKEEPER_POS.z)
	var anims := keeper.find_children("*", "AnimationPlayer", true, false)
	if anims.size() > 0:
		var ap := anims[0] as AnimationPlayer
		if ap.has_animation("reste"):
			ap.get_animation("reste").loop_mode = Animation.LOOP_LINEAR
			ap.play("reste")

	var talk := Interactable.new()
	talk.name = "ShopkeeperTalk"
	talk.prompt = "[E]   Vendre et améliorer le fusil"
	talk.radius = 4.5
	add_child(talk)
	talk.global_position = keeper.global_position + Vector3(0, 1, 0)
	talk.interacted.connect(func(_by): hud.talk())
	_shop_gift_zone(keeper.global_position)


## Première entrée dans la boutique : le marchand offre des cartouches, une seule fois.
const SHOP_GIFT := 20

func _shop_gift_zone(at: Vector3) -> void:
	if Game.shop_gift:
		return
	var zone := Area3D.new()
	zone.name = "ShopGift"
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 3.2
	shape.shape = sphere
	zone.add_child(shape)
	add_child(zone)
	zone.global_position = at + Vector3(0, 1, 0)
	zone.body_entered.connect(func(body: Node3D):
		if body != player or Game.shop_gift:
			return
		Game.shop_gift = true
		Game.ammo += SHOP_GIFT
		Game.changed.emit()
		Game.save()
		Music.sfx("coins")
		hud.toast("Première visite : le marchand t'offre %d cartouches !" % SHOP_GIFT)
		zone.queue_free())


func _spawn_fishing_spots() -> void:
	var parent := Node3D.new()
	parent.name = "FishingSpots"
	add_child(parent)
	for row in Game.read_csv(SPOTS_CSV):
		var spot := FishingSpot.new()
		spot.lake = int(row.lake)
		spot.zone = FishDB.LAKES[spot.lake][1]
		var x := float(row.bank_x)
		var z := float(row.bank_z)
		var height: Variant = ground_height(x,z)
		spot.bank = Vector3(x, float(height) + 0.35 if height != null else 0.4, z)
		parent.add_child(spot)
		spot.global_position = Vector3(float(row.x), WATER_LEVEL + 0.013, float(row.z))
		spot.populate(self)
		spot.interacted.connect(func(_by): start_fishing(spot))
		spots.append(spot)


func _spawn_player() -> void:
	player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	add_child(player)
	var h: Variant = ground_height(SPAWN_POS.x, SPAWN_POS.z)
	var spawn := Vector3(SPAWN_POS.x, (h if h != null else 0.0) + 0.5, SPAWN_POS.z)
	player.global_position = spawn
	player.spawn_point = spawn
	player.water_level = WATER_LEVEL
	player.fell_in_water.connect(_on_player_fell_in_water)
	player.snap_camera()
	player.set_view(Vector3(player.fixed_pitch,0,0))


# --- Interactions, HUD et pause ---------------------------------------------

func _process(_delta: float) -> void:
	if player:
		RenderingServer.global_shader_parameter_set("player_focus", Vector3(0, -1000, 0) if preview else player.global_position + Vector3(0, 0.8, 0))
	if preview or travelling or interior:
		return
	_update_weather()
	var target := _current_interactable()
	if target and not get_tree().paused and not fishing:
		var copy: String = "[E]   Se lever" if player.seated else target.prompt
		Ink.button_prompt(prompt_label, copy)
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
	if preview or fishing or travelling or Transition.busy or not player or Dialogue.active or interior:
		return
	if event.is_action_pressed("skip_hour"):
		if Game.use_real_clock:
			hud.toast("L’heure suit celle de ton ordinateur.")
			return
		Game.time_of_day = fmod(Game.time_of_day+1.0,24.0)
		if Game.time_of_day < 1:
			Game.start_new_day()
		day_night.apply(Game.time_of_day)
		Game.save()
		return
	if swarm and event.is_action_pressed("interact"):
		hud.toast("Sème d’abord les abeilles !")
		return
	if event.is_action_pressed("interact") and not get_tree().paused:
		var target := _current_interactable()
		if target:
			target.interact(player)


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	hud.set_overlay_visible(not on)
	village_pause.visible = on
	if on:
		village_pause.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _on_player_fell_in_water() -> void:
	Music.sfx("splash")
	player.set_controls_enabled(false)
	await Transition.play(func(): player.return_to_safe_ground())
	player.set_controls_enabled(true)


# --- Pêche -------------------------------------------------------------------

func start_fishing(spot: FishingSpot) -> void:
	if fishing or Transition.busy:
		return
	if Game.ammo + Game.specials == 0:
		hud.toast("Plus de cartouches ! Passe à la boutique.")
		return
	fishing = true
	player.set_controls_enabled(false)
	await Transition.play(func():
		_fishing_screen = (load(FISHING_SCENE) as PackedScene).instantiate()
		_fishing_screen.lake = spot.lake
		_fishing_screen.zone = spot.zone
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
		hud.present_catch()


func _on_resume_pressed() -> void:
	_set_paused(false)


func _on_menu_pressed() -> void:
	Game.save()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


## Scène de fin avec crédits, lancée depuis le menu pause.
func play_ending() -> void:
	if travelling or Transition.busy:
		return
	Game.ending_seen = true
	Game.save()
	travelling = true
	get_tree().paused = false
	village_pause.hide()
	hud.hide()
	player.set_controls_enabled(false)
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var ending := preload("res://scripts/ending.gd").new()
	await Transition.play(func():
		add_child(ending)
		ending.play(self))
	await ending.finished
	await Transition.play(func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))


func _on_quit_pressed() -> void:
	Game.save()
	Music.quit_game()


func _setup_day_night() -> void:
	var clock := Label.new()
	clock.name = "Clock"
	clock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	clock.offset_left = 28
	clock.offset_right = 320
	clock.offset_top = -62
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	clock.add_theme_font_size_override("font_size", 21)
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


func _shake_tree(tree: PineTree) -> void:
	tree.shake()
	Music.sfx("leaves")
	var key := str(tree.global_position.snapped(Vector3.ONE*0.1))
	if Game.shaken_today.has(key):
		hud.toast("Cet arbre a déjà donné aujourd’hui.")
		return
	Game.shaken_today[key] = true
	Game.save()
	if randf() < 0.18:
		swarm = preload("res://scripts/orchard.gd").new()
		add_child(swarm)
		swarm.chase(self,tree.global_position)
	else:
		var drops := preload("res://scripts/orchard.gd").new()
		add_child(drops)
		drops.scatter(self,tree.global_position)


func _respawn_shells() -> void:
	var old := get_node_or_null("Shells")
	if old:
		remove_child(old)
		old.queue_free()
	_spawn_shells()


func _spawn_tree_interactions() -> void:
	for tree in $Trees.get_children() + $Groves.get_children():
		var it := Interactable.new()
		it.prompt = "[E]   Secouer le sapin"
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
		if h == null or h < WATER_LEVEL + 0.02 or h > WATER_LEVEL + 0.38:
			continue
		var wet := false
		for dir in [Vector2(3,0),Vector2(-3,0),Vector2(0,3),Vector2(0,-3)]:
			var bank_h: Variant = ground_height(x+dir.x,z+dir.y)
			if bank_h == null or bank_h < WATER_LEVEL:
				wet = true
				break
		if not wet:
			continue
		var key := str(placed)
		placed += 1
		if Game.picked_today.has(key):
			continue
		var shell := Shell.new()
		parent.add_child(shell)
		shell.global_position = Vector3(x, h + 0.05, z)
		shell.picked.connect(_on_shell_picked.bind(key))


func _on_shell_picked(kind: String, key: String) -> void:
	Game.shells += 1
	Game.picked_today[key] = true
	Game.save()
	Music.sfx("coins")
	hud.toast("Tu ramasses %s ! (%d en tout)" % [kind, Game.shells])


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
	rain.emitting = Game.is_raining()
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
			var arrival: Variant = ground_height(q.x,q.z+2.0,60.0)
			if h != null and h > WATER_LEVEL + 0.3 and arrival != null and arrival > WATER_LEVEL + 0.3 and absf(h-arrival) < 0.35:
				return Vector3(q.x, h, q.z)
	return p


func _take_bus(stop: BusStop) -> void:
	if travelling or Transition.busy:
		return
	travelling = true
	player.set_controls_enabled(false)
	player.velocity = Vector3.ZERO
	hud.hide()
	var bus := preload("res://scripts/fishobus.gd").new()
	add_child(bus)
	await bus.trip(self,stop)
	bus.queue_free()
	hud.show()
	player.set_controls_enabled(true)
	travelling = false


func _spawn_casino() -> void:
	casino = CasinoBuilding.new()
	casino.name = "Casino"
	add_child(casino)
	casino.global_position = _nearest_land(CASINO_POS)
	$Terrain.material_override.set_shader_parameter("marquee",Vector2(casino.position.x,casino.position.z))
	casino.interacted.connect(func(_by): _enter_casino())


func _enter_casino() -> void:
	if fishing or Transition.busy or interior:
		return
	_outside = player.global_position
	player.set_controls_enabled(false)
	hud.hide()
	await Transition.play(func():
		interior = preload("res://scripts/casino/lounge.gd").new()
		add_child(interior)
		interior.open(self)
		Music.play_casino())
	# Sans une écaille en poche, on ne fait que passer la porte : retour dehors aussitôt.
	if Game.scales <= 0:
		await get_tree().create_timer(0.8).timeout
		_thrown_out()
		return
	player.set_controls_enabled(true)


const CASINO_GAMES := ["res://scenes/casino.tscn", "res://scripts/casino/roulette.gd", "res://scripts/casino/race.gd"]

func _play_slots(kind := 0) -> void:
	if _casino_screen or Transition.busy:
		return
	fishing = true
	player.set_controls_enabled(false)
	var path: String = CASINO_GAMES[clampi(kind, 0, CASINO_GAMES.size() - 1)]
	_casino_screen = (load(path) as PackedScene).instantiate() if path.ends_with(".tscn") else (load(path) as GDScript).new()
	add_child(_casino_screen)
	_casino_screen.closed.connect(func():
		_casino_screen.queue_free()
		_casino_screen = null
		fishing = false
		player.set_controls_enabled(true))
	_casino_screen.broke.connect(_thrown_out)


var _throw: Array = []

func _throw_step(t: float) -> void:
	var ground_path: Vector3 = (_throw[0] as Vector3).lerp(_throw[1], t)
	player.global_position = ground_path + Vector3.UP * (sin(t * PI) * 2.6)
	player.model.rotation.x = -t * TAU * 1.25
	# La caméra suit au sol, sans l'arc du vol.
	player.pivot.global_position = ground_path + player._pivot_offset


## Plus une écaille : le videur jette le lapin hors du casino. Il vole, roule
## dans l'herbe et se relève péniblement.
func _thrown_out() -> void:
	if not interior or Transition.busy:
		return
	var door := casino.global_position + casino.global_basis * Vector3(0, 0, 1.2)
	var out := casino.global_basis * Vector3(0, 0, 1)
	out.y = 0
	out = out.normalized()
	var landing: Vector3 = door + out * 7.0
	var h: Variant = ground_height(landing.x, landing.z)
	landing.y = float(h) if h != null else door.y
	await Transition.play(func():
		if _casino_screen:
			_casino_screen.queue_free()
			_casino_screen = null
		fishing = false
		player.camera.make_current()
		player.set_process_unhandled_input(true)
		player.arrive(door + Vector3.UP * 0.4, door + out)
		player.model.rotation.y = atan2(out.x, out.z) + PI
		if Game.free_camera:
			# Caméra libre : on la place face au lapin, dos au village, pour voir l'éjection.
			player.set_view(Vector3(-18.3, rad_to_deg(atan2(out.x, out.z)), 0))
		interior.queue_free()
		interior = null
		hud.show()
		Music.resume_game())
	player.set_controls_enabled(false)
	player.set_physics_process(false)
	# Pas de videur visible : les portes s'ouvrent d'un coup et claquent derrière lui.
	casino.swing_doors(0.75)
	await get_tree().create_timer(0.12).timeout
	var body: Node3D = player.model
	var start: Vector3 = player.global_position
	Music.sfx("ko")
	# Vol plané en tournoyant.
	_throw = [start, landing + Vector3.UP * 0.25]
	var fly := create_tween()
	fly.tween_method(_throw_step, 0.0, 1.0, 0.75)
	await fly.finished
	Music.sfx("splash")
	player.global_position = landing + Vector3.UP * 0.05
	body.rotation.x = -PI / 2.0
	body.scale = Vector3(1.15, 0.8, 1.15)
	await create_tween().tween_property(body, "scale", Vector3.ONE, 0.2).finished
	var slide := create_tween()
	slide.tween_property(player, "global_position", landing + out * 1.2 + Vector3.UP * 0.05, 0.35).set_ease(Tween.EASE_OUT)
	slide.parallel().tween_property(player.pivot, "global_position", landing + out * 1.2 + player._pivot_offset, 0.35).set_ease(Tween.EASE_OUT)
	await slide.finished
	hud.toast("Derrière la porte : « Et ne reviens pas sans écailles ! »")
	await get_tree().create_timer(0.7).timeout
	# Il se relève péniblement : deux tentatives, puis debout.
	var rise := create_tween()
	rise.tween_property(body, "rotation:x", -PI / 4.0, 0.35).set_trans(Tween.TRANS_SINE)
	rise.tween_property(body, "rotation:x", -PI / 2.6, 0.25)
	rise.tween_property(body, "rotation:x", 0.15, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(body, "rotation:z", 0.12, 0.15)
	rise.tween_property(body, "rotation:z", -0.1, 0.15)
	rise.tween_property(body, "rotation:z", 0.0, 0.15)
	rise.parallel().tween_property(body, "rotation:x", 0.0, 0.15)
	await rise.finished
	player.set_physics_process(true)
	player.set_controls_enabled(true)
	hud.toast("Tu n'as plus une écaille. Va pêcher !")


func _leave_casino() -> void:
	if not interior or fishing or Transition.busy:
		return
	player.set_controls_enabled(false)
	await Transition.play(func():
		player.camera.make_current()
		player.set_process_unhandled_input(true)
		player.arrive(_outside,CASINO_POS)
		interior.queue_free()
		interior = null
		hud.show()
		Music.resume_game())
	player.set_controls_enabled(true)
