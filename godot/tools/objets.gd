extends SceneTree
## Assemble les objets de l'histoire : le modèle de tools/objets.py, plus ses effets et ce qui bouge, dans une scène
## d'assets/objets que l'on retouche ensuite dans l'éditeur. ATTENTION : relancer ce script écrase ces retouches ; donner
## les noms des objets à refaire :
## godot --headless --path . --script res://tools/objets.gd -- braise plume
## Un nœud du groupe « effet » ne compte pas dans la taille de l'objet (obtained.gd, ink.gd).

const EMBER := [Color("fff3b0"), Color("ffc84a"), Color("ff7a2a"), Color("8a2a2a")]

var _made: Node3D
var _loops: AnimationLibrary


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	for item: String in ["disquette", "disquette_6", "cle_scarabees", "coeur_lave", "ecailles_roc", "cuir_murene", "braise", "plume", "demi_echarpe", "demi_echarpe_2", "cle_phare", "souffle", "bottes_cire", "lanterne", "casque",
			"cloche", "cle_sardine", "foulard", "gps", "piece", "statuette_rouge", "statuette_bleue", "statuette_jaune"]:
		if wanted.is_empty() or item in wanted:
			_made = Node3D.new()
			_made.name = item.to_pascal_case()
			call("_" + item)
			for node: Node in _made.find_children("*", "", true, false):
				if node.owner == null:
					node.owner = _made
			var packed := PackedScene.new()
			packed.pack(_made)
			var err := ResourceSaver.save(packed, "res://assets/objets/%s.tscn" % item)
			print("%s : %s" % [item, error_string(err)])
			_made.free()
	quit()


# --- Les pièces ---------------------------------------------------------------------------------

func _model(file: String, name := "Modele") -> Node3D:
	var made: Node3D = (load("res://assets/models/objets/%s.glb" % file) as PackedScene).instantiate()
	made.name = name
	_made.add_child(made)
	made.owner = _made
	return made


## Un panneau dessiné par un shader : une flamme, une lueur, une brume.
func _panel(name: String, shader: String, at: Vector3, size: Vector2, look := {}, foot := false) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = name
	var quad := QuadMesh.new()
	quad.size = size
	if foot:
		quad.center_offset.y = size.y / 2.0
	view.mesh = quad
	_effect(view, shader, look)
	view.position = at
	return view


func _effect(view: MeshInstance3D, shader: String, look := {}) -> void:
	view.material_override = _paint(shader, look)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 2.0
	view.add_to_group("effet", true)
	_made.add_child(view)


func _paint(shader: String, look := {}) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/%s.gdshader" % shader)
	for key: String in look:
		paint.set_shader_parameter(key, look[key])
	return paint


## Des particules dessinées (shaders/grain.gdshader), qui tournent et rapetissent avec l'objet.
func _specks(name: String, at: Vector3, count: int, life: float, size: float, shape: int, tints: Array, look := {}) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.name = name
	made.position = at
	made.amount = count
	made.lifetime = life
	made.preprocess = life
	made.local_coords = true
	made.gravity = Vector3.ZERO
	made.direction = Vector3.UP
	made.spread = 25.0
	made.scale_amount_min = 0.55
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = _paint("grain", {"shape": shape})
	made.mesh = quad
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(range(tints.size()).map(func(i: int) -> float: return float(i) / maxi(1, tints.size() - 1)))
	ramp.colors = PackedColorArray(tints)
	made.color_ramp = ramp
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for key: String in look:
		made.set(key, look[key])
	made.add_to_group("effet", true)
	_made.add_child(made)
	return made


## De rien à plein, puis à rien.
func _swell(top := 0.25) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 0))
	c.add_point(Vector2(top, 1))
	c.add_point(Vector2(1, 0))
	return c


func _halo(at: Vector3, size: float, tint: Color, strength := 0.5, pulse := 0.0) -> MeshInstance3D:
	return _panel("Halo", "halo", at, Vector2.ONE * size, {"tint": tint, "strength": strength, "pulse": pulse, "back": size * 0.35})


func _word(name: String, copy: String, at: Vector3, high: float, tint: Color, front := true) -> Label3D:
	var l := Label3D.new()
	l.name = name
	l.font = load("res://assets/font/FishoFont.ttf")
	l.text = copy
	l.font_size = 64
	l.pixel_size = high / 64.0
	l.modulate = tint
	l.outline_size = 0
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.position = at
	if front:
		l.rotation.y = PI
	_made.add_child(l)
	return l


