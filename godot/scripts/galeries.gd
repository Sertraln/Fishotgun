class_name Galeries
extends Cavern
## Une entrée de la Mine. Dessous, un seul labyrinthe pour les quatre (tools/bake_galeries.gd), bâti au-dessus de son vrai
## morceau de montagne : on entre par l'une, on peut ressortir par l'autre. Il y fait noir : on n'y voit qu'en claquant
## des dents (Echo), sauf au pied des quatre puits, où un peu de jour tombe le long de l'échelle.

const PITCH_IN := -14.0

## Les quatre entrées, et la leur : son numéro dans Pays.MOUTHS.
static var gates: Array[Galeries] = []
var which := 0
## La console fait entrer d'où que l'on soit (« test echolocation ») : on ressort alors au même endroit.
static var home := Vector3.INF


static func open(w: Node3D) -> void:
	gates.clear()
	home = Vector3.INF
	for i in Pays.MOUTHS.size():
		var one := Galeries.new()
		one.which = i
		one.name = "Galeries%d" % i
		gates.append(one)
		one.plant(w)


func plant(w: Node3D) -> void:
	title = "Les galeries de la Mine"
	rocks = [Color("7f8aa3"), Color("909bb4"), Color("5c667e")]
	var mouth := Pays.MOUTHS[which]
	position = Vector3(mouth.x, w.ground_height(mouth.x, mouth.y), mouth.y)
	# Les modèles regardent vers -Z, les grottes vers +Z.
	rotation.y = Props.toward(Vector2(mouth.x, mouth.y), Vector2(mouth.z, mouth.w)) + PI
	super(w)
	# À côté du wagon, qui est sur ses rails, droit devant.
	_door.position = Vector3(0, 1, 2.6)
	_door.prompt = "[E]   Descendre dans la Mine"
	_door.interacted.connect(func(_by): _enter())
	doorstep = Vector3(-2.0, 0, 5.2)
	var out := to_global(doorstep)
	doorstep.y = w.ground_height(out.x, out.z) - position.y + 0.1


## L'arche est un modèle (Bourgs).
func _mouth() -> void:
	pass


func _enter() -> void:
	title = "[%s] : claquer des dents" % Game.key_name("clac")
	await super()


func _step_in(room: Node3D) -> void:
	var ahead: Vector2 = room.get_meta("ahead")[which]
	var here := room.to_global(Vector3(position.x + ahead.x * 1.2, 0.1, position.z + ahead.y * 1.2))
	world.player.arrive(here, here + Vector3(ahead.x, 0, ahead.y))
	for one in world.players:
		one.set_view(Vector3(PITCH_IN, one.pivot.rotation_degrees.y, 0))
		# Rien au-delà de la portée du son : ni le bout du labyrinthe, ni le pays, bien plus bas.
		one.camera.far = Echo.RANGE + 16.0
		one.walled = true
	var air: Environment = world.day_night.environment
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK


func _step_out() -> void:
	var fresh: Node = load("res://scenes/player.tscn").instantiate()
	for one in world.players:
		one.camera.far = fresh.get_node("CameraPivot/SpringArm/Camera").far
		one.walled = false
	fresh.free()
	world.day_night.environment.background_mode = Environment.BG_SKY


func _threshold() -> Vector3:
	var back := home if home != Vector3.INF else super()
	home = Vector3.INF
	return back


func _room() -> Node3D:
	var room := Node3D.new()
	room.name = "CaveRoom"
	var rock: Node3D = load("res://assets/models/galeries.scn").instantiate()
	# Chaque face a sa teinte (la couche de roche où elle est taillée), et les plaques de toutes les roches du pays.
	var paint: Material = Props._dyed(Props.stone(Color.WHITE, 0.4))
	for view in rock.get_children():
		if view is MeshInstance3D:
			view.material_override = paint
	room.add_child(rock)
	var decor := Node3D.new()
	decor.name = "Decor"
	room.add_child(decor)
	var sown := Semis.lots("res://assets/models/galeries_semis.scn", 0.0)
	decor.add_child(sown)
	for one in sown.get_children():
		if one.name.begins_with("stala") or one.name.begins_with("argent"):
			# Une concrétion entre la caméra et le lapin s'efface d'un coup.
			one.material_override = Props.shy()
		elif one.name.begins_with("etai"):
			one.material_override = Props.shy(2.6)
		elif one.name.begins_with("Corps_colonne"):
			# Trop grosse pour s'effacer : la caméra passe devant.
			one.collision_layer |= 1
	for row in Game.read_csv("res://assets/data/galeries.csv"):
		Bourgs.stand(decor, row.model, Vector3(float(row.x), 0, float(row.z)), float(row.yaw), float(row.size))
	for one in decor.get_children():
		if one.name.begins_with("par_ici") or one.name.begins_with("argent") or one.name.begins_with("lampe_mine"):
			one.get_child(0).material_override = Props.shy()
	# Les lampes des taupes sont éteintes : quelqu'un les rallumera.
	for light: OmniLight3D in decor.find_children("*", "OmniLight3D", true, false):
		light.visible = false
	_pond(room, decor)
	Taupinambour.furnish(decor)
	var echo := Echo.new()
	echo.decor.assign([rock, decor])
	var wells: Array = rock.get_meta("wells")
	for gate in gates:
		var foot := Vector3(wells[gate.which].x, 0, wells[gate.which].y)
		Props.part(decor, "drum", foot + Vector3.UP * Pays.WELL, Vector3(5.0, 0.1, 5.0), Color("cfe6f5"), true)
		echo.wells.append(Vector3(heart.x, UP, heart.y) + foot)
		var out := Interactable.new()
		out.name = "Exit%d" % gate.which
		out.prompt = "[E]   Remonter au jour"
		out.radius = 1.9
		room.add_child(out)
		out.position = foot + Vector3.UP * 0.6
		out.interacted.connect(func(_by): gate._leave())
	room.add_child(echo)
	room.set_meta("ahead", rock.get_meta("ahead"))
	return room


## Le Lac d'Étain. Sa berge est taillée dans le sol : l'eau passe dessous, et son bord n'est jamais un ovale parfait.
func _pond(room: Node3D, decor: Node3D) -> void:
	var size := Pays.TIN_SIZE * 1.12
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	for i in 40:
		var from := Vector2.from_angle(TAU * i / 40.0)
		var to := Vector2.from_angle(TAU * (i + 1) / 40.0)
		for v: Vector2 in [Vector2.ZERO, from * size, to * size]:
			made.add_vertex(Vector3(v.x, 0, v.y))
		for y: float in [-0.5, 7.0]:
			rim.append(Vector3(Pays.TIN.x + from.x * Pays.TIN_SIZE.x, y, Pays.TIN.y + from.y * Pays.TIN_SIZE.y))
	var surface := MeshInstance3D.new()
	surface.name = "Eau"
	surface.mesh = made.commit()
	surface.material_override = liquid({"tin": true}, size)
	surface.position = Vector3(Pays.TIN.x, -0.16, Pays.TIN.y)
	decor.add_child(surface)
	var hull := ConvexPolygonShape3D.new()
	hull.points = rim
	Props._fit(Props.obstacle(room), hull)
