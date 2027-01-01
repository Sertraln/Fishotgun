extends Node3D
## Monde principal : terrain, eau, arbres, boutique, marchand, points de pêche et joueur.
## Les arbres utilisent les coordonnées Blender. Les flotteurs et les berges sont
## précalculés en coordonnées monde dans pdpeche.csv.

const SHOP_SCENE := "res://assets/models/Shop.glb"
const SHOPKEEPER_SCENE := "res://assets/models/Shopkeeper_rounded.glb"
const PLAYER_SCENE := "res://scenes/player.tscn"
const TREES_CSV := "res://assets/data/trees.csv"
## Sapins ajoutés (bosquets et bords de chemin), en coordonnées monde : tools/bake_paths.gd.
const GROVES_CSV := "res://assets/data/groves.csv"
## Berges où mènent les sentiers : le guidage s'en sert. On pêche partout ailleurs aussi.
const BANKS_CSV := "res://assets/data/pdpeche.csv"

## Facteur de relief historique réservé au terrain et au niveau de l'eau.
const HEIGHT_SQUASH := 1.0 / 1.5
## Niveau de l'eau (dessus du cube d'eau de la version Ursina, écrasé comme le reste).
const WATER_LEVEL := -0.5 * HEIGHT_SQUASH
## Temps laissé à l'éclaboussure avant que l'écran se ferme (secondes).
const SPLASH_TIME := 0.55
## Positions reprises de la version Ursina (déjà converties dans le repère Godot).
const SPAWN_POS := Vector3(-28, 0, -7.5)
const SHOP_SCALE := 0.94
const SHOP_POS := Vector3(-28, 0, -15.5)
const SHOPKEEPER_POS := Vector3(-28, 0, -14.5)

var day_night: DayNight
var rain: CPUParticles3D
var travelling := false
var swarm: Node3D
var interior: Node3D
var _outside := Vector3.ZERO
var _casino_screen: Node
var village_pause: PauseMenu
## La salle de la grotte ou du volcan, tant qu'on est dedans (scripts/cavern.gd).
var cave: Node3D
const SHELL_COUNT := 25
## Arrêts du Fishobus : devant la boutique, sur le plateau du volcan et à son pied. Chacun est recalé sur la terre ferme
## la plus proche. « tour » : ce que le Fishobus montre du ciel à la découverte de l'arrêt
## (point visé, recul de la caméra, réplique, et le lac que sa carte va révéler). « turn » : d'où vient le bus, en degrés ;
## chaque place a une route plate et libre et une caméra dégagée (tests/bus_run.gd le vérifie).
const BUS_STOPS := [
	{"id": "boutique", "name": "Boutique", "pos": Vector3(-18.5, 0, 28), "turn": 90, "tour": [
		[Vector3(-20, 1, -8), Vector3(8, 14, 27)],
		[Vector3(-58, 0, 2), Vector3(16, 20, 26), 5],
		[Vector3(-48, 0, 57), Vector3(-26, 26, 36), 4],
		[Vector3(20, 0, 22), Vector3(-34, 30, 36), 0]]},
	{"id": "volcan", "name": "Volcan", "pos": Vector3(62, 0, 104), "turn": 45, "tour": [
		[Vector3(153, 24, 119), Vector3(-46, 26, 44)],
		[Vector3(112, 9, 88), Vector3(-30, 24, 40), 1],
		[Vector3(135, 9, 25), Vector3(-6, 24, 34), 7],
		[Vector3(129, 10, -48), Vector3(-10, 30, 44), 8],
		[Vector3(71, 10, 90), Vector3(-15, 13, -14)]]},
	{"id": "pied", "name": "Pied du volcan", "pos": Vector3(126, 0, 142), "turn": 285, "tour": [
		[Vector3(136.9, 14, 128.4), Vector3(-6, 5, 17)],
		[Vector3(103, 9, 98), Vector3(-18, 20, 36), 1]]},
	{"id": "glacier", "name": "Banquise", "pos": Vector3(-8.5, 0, -67), "turn": 0, "tour": [
		[Vector3(-10, 4, -94), Vector3(10, 22, 40), 6],
		[Vector3(-4, 4, -96), Vector3(-7, 12, 15)]]},
	{"id": "ruche", "name": "Byzzance", "pos": Vector3(-185.2, 0, -12.4), "turn": 0, "tour": [
		[Vector3(-173, 9, -36), Vector3(24, 9, 24)],
		[Vector3(-198, 3, 24), Vector3(28, 22, 34), Pays.GRAND_SIROP],
		[Vector3(-172, 3, -108), Vector3(16, 18, 32), Pays.CARAMEL]]},
	{"id": "desert", "name": "Sablé-les-Dunes", "pos": Vector3(-114, 0, 128.5), "turn": 30, "tour": [
		[Vector3(-122, 3, 146), Vector3(24, 13, -26)],
		[Vector3(-130, 2, 224), Vector3(10, 24, -42), Pays.PAPRIKA],
		[Vector3(-180, 2, 141), Vector3(20, 18, 30), Pays.CURCUMA]]},
	{"id": "mine", "name": "La Mine", "pos": Vector3(30, 0, 184), "turn": 135, "tour": [
		[Vector3(38, 8, 178), Vector3(-26, 9, 12)],
		[Vector3(61, 9, 238), Vector3(-10, 12, -30)],
		[Vector3(18, 5, 233), Vector3(-6, 16, -26), Pays.MIROIR]]},
]
var bus_stops: Array[BusStop] = []
const CASINO_POS := CasinoBuilding.SPOT
const CASINO_SCENE := "res://scenes/casino.tscn"
var casino: CasinoBuilding
var burrow: Burrow
var volcano: Volcano
var cendres: Cendres
var banquise: Banquise

class Bank extends Marker3D:
	var lake := 0

var banks: Array[Bank] = []
## Le banc de poissons du lapin qui agit.
var fishing_spot: FishingSpot:
	get: return _shoals[player.seat] if player and player.seat < _shoals.size() else null