## Un mouvement en boucle : { "nœud:propriété": [[instant, valeur], …] }.
func _loop(name: String, long: float, moves: Dictionary, soft := -1.7) -> void:
	var player := _made.get_node_or_null("Vie") as AnimationPlayer
	if not player:
		player = AnimationPlayer.new()
		player.name = "Vie"
		_made.add_child(player)
		_loops = AnimationLibrary.new()
		player.add_animation_library("", _loops)
	var anim := Animation.new()
	anim.length = long
	anim.loop_mode = Animation.LOOP_LINEAR
	for path: String in moves:
		var k := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(k, path)
		for key: Array in moves[path]:
			# Départ et arrivée en douceur entre deux poses.
			anim.track_insert_key(k, key[0], key[1], soft)
	_loops.add_animation(name, anim)
	player.autoplay = name


# --- Les objets -----------------------------------------------------------------------------------

func _disk(file: String, tints: Array) -> void:
	_model(file)
	# Le volet claque : le disque se montre, et un peu de ce qu'il garde s'échappe.
	_loop("volet", 3.2, {"Modele/Volet:position": [[0.0, Vector3.ZERO], [1.5, Vector3.ZERO], [1.62, Vector3(-0.112, 0, 0)], [2.75, Vector3(-0.112, 0, 0)], [2.84, Vector3(0.006, 0, 0)], [2.9, Vector3.ZERO], [3.2, Vector3.ZERO]],
		"Modele:rotation": [[0.0, Vector3.ZERO], [1.58, Vector3.ZERO], [1.68, Vector3(0, 0, 0.035)], [1.82, Vector3.ZERO], [2.80, Vector3.ZERO], [2.88, Vector3(0, 0, -0.045)], [3.05, Vector3.ZERO], [3.2, Vector3.ZERO]]})
	_specks("Souvenirs", Vector3(0, 0.40, 0), 9, 1.8, 0.050, 0, tints, {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.18, 0.03, 0.05),
		"initial_velocity_min": 0.12, "initial_velocity_max": 0.30, "spread": 18.0, "scale_amount_curve": _swell(0.15)})


func _disquette() -> void:
	_disk("disquette", [Color("fff6d0"), Color("8fd0ff"), Color("6b93d6", 0.0)])
	_word("Mots", "Pour mes petits", Vector3(0.018, 0.021, -0.0462), 0.068, Color("fff6e2"))
	_word("Numero", "N° 1", Vector3(0.24, -0.105, -0.0462), 0.082, Color("2f3f7a"))


func _disquette_6() -> void:
	_disk("disquette_6", [Color("ffffff"), Color("d08aff"), Color("8d3ac4", 0.0)])


