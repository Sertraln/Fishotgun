extends SceneTree
## Rien n'importe où : aucun bâtiment des nouvelles zones ne trempe, ne penche, ne barre un chemin ni ne touche son
## voisin, et rien de ce qui est semé (tools/bake_semis.gd) ne pousse dans l'eau, sur un chemin ou dans autre chose.
## godot --path godot --script res://tests/decor_run.gd   (avec un affichage : sans lui, les lots semés ne se relisent pas)

## Ceux-là ont le droit d'être sur le chemin, ou les pieds dans l'eau.
const ON_ROAD := ["puits_desert", "rails", "wagon", "wagon_vide", "mine_entree"]
const WET := ["ponton_epices", "ponton_glace"]
const TRACK := ["rails", "wagon", "wagon_vide", "mine_entree"]
var wrong := 0


func _initialize() -> void:
	run.call_deferred()


func bad(copy: String) -> void:
	wrong += 1
	print("DECOR ", copy)


## Niveau de l'eau à sec ou non : le lac de la table, ou la mer.
static func water(p: Vector2) -> float:
	if Volcano.high(p.x, p.y):
		return Volcano.LEVEL
	var pool := Pays.lake(p.x, p.y)
	return Pays.level(pool) if pool else Glacier.LEVEL if Glacier.frozen(p.x, p.y) else -1.0 / 3.0


func run() -> void:
	var plots := Bourgs.plots()
	for i in plots.size():
		var plot: Array = plots[i]
		var model: String = plot[3]
		var half: Vector2 = plot[2]
		var low := INF
		var high := -INF
		var wear := 0.0
		var soaked := 0
		var arch := model.begins_with("arche")
		var steps := Vector2i(half.ceil()).clamp(Vector2i.ONE * 2, Vector2i.ONE * 12)
		for a in range(-steps.x, steps.x + 1):
			for b in range(-steps.y, steps.y + 1):
				# Une arche ne pose que ses deux piliers ; les branches d'un palmier ne touchent pas le sol.
				if arch and (absi(a) < steps.x or absf(b) > 1) or model == "palmier" and Vector2(a, b).length() > 1.5:
					continue
				var p: Vector2 = plot[0] + (Vector2(a, b) / Vector2(steps) * half).rotated(-plot[1])
				var h := Pays.height(p.x, p.y)
				low = minf(low, h)
				high = maxf(high, h)
				if Trails.worn(p.x, p.y) > 0.45:
					wear += 1.0
				if h < water(p) + 0.15:
					soaked += 1
		var place := "%s en (%.1f, %.1f)" % [model, plot[0].x, plot[0].y]
		if soaked and model not in WET:
			bad("%s : %d points dans l'eau" % [place, soaked])
		if high - low > (4.0 if model in WET else 20.0 if model == "mine_entree" else 0.32 + 0.11 * half.length()):
			bad("%s : pente, de %.2f à %.2f" % [place, low, high])
		if wear and model not in ON_ROAD:
			bad("%s : %d points sur un chemin" % [place, wear])
		for j in i:
			if (model in TRACK and plots[j][3] in TRACK) or not touch(plot, plots[j], 0.15):
				continue
			bad("%s touche %s en (%.1f, %.1f)" % [place, plots[j][3], plots[j][0].x, plots[j][0].y])
	_roads()
	await _planted()
	print("DECOR RUN OK" if wrong == 0 else "DECOR RUN : %d erreurs" % wrong)
	quit(1 if wrong else 0)


## Un lapin monte toutes les pentes des chemins et des rampes sans sauter.
func _roads() -> void:
	var lines: Array = [Volcano.RAMP, Volcano.NORTH_RAMP, Volcano.COLD_RAMP, Volcano.FROST_RAMP, Volcano.DEEP_RAMP]
	for road: Array in Pays.ROADS:
		lines.append(Pays.soften(road[1]))
	for line: PackedVector2Array in lines:
		for i in line.size() - 1:
			var way := (line[i + 1] - line[i]).normalized()
			for k in maxi(1, int(line[i].distance_to(line[i + 1]) * 2.0)):
				var p := line[i] + way * k * 0.5
				var step := absf(Pays.height(p.x + way.x, p.y + way.y) - Pays.height(p.x, p.y))
				if step > 0.75:
					bad("chemin trop raide en (%.1f, %.1f) : %.2f m d'un pas" % [p.x, p.y, step])


