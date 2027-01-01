extends "res://tools/objets.gd"
## Assemble les armes : le modèle de tools/armes.py, ses effets et ses gestes, dans une scène d'assets/armes que l'on
## retouche ensuite dans l'éditeur ; « _max » est la version du niveau 7. ATTENTION : relancer ce script écrase ces
## retouches ; donner les noms des armes à refaire :
## godot --headless --path . --script res://tools/armes.gd -- lance arc_max
## Le repère est celui du fusil du lapin : canon vers -Y, dessus vers -Z. Gestes : « bande » (prête à tirer), « tir ».
## Scripts : Weapons.dress, Weapons.play.


## Le bout du canon : le tir en part (Weapons.mouth).
const MOUTH := {"lance": Vector3(0, -3.6, 0), "arc": Vector3(0, -3.0, -0.43), "pistolet": Vector3(0, -1.95, -0.05), "harpon": Vector3(0, -3.3, 0.27), "huitre": Vector3(0, -2.2, -0.12), "fusil": Vector3(0, -2.88, -0.14)}


func _initialize() -> void:
	var wanted := OS.get_cmdline_user_args()
	for id: String in ["lance", "arc", "pistolet", "harpon", "huitre", "fusil"]:
		for top: bool in [false, true]:
			var file := id + ("_max" if top else "")
			if not (wanted.is_empty() or file in wanted) or not FileAccess.file_exists("res://assets/models/armes/%s.glb" % file):
				continue
			_made = Node3D.new()
			_made.name = file.to_pascal_case()
			var model: Node3D = (load("res://assets/models/armes/%s.glb" % file) as PackedScene).instantiate()
			model.name = "Modele"
			_made.add_child(model)
			var mouth := Marker3D.new()
			mouth.name = "Bouche"
			mouth.position = MOUTH[id]
			_made.add_child(mouth)
			call("_" + id, top)
			for node: Node in _made.find_children("*", "", true, false):
				if node.owner == null:
					node.owner = _made
			var packed := PackedScene.new()
			packed.pack(_made)
			print("%s : %s" % [file, error_string(ResourceSaver.save(packed, "res://assets/armes/%s.tscn" % file))])
			_made.free()
	quit()


## Un geste joué une fois, à la demande.
func _act(name: String, long: float, moves: Dictionary, soft := -1.7) -> void:
	_loop(name, long, moves, soft)
	var player := _made.get_node("Vie") as AnimationPlayer
	player.autoplay = ""
	player.get_animation(name).loop_mode = Animation.LOOP_NONE


## Une place comptée le long du canon, de côté, et vers le haut.
func _at(ahead: float, high := 0.0, side := 0.0) -> Vector3:
	return Vector3(side, -ahead, -high)