func _cle_scarabees() -> void:
	_model("cle_scarabees")
	_halo(Vector3(0, 0.735, 0), 0.72, Color("ff8a2e"), 0.55)
	_specks("Braises", Vector3(0, 0.76, 0), 7, 1.3, 0.040, 0, EMBER, {"initial_velocity_min": 0.10, "initial_velocity_max": 0.26, "scale_amount_curve": _swell(0.1),
		"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.05})
	# Il ouvre ses élytres, bat des ailes, et se referme.
	var moves := {}
	for s: float in [-1.0, 1.0]:
		var tag := "D" if s < 0 else "G"
		var wide := Vector3(-0.34, s * -0.35, s * 0.98)
		moves["Modele/Aile%s:rotation" % tag] = [[0.0, Vector3.ZERO], [1.6, Vector3.ZERO], [1.75, wide * -0.06], [2.05, wide * 1.08], [2.2, wide], [3.5, wide], [3.72, wide * -0.04], [3.82, Vector3.ZERO], [4.4, Vector3.ZERO]]
		var veil: Array = [[0.0, Vector3.ZERO], [2.0, Vector3.ZERO]]
		for k in 14:
			veil.append([2.15 + 0.09 * k, Vector3(-0.12, s * (0.30 if k % 2 else -0.45), s * (0.98 if k % 2 else 0.62))])
		veil.append_array([[3.55, Vector3.ZERO], [4.4, Vector3.ZERO]])
		moves["Modele/Voile%s:rotation" % tag] = veil
		moves["Modele/Voile%s:scale" % tag] = [[0.0, Vector3.ONE], [2.0, Vector3.ONE], [2.2, Vector3(1.25, 1.45, 1)], [3.4, Vector3(1.25, 1.45, 1)], [3.55, Vector3.ONE], [4.4, Vector3.ONE]]
	moves["Modele:position"] = [[0.0, Vector3.ZERO], [2.0, Vector3.ZERO], [2.35, Vector3(0, 0.055, 0)], [2.75, Vector3(0, 0.035, 0)], [3.2, Vector3(0, 0.055, 0)], [3.8, Vector3(0, -0.01, 0)], [4.0, Vector3.ZERO], [4.4, Vector3.ZERO]]
	_loop("envol", 4.4, moves)


func _coeur_lave() -> void:
	_model("coeur_lave")
	_halo(Vector3.ZERO, 2.2, Color("ff5a1e"), 0.42, 0.9)
	for k in 2:
		var mouth: Vector3 = [Vector3(-0.225, 0.52, -0.05), Vector3(0.28, 0.60, 0.06)][k]
		_specks("Jet%d" % (k + 1), mouth, 10, 0.9, 0.055, 0, EMBER, {"initial_velocity_min": 0.45, "initial_velocity_max": 0.95, "gravity": Vector3(0, -0.9, 0),
			"direction": Vector3([-0.5, 0.6][k], 1, 0), "spread": 16.0, "scale_amount_curve": _swell(0.1)})
		_specks("Fumee%d" % (k + 1), mouth + Vector3.UP * 0.05, 4, 1.7, 0.17, 6, [Color("5a4456", 0.9), Color("7c6470", 0.6), Color("9a8690", 0.0)],
			{"initial_velocity_min": 0.22, "initial_velocity_max": 0.36, "spread": 14.0, "scale_amount_curve": _swell(0.5)})
	_specks("Etincelles", Vector3.ZERO, 16, 1.5, 0.040, 0, EMBER, {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE, "emission_sphere_radius": 0.44,
		"initial_velocity_min": 0.10, "initial_velocity_max": 0.32, "gravity": Vector3(0, 0.25, 0), "spread": 50.0, "scale_amount_curve": _swell(0.15)})
	# Il perd des gouttes de lave.
	_specks("Gouttes", Vector3(0, -0.46, 0), 3, 1.1, 0.080, 2, [Color("ffd45d"), Color("ff8a2e"), Color("c9402a", 0.3)], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE,
		"emission_sphere_radius": 0.10, "initial_velocity_max": 0.0, "gravity": Vector3(0, -0.85, 0)})


func _ecailles_roc() -> void:
	_model("ecailles_roc")
	_specks("Poussiere", Vector3(0, 0.12, 0), 6, 1.9, 0.10, 6, [Color("9fb4b4", 0.8), Color("849a9c", 0.5), Color("849a9c", 0.0)], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_RING,
		"emission_ring_radius": 0.55, "emission_ring_inner_radius": 0.40, "emission_ring_height": 0.05, "emission_ring_axis": Vector3.UP, "initial_velocity_min": 0.04, "initial_velocity_max": 0.12, "scale_amount_curve": _swell(0.4)})
	_specks("Eclats", Vector3(0, 0.12, 0), 5, 1.2, 0.13, 3, [Color("dff4f4"), Color("ffd45d")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE, "emission_sphere_radius": 0.46,
		"initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})


func _cuir_murene() -> void:
	_model("cuir_murene")
	# « Il sent le barbecue. »
	_specks("Fumet", Vector3(0, 0.30, 0), 7, 2.2, 0.13, 6, [Color("e8dcd0", 0.8), Color("cbbab2", 0.5), Color("cbbab2", 0.0)], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
		"emission_box_extents": Vector3(0.42, 0.02, 0.05), "initial_velocity_min": 0.10, "initial_velocity_max": 0.24, "spread": 12.0, "scale_amount_curve": _swell(0.45)})
	_specks("Cendres", Vector3(0, -0.05, 0), 6, 1.6, 0.034, 0, EMBER, {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.45, 0.3, 0.06),
		"initial_velocity_min": 0.08, "initial_velocity_max": 0.22, "scale_amount_curve": _swell(0.2)})