## Tout ce qui pousse ou traîne dans le vrai monde, un par un.
func _planted() -> void:
	var game: Node = root.get_node("Game")
	game.profile = "user://photo_decor.cfg"
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	# [où, rayon qui touche le sol, ce que c'est] ; un rayon nul : de l'herbe, qui peut se mêler au reste.
	var things := []
	var add := func(p: Vector3, r: float, title: String) -> void: things.append([Vector2(p.x, p.z), r, title])
	var solid := {}
	for list: Array in load("res://tools/bake_semis.gd").CROPS.values():
		for crop: Array in list:
			solid[crop[0]] = crop[5]
	for view in world.get_node("Semis").find_children("*", "MultiMeshInstance3D", true, false):
		var model := String(view.name).rsplit("_", true, 2)[0]
		for i in view.multimesh.instance_count:
			var pose: Transform3D = view.multimesh.get_instance_transform(i)
			add.call(pose.origin, float(solid.get(model, 0.0)) * pose.basis.get_scale().x, model)
	for woods: String in ["Trees", "Groves", "Semis/Sapins"]:
		for t: Node3D in world.get_node(woods).get_children():
			add.call(t.global_position, 0.55, woods)
	# Les troncs et les blocs de volcano.gd, contre ce qui est semé autour.
	for title: String in ["BurntTrees", "Basalt"]:
		var many: MultiMesh = world.find_child(title, true, false).multimesh
		for i in many.instance_count:
			var pose := many.get_instance_transform(i)
			if pose.origin.y > 0.5 and title == "BurntTrees" or pose.basis.get_scale().x < 1.3:
				add.call(pose.origin, 0.45, title)
	for one: Dictionary in load("res://scripts/curios.gd").LIST:
		if not one.get("peak", false):
			add.call(world._nearest_land(one.pos), 0.6, "clin d'œil " + one.id)
	for stop: Node3D in world.bus_stops:
		add.call(stop.global_position, 1.8, "arrêt " + stop.id)
	for bank: Node3D in world.banks:
		add.call(bank.global_position, 0.8, "berge")
	print("%d choses plantées" % things.size())
	var cells := {}
	var plots := Bourgs.plots()
	var push: Array = load("res://scripts/contes/sable.gd").ROAD
	for i in things.size():
		var p: Vector2 = things[i][0]
		var r: float = things[i][1]
		var title: String = things[i][2]
		var place := "%s en (%.1f, %.1f)" % [title, p.x, p.y]
		if title != "berge" and not title in ["roseaux", "nenuphar", "nenuphar_fleur"] and Pays.height(p.x, p.y) < water(p) + 0.05:
			bad(place + " : dans l'eau")
		if Trails.worn(p.x, p.y) > 0.6 and title != "berge" and not title.begins_with("arrêt") and not title.begins_with("clin"):
			bad(place + " : sur un chemin")
		for plot: Array in plots:
			if absf(plot[0].x - p.x) < 14.0 and absf(plot[0].y - p.y) < 14.0 and Bourgs.gap(p, plot) < r + 0.05:
				bad("%s : dans %s" % [place, plot[3]])
		if r == 0.0:
			continue
		for k in push.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, push[k], push[k + 1]).distance_to(p) < r + 1.2:
				bad(place + " : sur le trajet du piment")
		var cell := Vector2i((p / 5.0).floor())
		for x in range(-1, 2):
			for z in range(-1, 2):
				for j: int in cells.get(cell + Vector2i(x, z), []):
					if p.distance_to(things[j][0]) < r + things[j][1]:
						bad("%s : dans %s" % [place, things[j][2]])
		cells.get_or_add(cell, []).append(i)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://photo_decor.cfg"))


## Deux rectangles tournés se touchent-ils, à « room » mètres près ? (axes séparateurs)
static func touch(a: Array, b: Array, room: float) -> bool:
	for yaw: float in [a[1], b[1]]:
		for axis: Vector2 in [Vector2.RIGHT.rotated(-yaw), Vector2.DOWN.rotated(-yaw)]:
			var reach := room
			for one: Array in [a, b]:
				reach += absf(axis.dot(Vector2.RIGHT.rotated(-one[1]))) * one[2].x + absf(axis.dot(Vector2.DOWN.rotated(-one[1]))) * one[2].y
			if absf(axis.dot(b[0] - a[0])) > reach:
				return false
	return true