var _shoals: Array[FishingSpot] = []
## Tous les lapins joués, P1 d'abord ; « player » est celui qui agit, le dernier à avoir touché quelque chose.
var players: Array[CharacterBody3D] = []
var player: CharacterBody3D:
	set(one):
		player = one
		# C'est de ses affaires qu'on parle : son sac, sa bourse, ses armes.
		Game.whose = one.seat if one else 0
## Ceux qui jouent en ligne avec nous.
var pals: Pals
## Une scène tient tout le monde : personne ne bouge.
var hushed := false
## L'écran partagé de la coop locale, et ce que chacun peut faire là où il est.
var split: Split
var prompts := {}
var _terrain_body: StaticBody3D
## Seul, il pêche en plein écran et le monde attend. À plusieurs, chacun a sa pêche : celles en cours, par lapin.
var fishing := false
var hunts := {}
var preview := false
signal built

@onready var hud: CanvasLayer = $HUD
@onready var prompt_label: Label = $HUD/Prompt


func _ready() -> void:
	add_to_group("world")
	_build_terrain()
	_build_water()
	Transition.step(0.1)
	volcano = Volcano.new()
	volcano.build(self)
	banquise = Banquise.new()
	banquise.build(self)
	Transition.step(0.2)
	# Le moteur physique doit avoir enregistré le terrain avant les lancers de rayons.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_trees()
	_spawn_groves()
	Transition.step(0.3)
	await _spawn_shop()
	Transition.step(0.4)
	_spawn_banks()
	_spawn_bus_stops()
	_spawn_casino()
	Transition.step(0.5)
	volcano.dress(self)
	banquise.dress()
	Transition.breathe()
	Bourgs.new().plant(self)
	Transition.breathe()
	Semis.new().plant(self)
	Airs.new().plant(self)
	Transition.breathe()
	burrow = Burrow.new()
	burrow.plant(self)
	Hameau.new().plant(self)
	Transition.step(0.6)
	preload("res://scripts/undergrowth.gd").new().plant(self)
	var decor := preload("res://scripts/decor.gd").new()
	decor.plant(self)
	Transition.breathe()
	Plaza.new().plant(self, decor)
	Transition.step(0.7)
	preload("res://scripts/fireflies.gd").new().plant(self)
	Transition.breathe()
	preload("res://scripts/curios.gd").new().plant(self)
	Transition.breathe()
	preload("res://scripts/fences.gd").new().plant(self)
	preload("res://scripts/bridge.gd").new().plant(self)
	Transition.step(0.8)
	Ford.new().plant(self)
	Beetle.new().plant(self)
	ScarabTown.new().plant(self)
	Transition.breathe()
	Phoenix.new().plant(self)
	Transition.breathe()
	Geyser.plant(self)
	Coelacave.new().plant(self)
	Galeries.open(self)
	Crater.new().plant(self)
	Frontieres.new().plant(self)
	Portes.new().plant(self)
	Transition.breathe()
	Pingouville.new().plant(self, "glace")
	Byzzance.new().plant(self, "ruche")
	Transition.breathe()
	Sable.new().plant(self, "desert")
	Taupinambour.new().plant(self, "mine")
	Village.new().plant(self, "village")
	Soir.new().plant(self, "centre")
	Retour.new().plant(self, "terminus")
	Transition.step(0.9)
	_setup_day_night()
	cendres = Cendres.new()
	cendres.plant(self)
	split = Split.new(self)
	add_child(split)
	_spawn_player()
	Transition.step(1)
	Toon.apply($Shop)
	Toon.melt($Shop)
	Toon.apply($Shopkeeper)
	Toon.as_character($Shopkeeper)
	Toon.outline($Shopkeeper)
	Toon.uncover($Shopkeeper)
	day_night.set_process(not preview)
	_follow_curve(self)
	for building in ["Casino", "Burrow", "Hameau", "Shop", "Volcano", "Crater", "ScarabTown", "Phoenix"]:
		_stay_in_sight(get_node(building))
	var horizon := Horizon.new()
	add_child(horizon)
	horizon.watch(self)
	if preview:
		hud.hide()
		$BusStops.hide()
		player.set_controls_enabled(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		built.emit()
		return
	enter_game()


## Textes et sprites 3D : suivent la courbure du monde (voir CurveFollow).
func _follow_curve(root: Node) -> void:
	for n in root.find_children("*", "Label3D", true, false) + root.find_children("*", "Sprite3D", true, false):
		CurveFollow.attach(n as Node3D)


## Le monde en rouleau descend les choses lointaines de plusieurs mètres au moment du dessin : le moteur, qui l'ignore,
## les croyait hors de l'écran et les effaçait par morceaux. Cette marge couvre la descente jusqu'à 125 m.
func _stay_in_sight(root: Node) -> void:
	for one: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		# La marge est comptée dans le repère du modèle, donc avant son échelle.
		var size := one.global_basis.get_scale().abs()
		one.extra_cull_margin = maxf(one.extra_cull_margin, 14.0 / maxf(minf(size.x, minf(size.y, size.z)), 0.05))


## Derrière le noir du chargement, une petite caméra fait le tour du pays : la carte graphique prépare chaque matière la
## première fois qu'elle la voit, et le jeu se figeait un dixième de seconde en pleine course.
func warm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var port := SubViewport.new()
	port.size = Vector2i(64, 64)
	add_child(port)
	var eye := Camera3D.new()
	eye.fov = 100.0
	port.add_child(eye)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Ce qui est encore caché (gerbes, geysers, fumées) a aussi sa matière à préparer : un confetti devant l'œil.
	var known := {}
	for one: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		var paint := one.material_override as ShaderMaterial
		var many := one is MultiMeshInstance3D
		if paint and not known.has([paint.shader, many]):
			known[[paint.shader, many]] = true
			var chip: GeometryInstance3D
			if many:
				chip = MultiMeshInstance3D.new()
				chip.multimesh = one.multimesh
			else:
				chip = MeshInstance3D.new()
				chip.mesh = QuadMesh.new()
			chip.material_override = paint
			chip.scale = Vector3.ONE * 0.01
			eye.add_child(chip)
			chip.position = Vector3(0, 0, -3)
	var before := CurveFollow.eyes
	CurveFollow.eyes = [eye]
	for stop: Dictionary in BUS_STOPS:
		var at := Vector3(stop.pos.x, float(ground_height(stop.pos.x, stop.pos.z)) + 6.0, stop.pos.z)
		for look: Array in stop.tour.slice(0, 2):
			eye.look_at_from_position(at, look[0])
			await get_tree().process_frame
	CurveFollow.eyes = before
	port.queue_free()


func enter_game() -> void:
	preview = false
	if not has_node("CheatConsole"):
		var console := preload("res://scripts/cheat_console.gd").new(self)
		console.name = "CheatConsole"
		add_child(console)
	add_child(JoinCall.new(self))
	$BusStops.show()
	day_night.set_process(true)
	_spawn_tree_interactions()
	_crew()
	Party.changed.connect(_crew)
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
	pals = Pals.new(self)
	add_child(pals)
	_show_stops()
	Game.changed.connect(_show_stops)
	Net.called.connect(_hear_of_stop)
	Music.play_game()
	if Game.pending_index() >= 0:
		hud.present_catch()


# --- Construction du monde --------------------------------------------------

## Le sol de tout le pays, en carrés, et son relief pour la physique : tools/bake_pays.gd.
func _build_terrain() -> void:
	# Le nœud ne porte que la matière : les carrés sont ses enfants.
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("sand_tex", load("res://assets/textures/terrain/sand.png"))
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
	var land: Node3D = load(Pays.LAND).instantiate()
	for square: MeshInstance3D in land.get_children():
		square.material_override = mat
	mi.add_child(land)
	_terrain_body = StaticBody3D.new()
	add_child(_terrain_body)
	Props._fit(_terrain_body, load(Pays.RELIEF), Vector3(Pays.FROM.x + Pays.TO.x, 0, Pays.FROM.y + Pays.TO.y) / 2.0)
	_terrain_body.set_collision_layer_value(8,true)


## Les eaux qui ne sont pas du bleu du village : profonde, moyenne, claire, éclat, et les bulles.
const WATERS := {
	1: [Color(0.375, 0.745, 0.830), Color(0.480, 0.830, 0.875), Color(0.720, 0.945, 0.920), Color(0.86, 0.98, 0.98), 0.8],
	6: [Color(0.10, 0.33, 0.52), Color(0.20, 0.52, 0.68), Color(0.56, 0.82, 0.90), Color(0.90, 0.97, 1.0), 0.0],
	Pays.GLACONS: [Color(0.10, 0.33, 0.52), Color(0.20, 0.52, 0.68), Color(0.56, 0.82, 0.90), Color(0.90, 0.97, 1.0), 0.0],
	Pays.GRAND_SIROP: [Color(0.80, 0.42, 0.04), Color(0.91, 0.56, 0.08), Color(0.99, 0.75, 0.24), Color(1.0, 0.93, 0.62), 0.12],
	Pays.CARAMEL: [Color(0.80, 0.42, 0.04), Color(0.91, 0.56, 0.08), Color(0.99, 0.75, 0.24), Color(1.0, 0.93, 0.62), 0.12],
	Pays.PAPRIKA: [Color(0.52, 0.09, 0.08), Color(0.68, 0.15, 0.10), Color(0.90, 0.40, 0.20), Color(1.0, 0.68, 0.42), 0.0],
	Pays.CURCUMA: [Color(0.78, 0.52, 0.02), Color(0.89, 0.66, 0.08), Color(0.98, 0.85, 0.36), Color(1.0, 0.96, 0.66), 0.0],
	# En jeu, c'est un miroir (mirror_lake.gd) ; ces couleurs sont celles de la carte.
	Pays.MIROIR: [Color(0.42, 0.52, 0.62), Color(0.58, 0.68, 0.77), Color(0.80, 0.88, 0.93), Color(0.97, 0.99, 1.0), 0.0],
}


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	# Assez de sommets pour que l'eau suive la courbure du monde en rouleau.
	plane.size = Vector2(1000, 1000)
	plane.subdivide_width = 200
	plane.subdivide_depth = 200
	water.mesh = plane
	water.extra_cull_margin = 50.0
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("shore_map", Trails.SHORE)
	mat.set_shader_parameter("tide_map", Trails.TIDE)
	mat.set_shader_parameter("shore_span", Trails.SPAN)
	mat.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	water.material_override = mat
	water.position.y = WATER_LEVEL
	add_child(water)
	var pools: Node3D = load("res://assets/models/eaux.scn").instantiate()
	for pool: MeshInstance3D in pools.get_children():
		if int(pool.name.trim_prefix("Eau")) == Pays.MIROIR:
			add_child(MirrorLake.new(pool))
			continue
		var look: Array = WATERS[int(pool.name.trim_prefix("Eau"))]
		var paint: ShaderMaterial = mat.duplicate()
		for i in 4:
			paint.set_shader_parameter(["deep_col", "mid_col", "shallow_col", "glint_col"][i], Vector3(look[i].r, look[i].g, look[i].b))
		paint.set_shader_parameter("boil", look[4])
		if pool.name in [&"Eau%d" % Pays.GRAND_SIROP, &"Eau%d" % Pays.CARAMEL]:
			# Le miel ne mousse pas : un cerne d'ambre le détache de la cire de la berge.
			paint.set_shader_parameter("foam_col", Vector3(0.74, 0.37, 0.05))
		pool.material_override = paint
	add_child(pools)


## Niveau de l'eau en (x, z) : chaque lac des hauteurs a le sien.
func water_level(x: float, z: float) -> float:
	if Volcano.high(x, z):
		return Volcano.LEVEL
	var pool := Pays.lake(x, z)
	return Pays.level(pool) if pool else Glacier.LEVEL if Glacier.frozen(x, z) else WATER_LEVEL


## Hauteur du sol sous (x, z), ou null si rien n'est touché.
func ground_height(x: float, z: float, from_y := 400.0, include_props := false) -> Variant:
	# Tout ce qui se plante passe par ici, des milliers de fois : le bon endroit pour laisser courir le lapin.
	Transition.breathe()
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
		# Les autres zones ont leurs propres arbres ; rien ne survit sur le plateau du volcan ni sur ses falaises.
		if not Pays.zone(p.x, p.z) in [Pays.CENTRE, Pays.GLACE]:
			continue
		if Volcano.shape(p.x, p.z, 0.0).x > 0.05:
			continue
		if h == null or h < water_level(p.x, p.z) + (0.2 if p.z < -59.0 else 0.0) or Glacier.snow(p.x, p.z) > 0.1 and h > Glacier.HEIGHT + 3.0 or p.distance_to(SHOP_POS) < 6.0 or p.distance_to(CASINO_POS) < 8.0:
			continue
		# Ni au milieu d'un chemin.
		if Trails.worn(p.x, p.z) > 0.5:
			continue
		# Orientation et taille légèrement différentes d'un sapin à l'autre.
		var n := parent.get_child_count()
		_plant_pine(parent, Vector3(p.x, h, p.z), n * 2.4, 0.9 + 0.2 * fmod(n * 0.618, 1.0))
		if Glacier.snow(p.x, p.z) > 0.5:
			Banquise.frost(parent.get_child(-1))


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
		if h != null and Pays.zone(x, z) in [Pays.CENTRE, Pays.GLACE] and h > water_level(x, z) and Volcano.shape(x, z, 0.0).x < 0.05 and Trails.worn(x, z) < 0.5 and not Bourgs.plots().any(func(plot: Array) -> bool: return Bourgs.gap(Vector2(x, z), plot) < 1.2):
			_plant_pine(parent, Vector3(x, h, z), parent.get_child_count() * 2.4, float(row["size"]))
			if Glacier.snow(x, z) > 0.5:
				Banquise.frost(parent.get_child(-1))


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
	# La nuit, sa boutique reste la mieux éclairée de la place.
	for s: float in [-1.0, 1.0]:
		var lantern := keeper.global_position + Vector3(1.75 * s, 2.35, 1.9)
		Props.part(self, "ball", lantern, Vector3(0.26, 0.32, 0.26), Color("ffe09a"), true)
		Props.part(self, "drum", lantern + Vector3.UP * 0.2, Vector3(0.24, 0.09, 0.24), Color("3a2f3d"))
	Props.lamp(self, keeper.global_position + Vector3(0, 2.6, 3.4), Color("ffca7a"), 6.5, 1.3)
	var pool := Props.glow(11.0, 0.6, Color("ffb45e"), 0.0)
	add_child(pool)
	pool.global_position = Vector3(SHOPKEEPER_POS.x, (terrain_h if terrain_h != null else 0.0) + 0.12, SHOPKEEPER_POS.z + 4.0)
	KeeperIdle.setup(keeper)
	ShopStock.fill(self, keeper.global_position)
	var neck := Attention.neck(keeper)
	Attention.give(keeper, self, 2.45, func(look: Vector3):
		neck.pitch = look.x
		neck.yaw = look.y
		neck.roll = look.z, KeeperIdle.wear.bind(keeper), "ShopkeeperTalk").ahead = 2.3

	var talk := Interactable.new()
	talk.name = "ShopkeeperTalk"
	talk.prompt = "[E]   Parler au marchand"
	talk.radius = 4.5
	add_child(talk)
	talk.global_position = keeper.global_position + Vector3(0, 1, 0)
	talk.interacted.connect(func(_by): hud.talk())


func _spawn_banks() -> void:
	var parent := Node3D.new()
	parent.name = "Banks"
	add_child(parent)
	for row in Game.read_csv(BANKS_CSV):
		var bank := Bank.new()
		bank.lake = int(row.lake)
		parent.add_child(bank)
		_place_on_ground(bank, float(row.bank_x), float(row.bank_z), 0.35)
		banks.append(bank)


## Tous ceux qu'on voit ici, joueurs en ligne compris.
func company() -> Array:
	return players + (pals.all.filter(func(pal): return pal.visible) if pals else [])


## Un lapin par joueur, chacun avec son banc de poissons. À rappeler quand quelqu'un arrive ou s'en va.
func _crew() -> void:
	while players.size() > Party.size():
		var gone: CharacterBody3D = players.pop_back()
		call_off(gone)
		if player == gone:
			player = players[0]
			if gone.camera.current:
				player.camera.make_current()
		gone.queue_free()
		_shoals.pop_back().queue_free()
		if not Party.several():
			call_off(players[0])
	if players.size() < Party.size() and players[0].riding:
		call_off(players[0])
	while players.size() < Party.size():
		var one: CharacterBody3D = (load(PLAYER_SCENE) as PackedScene).instantiate()
		one.seat = players.size()
		(one.get_node("CameraPivot/SpringArm/Camera") as Camera3D).current = false
		add_child(one)
		_equip(one)
		one.spawn_point = players[0].spawn_point
		var here := players[0].global_position
		one.arrive(players[0]._beside(here, here - players[0].pivot.global_basis.z, one.seat - 1), here - players[0].pivot.global_basis.z * 40.0, true)
		one.pivot.rotation = players[0].pivot.rotation
		one.walled = players[0].walled
		one.camera.far = players[0].camera.far
		one.visible = players[0].visible
		one.controls_enabled = players[0].controls_enabled
		players.append(one)
	for one in players:
		one._refresh_hands()
		one.wear_badge()
		# Un lapin devant l'objectif ne rapproche pas la caméra d'un autre.
		for other in players:
			one.arm.add_excluded_object(other.get_rid())
	while _shoals.size() < players.size():
		var shoal := FishingSpot.new()
		shoal.world = self
		shoal.who = players[_shoals.size()]
		add_child(shoal)
		shoal.interacted.connect(func(_by): start_fishing(shoal.lake))
		_shoals.append(shoal)
	split.reset()


func _equip(one: CharacterBody3D) -> void:
	one.water_level_at = water_level
	one.fell_in_water.connect(_on_player_fell_in_water.bind(one))
	one.splashed.connect(_on_player_splashed)


## Le joueur le plus proche de ce point.
func nearest(at: Vector3) -> CharacterBody3D:
	var best := player
	for one in players:
		if one.global_position.distance_squared_to(at) < best.global_position.distance_squared_to(at):
			best = one
	return best


func _spawn_player() -> void:
	player = (load(PLAYER_SCENE) as PackedScene).instantiate()
	add_child(player)
	players = [player]
	var h: Variant = ground_height(SPAWN_POS.x, SPAWN_POS.z)
	var spawn := Vector3(SPAWN_POS.x, (h if h != null else 0.0) + 0.5, SPAWN_POS.z)
	player.global_position = spawn
	player.spawn_point = spawn
	_equip(player)
	player.snap_camera()
	player.set_view(Vector3(player.PITCH, 0, 0))


# --- Interactions, HUD et pause ---------------------------------------------

func _process(_delta: float) -> void:
	if player:
		var spots: Array[Vector4] = []
		# Dans le noir de la Mine, on devine aussi ses amis en ligne.
		var seen: Array = company() if cave else players
		for i in Party.MOST:
			var at: Vector3 = seen[i].global_position + Vector3(0, 0.8, 0) if i < seen.size() and not preview else Vector3(0, -1000, 0)
			spots.append(Vector4(at.x, at.y, at.z, 1))
		RenderingServer.global_shader_parameter_set("player_focus", Projection(spots[0], spots[1], spots[2], spots[3]))
	if preview or travelling or interior:
		return
	_update_weather()
	if not fishing and not Transition.busy and not Dialogue.active and not get_tree().paused:
		_keep_on_the_way()
	prompts.clear()
	for one in players if not get_tree().paused and not fishing and not Dialogue.active else []:
		var target := _current_interactable(one) if not one.occupied() else null
		if target:
			prompts[one] = "[E]   Se lever" if one.seated else target.prompt
	# À plusieurs, chaque vue annonce les siennes (coop_pane.gd).
	prompt_label.visible = prompts.has(player) and not split.on
	if prompt_label.visible:
		Ink.button_prompt(prompt_label, prompts[player])
	if fishing or swarm or hushed or get_tree().paused or Transition.busy or Dialogue.active:
		return
	for stop in bus_stops if not _new_stop else []:
		for one in players if _open(stop) and not stop.known() else []:
			if not one.occupied() and not one.seated and stop.global_position.distance_to(one.global_position) < BusStop.NOTICE:
				_found_stop(stop, one)
	if _new_stop:
		_present_stop()


func _current_interactable(who := player) -> Interactable:
	if who == null:
		return null
	var best: Interactable = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("interactable"):
		var it := node as Interactable
		if it.holds(who) and _open(it):
			var d := it.global_position.distance_to(who.global_position)
			if d < best_d:
				best = it
				best_d = d
	return best


## Pendant les premiers pas, une seule chose à faire à la fois : le reste ne répond pas encore.
func _open(it: Interactable) -> bool:
	# Sous terre, il faut toujours pouvoir ressortir.
	if cave:
		return true
	# Un arrêt attend que sa zone soit ouverte : au Désert, il faut d'abord les bottes.
	if it is BusStop and not Game.zone_open(Pays.ward(it.global_position.x, it.global_position.z)):
		return false
	match Quests.first_steps():
		Quests.Step.NONE: return true
		Quests.Step.GIFT: return it.name == "ShopkeeperTalk" or it.get_parent() == burrow
		Quests.Step.STOP: return it is BusStop and it.id == "boutique" or it.get_parent() == burrow
		Quests.Step.BACK when it.name == "ShopkeeperTalk": return true
	return it is FishingSpot and it.lake == Quests.POND or it.get_parent() == burrow


## L'arrêt n'existe pas pour qui n'a pas encore vu le marchand.
func _show_stops() -> void:
	var there := Quests.first_steps() != Quests.Step.GIFT
	$BusStops.visible = there
	for body: StaticBody3D in $BusStops.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 1 if there else 0


## Pendant les premiers pas, le lapin ne s'égare pas : trop loin du chemin, il fait demi-tour tout seul.
func _keep_on_the_way() -> void:
	for one in players if not cave else []:
		if one.controls_enabled and Quests.way_back(one.global_position) != Vector2.ZERO:
			player = one
			await _turn_back()
			return


func _turn_back() -> void:
	var at := player.global_position
	var way := Quests.way_back(at)
	travelling = true
	player.set_controls_enabled(false)
	hud.toast(Textes.field(Quests.PACES[Quests.first_steps()], "refus"))
	player.led = Vector3(way.x, 0, way.y).normalized()
	var clock := 0.0
	while clock < 2.2 and way.length() > 0.0:
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()
		way = Quests.way_back(player.global_position, 5.0)
	player.led = Vector3.ZERO
	# Coincé derrière un arbre, ou tombé à l'eau : on le repose sur le chemin.
	if Quests.way_back(player.global_position) != Vector2.ZERO:
		var spot := Vector2(at.x, at.z) + Quests.way_back(at, 8.0)
		await Transition.play(func(): player.arrive(_nearest_land(Vector3(spot.x, 0, spot.y)) + Vector3.UP * 0.4, SHOP_POS, true))
	travelling = false
	player.set_controls_enabled(true)


func _unhandled_input(event: InputEvent) -> void:
	if preview or fishing or travelling or Transition.busy or not player or Dialogue.active or interior:
		return
	if event.is_action_pressed("skip_hour"):
		Game.time_of_day = fmod(Game.time_of_day+1.0,24.0)
		if Game.time_of_day < 1:
			Game.start_new_day()
		day_night.apply(Game.time_of_day)
		Game.save()
		return
	if swarm and event.is_action_pressed("interact"):
		hud.toast("Sème d’abord les abeilles !")
		return
	for one in players if not get_tree().paused else []:
		if not event.is_action_pressed(Party.act(one.seat, "interact")):
			continue
		var target := _current_interactable(one)
		if target and one.controls_enabled:
			player = one
			target.interact(one)


func _set_paused(on: bool) -> void:
	get_tree().paused = on
	hud.set_overlay_visible(not on)
	village_pause.visible = on
	if on:
		village_pause.open()
	if interior:
		# Dans une pièce le reste de l'écran est vide : on ne le montre que le temps de la pause.
		hud.visible = on
		interior.hint.visible = not on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _on_player_splashed(at: Vector3, force: float) -> void:
	Music.sfx("splash" if force > 0.6 else "water")
	Splash.burst(self, at, force)


func _on_player_fell_in_water(who: CharacterBody3D) -> void:
	who.set_controls_enabled(false, true)
	who.sink()
	if Party.several():
		# Les autres jouent toujours : pas de rideau, il reparaît sur la berge.
		await get_tree().create_timer(SPLASH_TIME + 0.5, false).timeout
		if not is_instance_valid(who):
			return
		who.return_to_safe_ground()
	else:
		await Transition.play(func(): who.return_to_safe_ground(), SPLASH_TIME)
	who.controls_enabled = not hushed and not who.occupied()


# --- Pêche -------------------------------------------------------------------

## On pêche sur la berge même, sans changer d'écran (scripts/fishing/bait_hunt.gd).
func start_fishing(lake: int) -> void:
	if fishing or Transition.busy:
		return
	if Game.arms.is_empty():
		hud.toast("Avec quoi ? Passe d'abord voir le marchand, à la boutique.")
		return
	if Game.bag_full():
		hud.toast("Ton sac est plein ! Va vendre tes prises au marchand.")
		return
	if Party.several():
		_fish_beside(player, lake)
		return
	fishing = true
	player.set_controls_enabled(false)
	player.velocity = Vector3.ZERO
	hud.set_overlay_visible(false)
	for shoal in _shoals:
		shoal.set_process(false)
		shoal.hide()
	var hunt := BaitHunt.new()
	add_child(hunt)
	hunt.start(self, lake, player)
	await hunt.finished
	for shoal in _shoals:
		shoal.set_process(true)
	hud.set_overlay_visible(true)
	fishing = false
	player.set_controls_enabled(true)


## À plusieurs : lui seul s'arrête, sa vue devient celle de sa pêche (split.gd), les autres continuent.
func _fish_beside(who: CharacterBody3D, lake: int) -> void:
	if who.fishing:
		return
	who.set_controls_enabled(false, true)
	who.velocity = Vector3.ZERO
	who.fishing = true
	# Son numéro serait devant sa ligne : seuls les autres le voient.
	who._badge.layers = Split.GHOSTS << who.seat
	_shoals[who.seat].set_process(false)
	_shoals[who.seat].hide()
	var hunt := BaitHunt.new()
	hunts[who] = hunt
	add_child(hunt)
	hunt.finished.connect(_put_away.bind(who))
	hunt.start(self, lake, who)


func _put_away(who: CharacterBody3D) -> void:
	hunts.erase(who)
	who.fishing = false
	who._badge.layers = 1
	who.controls_enabled = not hushed
	_shoals[who.seat].set_process(true)


## On l'emmène ailleurs, ou il s'en va : sa pêche s'arrête net. Une prise déjà faite est dans le sac.
func call_off(who: CharacterBody3D) -> void:
	if hunts.has(who):
		hunts[who].queue_free()
		_put_away(who)
	if who.riding:
		# Il est au bout de son trajet, ou encore à l'arrêt.
		var stop: BusStop = who.riding.goal if who.riding.goal else who.riding.from
		who.riding.queue_free()
		_step_off(who)
		who.arrive(stop.arrival_point(), stop.global_position, true)


## Quelqu'un d'autre a sa ligne à l'eau, ou roule en FishoBus : une scène qui prend tout l'écran doit l'attendre.
## Renvoie « P2 pêche » ou « P2 est dans le bus », ou rien. « online » : les amis en ligne aussi.
func busy_mate(who: CharacterBody3D, online := false) -> String:
	for one in players:
		if one != who and one.occupied():
			return "P%d %s" % [one.seat + 1, "pêche" if one.fishing else "est dans le bus"]
	for i in Net.team.size() if online else 0:
		if Net.team[i].peer != multiplayer.get_unique_id() and Net.moves.get(Net.team[i].peer, {}).get("fishing", false):
			return "P%d pêche" % (i + 1)
	return ""


## La même chose pour celui qui agit, en le lui disant.
func held_up() -> bool:
	var late := busy_mate(player)
	if late:
		hud.toast("%s : attends un instant !" % late)
	return late != ""


func _on_resume_pressed() -> void:
	_set_paused(false)


func _on_menu_pressed() -> void:
	Game.save()
	Transition.to_menu()


## Le début de l'histoire, depuis le terrier (intro.gd). « from » : où commencer.
func play_intro(from := "") -> void:
	if travelling or not interior is Den:
		return
	var intro := preload("res://scripts/intro.gd").new()
	add_child(intro)
	await intro.play(self, from)


## Scène de fin avec crédits, lancée depuis le menu pause.
## « from » : où commencer (ending.gd), pour la console.
func play_ending(from := "") -> void:
	if travelling or Transition.busy:
		return
	Game.ending_seen = true
	Game.save()
	# De quoi reprendre la partie juste avant le départ.
	var spot := _outside if interior else player.global_position
	var hour := Game.time_of_day
	travelling = true
	get_tree().paused = false
	village_pause.hide()
	hud.hide()
	player.set_controls_enabled(false)
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var ending := preload("res://scripts/ending.gd").new()
	ending.name = "Ending"
	ending.from = from
	await Transition.play(func():
		if interior:
			interior.queue_free()
			interior = null
			$Sun.shadow_enabled = true
			player.arrive(spot, spot + Vector3.FORWARD)
			player.set_process_unhandled_input(true)
		add_child(ending)
		ending.play(self))
	if await ending.finished:
		Transition.back_to_village(spot, hour)
	else:
		Game.time_of_day = hour
		Transition.to_menu()


func _on_quit_pressed() -> void:
	Game.save()
	Music.quit_game()


func _setup_day_night() -> void:
	day_night = DayNight.new()
	day_night.name = "DayNight"
	day_night.sun = $Sun
	# À nous seuls : une grotte y change le ciel, et l'écran d'accueil suivant le garderait.
	$WorldEnvironment.environment = $WorldEnvironment.environment.duplicate()
	day_night.environment = $WorldEnvironment.environment
	add_child(day_night)
	day_night.apply(Game.time_of_day)


# --- Construction du monde --------------------------------------------------


func _shake_tree(tree: PineTree) -> void:
	tree.shake()
	_rustle(tree, tree.global_position)


## Le bruit des feuilles, puis ce qui tombe d'un arbre dont le pied est en « at ».
func _rustle(from: Node3D, at: Vector3) -> void:
	Music.sfx("leaves", from, 2.0)
	var key := str(at.snapped(Vector3.ONE*0.1))
	if Game.shaken_today.has(key):
		hud.toast("Cet arbre a déjà donné aujourd’hui.")
		return
	Game.shaken_today[key] = true
	Game.save()
	if randf() < 0.18:
		swarm = preload("res://scripts/orchard.gd").new()
		add_child(swarm)
		swarm.chase(self, at)
	else:
		var drops := preload("res://scripts/orchard.gd").new()
		add_child(drops)
		drops.scatter(self, at)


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
	# Les arbres à fruits et à fleurs, eux, sont dans les lots de semis.gd.
	for model: String in ["pommier", "cerisier"]:
		for lot: MultiMeshInstance3D in $Semis.find_children("arbre_%s_*" % model, "MultiMeshInstance3D", true, false):
			for i in lot.multimesh.instance_count:
				var it := Interactable.new()
				it.prompt = "[E]   Secouer le %s" % model
				it.radius = 2.6
				add_child(it)
				it.global_position = lot.multimesh.get_instance_transform(i).origin + Vector3.UP
				it.interacted.connect(func(_by): $Semis.shake(lot.multimesh, i); _rustle(it, it.global_position - Vector3.UP))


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
		for view: GeometryInstance3D in shell.find_children("*", "GeometryInstance3D", true, false):
			view.visibility_range_end = 70.0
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


var _showers: Array[CPUParticles3D] = []

func _update_weather() -> void:
	if rain == null or player == null:
		return
	# Chaque joueur a son averse au-dessus de la tête.
	while _showers.size() < players.size():
		_showers.append(rain if _showers.is_empty() else rain.duplicate())
		if _showers.size() > 1:
			add_child(_showers[-1])
	for i in _showers.size():
		_showers[i].emitting = Game.is_raining() and cave == null and i < players.size()
		if i < players.size():
			_showers[i].global_position = players[i].global_position + Vector3(0, 12, 0)


# --- Fishobus ----------------------------------------------------------------

func _spawn_bus_stops() -> void:
	var parent := Node3D.new()
	parent.name = "BusStops"
	add_child(parent)
	for info in BUS_STOPS:
		var facing := Basis(Vector3.UP, deg_to_rad(info.turn))
		var p: Vector3 = _nearest_land(info.pos, facing.z * 2.0)
		var stop := BusStop.new()
		stop.id = info.id
		stop.stop_name = info.name
		stop.tour = info.tour
		stop.position = p
		stop.basis = facing
		parent.add_child(stop)
		stop.interacted.connect(func(_by): _take_bus(stop))
		bus_stops.append(stop)


## Point de terre ferme le plus proche (cherche en cercles de plus en plus grands).
func _nearest_land(p: Vector3, front := Vector3(0, 0, 2)) -> Vector3:
	for r in [0.0, 3.0, 6.0, 10.0, 15.0, 20.0, 30.0, 40.0]:
		var steps: int = 1 if r == 0.0 else 24
		for i in steps:
			var a := TAU * i / steps
			var q: Vector3 = p + Vector3(cos(a), 0, sin(a)) * r
			var h: Variant = ground_height(q.x, q.z, 60.0)
			var arrival: Variant = ground_height(q.x + front.x, q.z + front.z, 60.0)
			var dry := water_level(q.x, q.z) + 0.3
			if h != null and h > dry and arrival != null and arrival > dry and absf(h-arrival) < 0.35:
				return Vector3(q.x, h, q.z)
	return p


## Un arrêt qu'on vient de trouver, ou qu'un ami en ligne nous fait découvrir : le FishoBus le présente à toute l'équipe
## dès que personne ne pêche.
var _new_stop: BusStop
var _finder: CharacterBody3D
## La scène de l'ami (net.gd), et si l'on a déjà dit qu'on attendait.
var _shared := ""
var _patient := false


func _found_stop(stop: BusStop, one: CharacterBody3D, scene := "") -> void:
	_new_stop = stop
	_finder = one
	_shared = scene
	_patient = false


## Un ami découvre un arrêt. Occupé, on verra la scène dès qu'on sera libre.
func _hear_of_stop(scene: String) -> void:
	for stop in bus_stops:
		if stop.id == scene.get_slice(":", 0) and _open(stop) and not stop.known() and not _new_stop:
			_found_stop(stop, players[0], scene)


func _present_stop() -> void:
	var stop := _new_stop
	if stop.known():
		_new_stop = null
		return
	var live: bool = _shared != "" and Net.team.any(func(one): return one.scene == _shared)
	var late := busy_mate(null, not live)
	if late:
		if not _patient:
			_patient = true
			hud.toast("Un nouvel arrêt ! %s : le FishoBus attend un peu." % late)
		return
	_new_stop = null
	player = _finder if is_instance_valid(_finder) else players[0]
	if live:
		Net.enter(_shared)
	else:
		Net.invite(stop.id)
	await _call_bus(stop)
	Net.part()
	if stop.id == "volcan":
		# Le bus à peine reparti, le village a son mot à dire.
		await (get_node("Scarabienvenue") as Scarabienvenue).greet()


## Appelle le Fishobus : chacun le sien, les autres restent où ils sont.
func _take_bus(stop: BusStop) -> void:
	if travelling or Transition.busy:
		return
	if not stop.known():
		_found_stop(stop, player)
	elif Party.several():
		_ride_beside(player, stop)
	else:
		_call_bus(stop)


## À plusieurs sur le même écran : le trajet tient dans sa vue (split.gd), et les autres jouent.
func _ride_beside(who: CharacterBody3D, stop: BusStop) -> void:
	if who.occupied():
		return
	if players.any(func(one): return one.riding and stop in [one.riding.from, one.riding.goal]):
		hud.toast("Le FishoBus est déjà pris : attends qu'il reparte !", who.seat)
		return
	if not Game.gps and not bus_stops.any(func(s): return s != stop and s.known()):
		hud.toast("Bloup ! Tu ne connais aucun autre arrêt. Trouve-les à pied !", who.seat)
		return
	who.set_controls_enabled(false, true)
	who.stop_momentum()
	var bus := preload("res://scripts/fishobus.gd").new()
	bus.beside = true
	bus.from = stop
	add_child(bus)
	bus.set_out(self, who)
	who.riding = bus
	await bus.trip(self, stop)
	bus.queue_free()
	if bus.to_terminus:
		travelling = false
		play_ending()
	else:
		_step_off(who)


func _step_off(who: CharacterBody3D) -> void:
	who.riding = null
	who.show()
	who.model.scale = Vector3.ONE
	who.set_physics_process(true)
	who.controls_enabled = not hushed


func _call_bus(stop: BusStop) -> void:
	travelling = true
	player.set_controls_enabled(false)
	player.velocity = Vector3.ZERO
	hud.hide()
	var bus := preload("res://scripts/fishobus.gd").new()
	add_child(bus)
	bus.set_out(self, player)
	if stop.known():
		await bus.trip(self, stop)
		if bus.to_terminus:
			bus.queue_free()
			travelling = false
			play_ending()
			return
	else:
		Game.stops[stop.id] = true
		Game.changed.emit()
		Game.save()
		await bus.welcome(self, stop)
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


## Installe une pièce (scripts/room.gd) et y pose le lapin. À appeler pendant un fondu.
func settle_in(room: Room) -> void:
	_outside = player.global_position
	interior = room
	# Pas d'ombre du soleil dans la salle : ses murs assombriraient la moitié du sol.
	$Sun.shadow_enabled = false
	hud.hide()
	add_child(interior)
	interior.open(self)


func _enter_casino() -> void:
	if fishing or Transition.busy or interior or held_up():
		return
	if not Village.paid() and not await (get_node("Conte_village") as Village).entrance():
		return
	player.set_controls_enabled(false)
	hud.hide()
	await Transition.play(func():
		settle_in(preload("res://scripts/casino/lounge.gd").new())
		Music.play_casino())
	# Sans une écaille en poche, on ne fait que passer la porte : retour dehors aussitôt.
	# Sauf si l'entrée vient de les prendre : on a encore un billet à montrer.
	if Game.scales <= 0 and Village.now() != Village.CASINO:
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


## Le vol plané de ceux qui sont jetés avant : ils tournoient jusqu'à l'herbe et y restent couchés.
func _toss(who: CharacterBody3D, at: Vector3) -> void:
	var from := who.global_position
	who.model.rotation.z = 0.0
	# Il passe tout près de l'objectif : son numéro barrerait l'image.
	who._badge.hide()
	var fly := create_tween()
	fly.tween_method(func(t: float):
		who.global_position = from.lerp(at, t) + Vector3.UP * sin(t * PI) * 2.6
		who.model.rotation.x = -t * TAU * 1.25, 0.0, 1.0, 0.75)
	await fly.finished
	who.pivot.global_position = at + who._pivot_offset
	Music.sfx("splash")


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
		# Face au lapin, dos au village, pour voir l'éjection.
		player.set_view(Vector3(-18.3, rad_to_deg(atan2(out.x, out.z)), 0))
		interior.queue_free()
		interior = null
		hud.show()
		Music.resume_game())
	player.set_controls_enabled(false)
	var body: Node3D = player.model
	var bouncer := Lionel.new()
	bouncer.plant(casino, self, Vector3.ZERO)
	# Toute l'équipe y passe, un par un ; celui qui a tout perdu en dernier.
	var pals := players.filter(func(one): return one != player)
	player.hide()
	for one in players:
		one.set_physics_process(false)
	for i in pals.size():
		await bouncer.eject(casino, pals[i], i == 0, false)
		_toss(pals[i], player._beside(landing, landing + out, i))
		await get_tree().create_timer(0.45).timeout
	await bouncer.eject(casino, player, pals.is_empty())
	bouncer.go_home(casino)
	body.rotation.z = 0.0
	player.camera.make_current()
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
	await get_tree().create_timer(0.7).timeout
	for one in pals:
		var up := create_tween()
		up.tween_property(one.model, "rotation:x", 0.0, 0.5).set_delay(0.3 * one.seat).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	for one in players:
		one.set_physics_process(true)
		one.model.rotation.x = 0.0
		one.wear_badge()
	player.set_controls_enabled(true)
	hud.toast("Tu n'as plus une \ue000. Va pêcher !" if pals.is_empty() else "Vous n'avez plus une \ue000. Allez pêcher !")


## Ressort de la pièce, là où le lapin était entré, tourné vers « toward ».
func leave_room(toward := CASINO_POS) -> void:
	if not interior or fishing or Transition.busy:
		return
	player.set_controls_enabled(false)
	await Transition.play(func():
		$Sun.shadow_enabled = true
		player.camera.make_current()
		player.set_process_unhandled_input(true)
		player.arrive(_outside, toward)
		interior.queue_free()
		interior = null
		hud.show()
		if Music.mode == Music.Mode.CASINO:
			Music.resume_game())
	player.set_controls_enabled(true)