func _braise() -> void:
	_model("braise")
	_halo(Vector3(0, 0.02, 0), 1.9, Color("ff6a1e"), 0.50)
	_panel("Flamme", "flamme", Vector3(0, -0.33, 0), Vector2(1.02, 0.80), {}, true)
	# Les langues qu'elle passe entre les barreaux, devant la cage.
	_panel("Langue", "flamme", Vector3(0, -0.20, 0), Vector2(0.30, 0.42), {"eyes": 0.0, "phase": 3.0, "ahead": 0.36, "grain": 22.0}, true)
	_specks("Etincelles", Vector3(0, 0.05, 0), 18, 1.2, 0.040, 0, EMBER, {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.26,
		"initial_velocity_min": 0.35, "initial_velocity_max": 0.85, "spread": 32.0, "scale_amount_curve": _swell(0.1)})
	_specks("Fumee", Vector3(0, 0.50, 0), 4, 1.8, 0.14, 6, [Color("6a5560", 0.8), Color("8a7480", 0.45), Color("8a7480", 0.0)], {"initial_velocity_min": 0.16, "initial_velocity_max": 0.28, "scale_amount_curve": _swell(0.5)})
	# Elle se jette à gauche, à droite, puis d'un bond vers le haut ; la cage encaisse.
	var push := "Flamme:material_override:shader_parameter/lunge"
	_loop("evasion", 5.2, {
		push: [[0.0, 0.0], [0.5, 0.25], [0.68, -1.0], [1.05, -0.75], [1.5, 0.15], [1.9, -0.30], [2.08, 1.0], [2.5, 0.80], [3.0, 0.0], [5.2, 0.0]],
		"Flamme:material_override:shader_parameter/leap": [[0.0, 0.0], [3.2, 0.0], [3.55, -0.9], [3.72, 1.0], [4.15, 0.6], [4.6, 0.0], [5.2, 0.0]],
		"Flamme:material_override:shader_parameter/look": [[0.0, Vector2.ZERO], [0.4, Vector2(-1, 0)], [1.2, Vector2(-1, 0)], [1.8, Vector2(1, 0)], [2.7, Vector2(1, 0)], [3.3, Vector2(0, 1)], [4.3, Vector2(0, 1)], [4.8, Vector2.ZERO], [5.2, Vector2.ZERO]],
		"Langue:material_override:shader_parameter/aside": [[0.0, -0.21], [1.5, -0.21], [1.9, 0.21], [5.0, 0.21], [5.2, -0.21]],
		"Langue:scale": [[0.0, Vector3(1, 0.01, 1)], [0.62, Vector3(1, 0.01, 1)], [0.80, Vector3(1, 1.05, 1)], [1.10, Vector3(1, 0.7, 1)], [1.35, Vector3(1, 0.01, 1)], [2.02, Vector3(1, 0.01, 1)], [2.2, Vector3(1, 1.15, 1)], [2.55, Vector3(1, 0.7, 1)], [2.85, Vector3(1, 0.01, 1)], [5.2, Vector3(1, 0.01, 1)]],
		"Modele:rotation": [[0.0, Vector3.ZERO], [0.66, Vector3.ZERO], [0.76, Vector3(0, 0, 0.13)], [0.95, Vector3(0, 0, -0.05)], [1.15, Vector3(0, 0, 0.02)], [1.4, Vector3.ZERO], [2.06, Vector3.ZERO], [2.16, Vector3(0, 0, -0.15)], [2.36, Vector3(0, 0, 0.06)], [2.6, Vector3(0, 0, -0.02)], [2.8, Vector3.ZERO], [5.2, Vector3.ZERO]],
		"Modele:position": [[0.0, Vector3.ZERO], [3.70, Vector3.ZERO], [3.80, Vector3(0, 0.075, 0)], [3.98, Vector3(0, -0.012, 0)], [4.1, Vector3(0, 0.015, 0)], [4.25, Vector3.ZERO], [5.2, Vector3.ZERO]]})