func _lance(top: bool) -> void:
	if not top:
		return
	# Un éclat de temps en temps sur la peau blanche et l'or.
	_specks("Eclats", _at(1.9), 3, 1.6, 0.30, 3, [Color("ffffff"), Color("ffe9a0"), Color("ffffff")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
		"emission_box_extents": Vector3(0.6, 1.2, 0.6), "initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})


func _arc(top: bool) -> void:
	const PULL := 1.0
	var cords: Array = [_made.get_node("Modele/CordeH"), _made.get_node("Modele/CordeB")]
	var home: Vector3 = _made.get_node("Modele/Fleche").position
	var rest := {}
	var drawn := {}
	for i in 2:
		var cord := "Modele/" + String(cords[i].name)
		var a := Vector2(home.y - cords[i].position.y, home.z - cords[i].position.z)
		var b := a + Vector2(PULL, 0)
		rest[cord + ":rotation"] = Vector3.ZERO
		rest[cord + ":scale"] = Vector3.ONE
		# Tourner autour de X mène de Y vers Z.
		drawn[cord + ":rotation"] = Vector3(a.angle_to(b), 0, 0)
		drawn[cord + ":scale"] = Vector3(1, 1, b.length() / a.length())
	rest["Modele/Fleche:position"] = home
	drawn["Modele/Fleche:position"] = home + Vector3(0, PULL, 0)
	var pull := {}
	var shot := {}
	for path: String in rest:
		pull[path] = [[0.0, rest[path]], [0.30, drawn[path]]]
		if path.contains("Corde"):
			# Elle claque, dépasse, vibre et s'arrête ; puis on encoche la suivante.
			var back: Variant = rest[path].lerp(drawn[path], -0.13)
			shot[path] = [[0.0, drawn[path]], [0.04, back], [0.09, rest[path].lerp(drawn[path], 0.06)], [0.14, rest[path].lerp(drawn[path], -0.03)], [0.20, rest[path]], [0.62, rest[path]], [0.95, drawn[path]]]
	shot["Modele/Fleche:position"] = [[0.0, drawn["Modele/Fleche:position"]], [0.04, home + _at(5.0)], [0.40, home + _at(0.5)], [0.58, home], [0.62, home], [0.95, drawn["Modele/Fleche:position"]]]
	shot["Modele/Fleche:visible"] = [[0.0, true], [0.04, false], [0.42, true]]
	_act("bande", 0.30, pull)
	_act("tir", 0.95, shot)
	if top:
		_specks("Etoiles", _at(0.4), 5, 2.0, 0.26, 3, [Color("e0fff0"), Color("8affd0"), Color("c9a0ff")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
			"emission_box_extents": Vector3(0.35, 0.7, 2.0), "initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})



func _pistolet(top: bool) -> void:
	if not top:
		return
	# La cuve bout tout doucement.
	_specks("Bulles", _at(-0.1, 1.32), 5, 2.4, 0.20, 1, [Color("d8ff7a"), Color("b9f23c"), Color("7ad02a", 0.0)], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
		"emission_box_extents": Vector3(0.1, 0.4, 0.05), "direction": Vector3(0, 0.2, -1), "initial_velocity_min": 0.18, "initial_velocity_max": 0.34, "scale_amount_curve": _swell(0.5)})
	_halo(_at(-0.14, 1.05), 1.7, Color("9be02a"), 0.35)


func _harpon(top: bool) -> void:
	# Le harpon part avec sa corde, puis le moulinet le ramène entre les dents.
	var home: Vector3 = _made.get_node("Modele/Harpon").position
	_act("tir", 0.85, {"Modele/Harpon:position": [[0.0, home], [0.03, home + _at(1.2)], [0.55, home + _at(1.6)], [0.78, home + _at(-0.12)], [0.85, home]],
		"Modele/Harpon:visible": [[0.0, true], [0.03, false], [0.55, true]]})
	if not top:
		return
	# Une petite flamme froide à chaque ouïe.
	for s: float in [-1.0, 1.0]:
		_panel("Feu" + ("G" if s < 0 else "D"), "flamme", _at(-0.75, 0.35, 0.62 * s), Vector2(0.5, 0.75), {"eyes": 0.0, "phase": s, "grain": 13.0,
			"cold": Color("1f6a7a"), "warm": Color("38b8a8"), "bright": Color("8affd8"), "heart": Color("f0fffa")})
	_specks("Ames", _at(-0.3, 0.9), 5, 2.4, 0.12, 0, [Color("e0fff2"), Color("8affd8"), Color("3ab8a0", 0.0)], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
		"emission_box_extents": Vector3(0.5, 0.9, 0.1), "direction": Vector3(0, 0.3, -1), "initial_velocity_min": 0.15, "initial_velocity_max": 0.35, "scale_amount_curve": _swell(0.3)})


func _huitre(top: bool) -> void:
	# Une rafale (BaitHunt.SALVO, douze perles) : un cran par perle, puis le moteur s'essouffle.
	var step: float = TAU / (8 if top else 6)
	_act("tir", 1.0, {"Modele/Canons:rotation": [[0.0, Vector3.ZERO], [0.48, Vector3(0, step * 12.0, 0)], [1.0, Vector3(0, step * 16.0, 0)]]}, 1.0)
	if top:
		_specks("Eclats", _at(0.2, 0.75), 4, 2.0, 0.30, 3, [Color("ffffff"), Color("ffd8f0"), Color("a8f0e0")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
			"emission_box_extents": Vector3(0.8, 1.0, 0.25), "initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})


func _fusil(top: bool) -> void:
	if not top:
		return
	_halo(_at(2.40, 0.54), 1.1, Color("ffc84a"), 0.55)
	_specks("Paillettes", _at(-0.2, 0.3), 6, 2.0, 0.26, 3, [Color("fffbe0"), Color("ffe06a"), Color("ff9a3d")], {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX,
		"emission_box_extents": Vector3(0.6, 1.8, 0.7), "initial_velocity_max": 0.0, "scale_amount_curve": _swell(0.4)})