func _plume() -> void:
	_model("plume")
	_halo(Vector3(0, 0.12, 0), 1.5, Color("ff8a2a"), 0.26)
	# Elle brûle sans se consumer, tout doucement : trois flammèches au bord, quelques braises.
	for k in 3:
		var side := -1.0 if k % 2 else 1.0
		var t := 0.15 + k / 2.4
		_panel("Flammeche%d" % (k + 1), "flamme", Vector3(side * lerpf(0.31, 0.05, t), lerpf(-0.10, 0.60, t), -0.02), Vector2(0.17, lerpf(0.20, 0.30, t)), {"eyes": 0.0, "phase": k * 1.7, "grain": 15.0,
			"cold": Color("cf4a30"), "warm": Color("ef7a34"), "bright": Color("ffc94e"), "heart": Color("fff0a8")}, true)
	_specks("Braises", Vector3(0, 0.05, 0), 7, 2.4, 0.044, 0, [Color("fff6c8"), Color("ffd257"), Color("ff8a2e"), Color("a5313a")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
		"emission_box_extents": Vector3(0.24, 0.42, 0.05), "initial_velocity_min": 0.10, "initial_velocity_max": 0.24, "scale_amount_curve": _swell(0.12)})
	_specks("Etoiles", Vector3(0, 0.15, 0), 2, 1.8, 0.16, 3, [Color("fff3b0"), Color("ffd257")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.30, 0.42, 0.06),
		"initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})


func _demi_echarpe_2() -> void:
	# L'autre moitié, celle de la plonge : au chaud, sans neige.
	_model("demi_echarpe_2")


func _demi_echarpe() -> void:
	_model("demi_echarpe")
	# Le vent de la Banquise ne l'a jamais lâchée.
	_specks("Neige", Vector3(0.1, 0.05, 0), 10, 2.4, 0.075, 4, [Color("ffffff"), Color("d4f0ff")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.95, 0.30, 0.18),
		"direction": Vector3(-1, -0.25, 0), "initial_velocity_min": 0.12, "initial_velocity_max": 0.28, "gravity": Vector3(0, -0.05, 0), "scale_amount_curve": _swell(0.3)})
	_specks("Peluches", Vector3(0.80, 0.05, 0), 4, 1.8, 0.036, 0, [Color("e06a52"), Color("c8372e"), Color("c8372e", 0.0)], {"direction": Vector3(-1, 0.3, 0), "initial_velocity_min": 0.10,
		"initial_velocity_max": 0.24, "emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.03, 0.14, 0.04)})


func _cle_phare() -> void:
	_model("cle_phare")
	_halo(Vector3(0, 0.335, 0), 1.1, Color("ffd257"), 0.60)
	_panel("Lampe", "halo", Vector3(0, 0.335, 0), Vector2.ONE * 0.24, {"tint": Color("fff0b0"), "strength": 1.6, "grain": 14.0})
	var turn := Node3D.new()
	turn.name = "Feu"
	turn.position = Vector3(0, 0.335, 0)
	_made.add_child(turn)
	for s: float in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		beam.name = "Faisceau" + ("G" if s < 0 else "D")
		var cone := CylinderMesh.new()
		cone.top_radius = 0.045
		cone.bottom_radius = 0.21
		cone.height = 0.95
		cone.radial_segments = 14
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		beam.mesh = cone
		beam.material_override = _paint("faisceau")
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.add_to_group("effet", true)
		turn.add_child(beam)
		beam.transform = Transform3D(Basis(Vector3(0, 0, 1), s * PI / 2.0), Vector3(s * 0.55, 0, 0))
	_loop("ronde", 3.0, {"Feu:rotation": [[0.0, Vector3.ZERO], [1.5, Vector3(0, PI, 0)], [3.0, Vector3(0, TAU, 0)]]}, 1.0)
	_specks("Neige", Vector3(0, 0.15, 0), 8, 2.6, 0.070, 4, [Color("ffffff"), Color("d4f0ff")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.42, 0.5, 0.30),
		"direction": Vector3(0.3, -1, 0), "initial_velocity_min": 0.08, "initial_velocity_max": 0.18, "scale_amount_curve": _swell(0.3)})


func _souffle() -> void:
	_model("souffle")
	_halo(Vector3(0, -0.10, 0), 1.35, Color("6fc4ff"), 0.30)
	_panel("Brume", "brume", Vector3(0, -0.115, 0), Vector2(0.60, 0.60))
	# Trois rubans d'air qui se poursuivent.
	for k in 4:
		var view := MeshInstance3D.new()
		view.name = "Souffle%d" % (k + 1)
		var strip := PlaneMesh.new()
		strip.size = Vector2(0.6, 0.6)
		strip.subdivide_width = 38
		strip.subdivide_depth = 1
		view.mesh = strip
		view.custom_aabb = AABB(Vector3.ONE * -0.45, Vector3.ONE * 0.9)
		_effect(view, "haleine", {"phase": k * 0.25 + 0.03 * k, "radius": [0.25, 0.17, 0.27, 0.11][k], "width": [0.125, 0.095, 0.085, 0.105][k], "turns": [1.4, 1.9, -1.5, 2.2][k], "speed": [0.30, 0.36, 0.26, 0.33][k]})
	_specks("Flocons", Vector3(0, -0.12, 0), 9, 2.0, 0.060, 4, [Color("ffffff"), Color("d4f0ff")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.20,
		"initial_velocity_min": 0.02, "initial_velocity_max": 0.08, "orbit_velocity_min": 0.0, "scale_amount_curve": _swell(0.3)})
	# C'est un ronflement : il fait des Z.
	_specks("Ronflement", Vector3(0, -0.22, 0), 3, 2.7, 0.105, 5, [Color("2f4f9a"), Color("3d63b8")], {"direction": Vector3(0.25, 1, 0), "spread": 14.0, "initial_velocity_min": 0.12, "initial_velocity_max": 0.15,
		"scale_amount_min": 0.7, "scale_amount_curve": _swell(0.75)})
	_specks("Givre", Vector3(0, -0.10, 0), 5, 1.9, 0.12, 6, [Color("ffffff", 0.8), Color("d4f0ff", 0.5), Color("d4f0ff", 0.0)], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_RING, "emission_ring_radius": 0.42,
		"emission_ring_inner_radius": 0.36, "emission_ring_height": 0.5, "emission_ring_axis": Vector3.UP, "direction": Vector3(0, -1, 0), "initial_velocity_min": 0.08, "initial_velocity_max": 0.16, "scale_amount_curve": _swell(0.4)})
	# Il inspire, il souffle : le bouchon se soulève et retombe.
	_loop("ronfle", 2.8, {"Modele/Couvercle:position": [[0.0, Vector3(0, 0.215, 0)], [1.0, Vector3(0, 0.215, 0)], [1.45, Vector3(0, 0.245, 0)], [1.55, Vector3(0, 0.238, 0)], [1.65, Vector3(0, 0.247, 0)], [1.75, Vector3(0, 0.238, 0)], [1.95, Vector3(0, 0.212, 0)], [2.05, Vector3(0, 0.215, 0)], [2.8, Vector3(0, 0.215, 0)]],
		"Modele/Couvercle:rotation": [[0.0, Vector3.ZERO], [1.0, Vector3.ZERO], [1.45, Vector3(0.05, 0, 0.05)], [1.55, Vector3(-0.03, 0, -0.05)], [1.65, Vector3(0.03, 0, 0.04)], [1.75, Vector3(-0.02, 0, -0.03)], [1.95, Vector3.ZERO], [2.8, Vector3.ZERO]],
		"Modele/Couvercle:scale": [[0.0, Vector3.ONE], [1.0, Vector3(1, 0.95, 1)], [1.45, Vector3(0.98, 1.12, 0.98)], [1.95, Vector3(1.03, 0.92, 1.03)], [2.2, Vector3.ONE], [2.8, Vector3.ONE]]})


func _bottes_cire() -> void:
	for s: float in [-1.0, 1.0]:
		var boot := _model("botte_cire", "Botte" + ("G" if s < 0 else "D"))
		boot.position = Vector3(0.245 * s, -0.12, 0.03 * s)
		boot.rotation.y = -0.16 * s
		_specks("Gouttes" + ("G" if s < 0 else "D"), Vector3(0.245 * s, 0.0, 0), 3, 1.3, 0.075, 2, [Color("ffd35e"), Color("f0a028")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_RING, "emission_ring_radius": 0.22,
			"emission_ring_inner_radius": 0.20, "emission_ring_height": 0.1, "emission_ring_axis": Vector3.UP, "initial_velocity_max": 0.0, "gravity": Vector3(0, -0.5, 0), "scale_amount_curve": _swell(0.4)})
	_halo(Vector3(0, -0.02, 0), 1.4, Color("ffb52e"), 0.22)
	_specks("Eclats", Vector3(0, 0.05, 0), 4, 1.2, 0.14, 3, [Color("fffbe0"), Color("ffe28a")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.42, 0.32, 0.25),
		"initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})


func _lanterne() -> void:
	_model("lanterne")
	_halo(Vector3(0, -0.12, 0), 1.8, Color("7ae83a"), 0.42)
	# Le dard goutte dans l'entonnoir : le venin fait des ronds, au même rythme (shaders/venin.gdshader).
	_specks("Dard", Vector3(0, 0.375, 0), 1, 1.4, 0.075, 2, [Color("b8f56a"), Color("8df04a")], {"initial_velocity_max": 0.0, "gravity": Vector3(0, -0.42, 0), "scale_amount_min": 1.0})
	_specks("Bulles", Vector3(0, 0.08, 0), 5, 1.2, 0.055, 1, [Color("b8f56a"), Color("7ed63c")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.10,
		"initial_velocity_min": 0.03, "initial_velocity_max": 0.10, "scale_amount_curve": _swell(0.6)})
	_specks("Vapeur", Vector3(0, 0.34, 0), 6, 1.9, 0.12, 6, [Color("9ff06a", 0.75), Color("6fc84a", 0.45), Color("4a9a3a", 0.0)], {"initial_velocity_min": 0.10, "initial_velocity_max": 0.24, "scale_amount_curve": _swell(0.45),
		"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.10})
	_specks("Lucioles", Vector3(0, -0.05, 0), 9, 2.2, 0.036, 0, [Color("eaffb0"), Color("9ff06a"), Color("4a9a3a")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.42,
		"initial_velocity_min": 0.05, "initial_velocity_max": 0.16, "scale_amount_curve": _swell(0.3)})
	_loop("balance", 3.6, {"Modele:rotation": [[0.0, Vector3(0, 0, 0.035)], [0.9, Vector3.ZERO], [1.8, Vector3(0, 0, -0.035)], [2.7, Vector3.ZERO], [3.6, Vector3(0, 0, 0.035)]]})


func _casque() -> void:
	var made := _model("casque")
	made.scale = Vector3.ONE * 0.86
	made.position.y = -0.30
	(made.find_child("Venin", true, false) as MeshInstance3D).material_override = _paint("venin", {"low": 0.20, "high": 0.62})
	_halo(Vector3(0, 0.03, -0.45), 1.5, Color("7ae83a"), 0.42)
	_specks("Lucioles", Vector3(0, 0.05, -0.55), 7, 2.2, 0.036, 0, [Color("eaffb0"), Color("9ff06a"), Color("4a9a3a")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.30,
		"initial_velocity_min": 0.05, "initial_velocity_max": 0.16, "scale_amount_curve": _swell(0.3)})
	_specks("Eclats", Vector3(0, 0.0, 0), 4, 1.2, 0.12, 3, [Color("fffbe0"), Color("ffe28a")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.50, 0.26, 0.45),
		"initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})


func _cloche() -> void:
	_model("cloche")
	_halo(Vector3(0, 0.0, 0), 2.1, Color("bfe0ff"), 0.22)
	_glints(Vector3(0, 0.05, 0), Vector3(0.44, 0.66, 0.44), [Color("ffffff"), Color("bfe0ff")])
	# Elle sort du Lac d'Étain, et elle goutte encore.
	_specks("Gouttes", Vector3(0, -0.80, 0), 7, 1.0, 0.075, 2, [Color("c8ecff"), Color("7fc4ec")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_RING, "emission_ring_radius": 0.50,
		"emission_ring_inner_radius": 0.46, "emission_ring_height": 0.02, "emission_ring_axis": Vector3.UP, "direction": Vector3.DOWN, "spread": 4.0, "initial_velocity_max": 0.05,
		"gravity": Vector3(0, -1.1, 0), "scale_amount_curve": _swell(0.35)})
	# On la secoue ; elle ne sonne pas.
	_loop("balance", 3.6, {"Modele:rotation": [[0.0, Vector3.ZERO], [0.4, Vector3(0, 0, 0.13)], [1.0, Vector3(0, 0, -0.12)], [1.55, Vector3(0, 0, 0.08)], [2.05, Vector3(0, 0, -0.04)], [2.5, Vector3.ZERO], [3.6, Vector3.ZERO]]})


func _cle_sardine() -> void:
	_model("cle_sardine")
	_halo(Vector3(0, 0.45, 0), 1.5, Color("bfe0ff"), 0.22)
	_glints(Vector3(0, 0.45, 0), Vector3(0.44, 0.24, 0.08), [Color("ffffff"), Color("bfe0ff")])
	_specks("Copeaux", Vector3(0, -0.40, 0), 6, 1.3, 0.045, 3, [Color("fff0b0"), Color("e0a848")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.14,
		"spread": 80.0, "initial_velocity_min": 0.10, "initial_velocity_max": 0.25, "gravity": Vector3(0, -0.5, 0), "scale_amount_curve": _swell(0.2)})
	# On la monte, et on tourne : cran après cran.
	_loop("tourne", 3.2, {"Modele:rotation": [[0.0, Vector3.ZERO], [0.5, Vector3.ZERO], [0.75, Vector3(0, -0.34, 0)], [1.1, Vector3(0, -0.30, 0)], [1.35, Vector3(0, -0.66, 0)], [1.8, Vector3(0, -0.62, 0)], [2.7, Vector3.ZERO], [3.2, Vector3.ZERO]]})


func _foulard() -> void:
	_model("foulard")
	# L'épice s'en échappe à chaque coup de vent.
	_specks("Epice", Vector3(0, -0.05, 0), 20, 1.9, 0.040, 0, [Color("ffe08a"), Color("f0a030"), Color("d9482e"), Color("8c2432")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
		"emission_box_extents": Vector3(0.42, 0.30, 0.16), "direction": Vector3(-1, 0.35, 0), "initial_velocity_min": 0.12, "initial_velocity_max": 0.36, "scale_amount_curve": _swell(0.15)})
	_specks("Bouffees", Vector3(0, -0.15, 0), 4, 1.8, 0.17, 6, [Color("f7c24a", 0.75), Color("e2703a", 0.45), Color("d9482e", 0.0)], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
		"emission_box_extents": Vector3(0.35, 0.22, 0.10), "direction": Vector3(-1, 0.5, 0), "initial_velocity_min": 0.10, "initial_velocity_max": 0.22, "scale_amount_curve": _swell(0.4)})


func _gps() -> void:
	_model("gps")
	_halo(Vector3(0, 0.115, -0.05), 1.7, Color("8df0c0"), 0.20)
	_panel("Voyant", "halo", Vector3(-0.27, 1.0, -0.03), Vector2.ONE * 0.62, {"tint": Color("ffb03a"), "strength": 0.8, "pulse": 1.0})
	# Le bus suit sa route, du village au Terminus, sans fin.
	var on := func(p: Vector2) -> Vector3: return Vector3((0.5 - (p.x + 0.5) / 108.0) * 0.612, 0.115 + (0.5 - (p.y + 0.5) / 132.0) * 0.748, -0.114)
	var route := [Vector2(30, 108), Vector2(30, 92), Vector2(46, 92), Vector2(46, 70), Vector2(70, 70), Vector2(70, 48), Vector2(54, 48), Vector2(54, 28), Vector2(84, 28)]
	var bus := MeshInstance3D.new()
	bus.name = "Bus"
	var dot := SphereMesh.new()
	dot.radius = 0.027
	dot.height = 0.030
	dot.radial_segments = 10
	dot.rings = 5
	bus.mesh = dot
	bus.rotation.x = PI / 2.0
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("ff5a4a")
	bus.material_override = Toon.to_toon(red)
	_made.add_child(bus)
	_panel("Terminus", "halo", on.call(route[-1]) + Vector3(0, 0, -0.01), Vector2.ONE * 0.20, {"tint": Color("ff6a5a"), "strength": 1.7, "pulse": 1.0, "grain": 10.0})
	var way := []
	var now := 0.0
	for i in route.size():
		if i:
			now += (route[i] as Vector2).distance_to(route[i - 1]) / 34.0
		way.append([now, on.call(route[i])])
	way.append([now + 0.9, on.call(route[-1])])
	_loop("trajet", now + 0.95, {"Bus:position": way}, 1.0)


func _piece() -> void:
	_model("piece")
	_halo(Vector3.ZERO, 1.7, Color("ffcf5a"), 0.38, 0.4)
	_glints(Vector3.ZERO, Vector3(0.44, 0.44, 0.10), [Color("ffffff"), Color("ffe08a")])
	_specks("Poussiere", Vector3.ZERO, 10, 1.7, 0.036, 0, [Color("fff3b0"), Color("ffd257"), Color("c98a2c")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(0.50, 0.40, 0.10),
		"initial_velocity_min": 0.10, "initial_velocity_max": 0.26, "scale_amount_curve": _swell(0.2)})


func _statuette_rouge() -> void:
	_mole("statuette_rouge", Color("ffb0a0"))


func _statuette_bleue() -> void:
	_mole("statuette_bleue", Color("b8d4ff"))


func _statuette_jaune() -> void:
	_mole("statuette_jaune", Color("fff0b0"))


func _mole(file: String, tint: Color) -> void:
	_model(file)
	_glints(Vector3(0, 0.62, 0), Vector3(0.30, 0.36, 0.26), [Color("ffffff"), tint], 2)


## Des éclats en étoile qui s'allument çà et là.
func _glints(at: Vector3, reach: Vector3, tints: Array, count := 4) -> void:
	_specks("Eclats", at, count, 1.2, 0.17, 3, tints, {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": reach, "initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})
