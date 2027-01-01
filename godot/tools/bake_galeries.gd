extends SceneTree
## Creuse les galeries de la Mine, sous leur vrai morceau de montagne : un vrai labyrinthe, avec Taupinambour, la Grande
## Boîte, le Lac d'Étain et la porte violette. Le tracé tient dans un « champ » d'un mètre : combien on est loin de la
## paroi. La roche est un vrai volume autour (_depth) : couches qui avancent et reculent, voûte irrégulière, un puits
## de jour à chaque entrée. On en tire la peau, d'un seul tenant (assets/models/galeries.scn), ce qui est posé un par un
## (assets/data/galeries.csv, comme Bourgs.PLACES) et ce qui est semé (assets/models/galeries_semis.scn).
## Les rails mènent de chaque entrée au village, puis à la Grande Boîte : on ne se perd que si on les quitte.
## À relancer si Pays.MOUTHS change, avec un affichage (voir bake_semis.gd), puis réimporter :
## godot --path godot --script res://tools/bake_galeries.gd

const FROM := Vector2i(-48, 146)
const TO := Vector2i(182, 296)
const STEP := 12.0
## Demi-largeur d'une galerie.
const HALF := 3.2
const CHUNK := 24
## Nom, milieu, rayon, hauteur de voûte.
const ROOMS := [["Taupinambour", Vector2(62, 212), 16.5, 10.5], ["Grande Boîte", Vector2(8, 262), 15.0, 9.5], ["Lac d'Étain", Pays.TIN, 19.0, 13.0]]
const DOOR := Vector2(3, 170)
## La grille de la roche, en hauteur : d'où elle part, son pas, ses étages.
const LOW := -0.9
const RISE := 0.6
const ROWS := 32
## Le puits de jour : rayon, et tout en haut.
const SHAFT := 1.9
const SKY := Pays.WELL
## De combien le lapin s'arrête avant la paroi.
const REST := 0.45
## Vu jusqu'à, pour les petites choses.
const SEEN := {"eclats_mine": 20.0, "butte_taupe": 26.0, "stalagmite_b": 26.0, "stalactite_c": 30.0, "stalactite_b": 36.0, "stalagmite_a": 40.0, "argent": 40.0}
const STONES := ["78839c", "6b758e", "8a94ab", "5f6980"]

var wide: int = TO.x - FROM.x + 1
var tall: int = TO.y - FROM.y + 1
var field := PackedFloat32Array()
var rough := FastNoiseLite.new()
var dice := RandomNumberGenerator.new()
var spots: PackedVector2Array = []
var links: Array[Array] = []
var csv: Array[String] = ["model;x;z;yaw;size"]
var lots := {}
var taken: Array[Vector3] = []
var railed := {}
var hung: PackedVector2Array = []
## Chaque galerie, d'un carrefour à l'autre.
var paths: Array[Array] = []
## De chaque entrée à Taupinambour, puis du village à la Grande Boîte, au lac et à la porte : pour les tests.
var routes := []
## Le pied de chaque puits de jour, et le côté d'où l'on y arrive.
var wells: Array[Vector2] = []
var ways: Array[Vector2] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	dice.seed = 1128
	rough.seed = 3
	rough.frequency = 0.16
	var marks := _maze()
	for id: int in marks.mouths:
		ways.append((spots[links[id][0]] - spots[id]).normalized())
		wells.append(spots[id] - ways[-1] * 1.8)
	_dig(marks)
	_furnish(marks)
	_build()
	var file := FileAccess.open("res://assets/data/galeries.csv", FileAccess.WRITE)
	file.store_string("\n".join(csv) + "\n")
	file.close()
	load("res://tools/bake_semis.gd").save(lots, "res://assets/models/galeries_semis.scn")
	quit()


# --- Le tracé ------------------------------------------------------------------------------------------------------------

func _add(p: Vector2) -> int:
	spots.append(p)
	links.append([])
	return spots.size() - 1


func _link(a: int, b: int) -> void:
	if a != b and not links[a].has(b):
		links[a].append(b)
		links[b].append(a)


## Les carrefours les plus proches de p, parmi les « count » premiers.
func _near(p: Vector2, count: int, many: int) -> Array:
	var list := range(count).filter(func(i): return not links[i].is_empty())
	list.sort_custom(func(a, b): return spots[a].distance_to(p) < spots[b].distance_to(p))
	return list.slice(0, many)


## Renvoie le numéro des salles, des entrées, puis de la porte.
func _maze() -> Dictionary:
	var ids := {}
	for x in range(ceili(FROM.x / STEP), floori(TO.x / STEP) + 1):
		for z in range(ceili(FROM.y / STEP), floori(TO.y / STEP) + 1):
			var p := Vector2(x, z) * STEP
			if Pays.zone(p.x, p.y) != Pays.MINE or Pays.border(p.x, p.y) < 7.0:
				continue
			if ROOMS.any(func(room): return p.distance_to(room[1]) < room[2] + 5.0) or p.distance_to(DOOR) < 7.0:
				continue
			ids[Vector2i(x, z)] = _add(p + Vector2(dice.randf_range(-1.5, 1.5), dice.randf_range(-1.5, 1.5)))
	var around := func(id: Vector2i) -> Array: return [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].map(func(d): return id + d).filter(func(q): return ids.has(q))
	# Le plus grand morceau d'un seul tenant, parcouru au hasard en revenant sur ses pas : un arbre, donc tout se rejoint.
	var start := Vector2i((Vector2(62, 236) / STEP).round())
	var seen := {start: true}
	var pile: Array[Vector2i] = [start]
	while pile:
		var free: Array = around.call(pile[-1]).filter(func(q): return not seen.has(q))
		if free.is_empty():
			pile.pop_back()
			continue
		var next: Vector2i = free[dice.randi() % free.size()]
		_link(ids[pile[-1]], ids[next])
		seen[next] = true
		pile.append(next)
	# Quelques boucles : on peut se tromper sans toujours devoir faire demi-tour.
	for i in 12:
		var one: Vector2i = seen.keys()[dice.randi() % seen.size()]
		var free: Array = around.call(one)
		_link(ids[one], ids[free[dice.randi() % free.size()]])
	var count := spots.size()
	var marks := {"rooms": [], "mouths": [], "cross": count}
	for room: Array in ROOMS:
		var id := _add(room[1])
		marks.rooms.append(id)
		for other: int in _near(room[1], count, {"Taupinambour": 3, "Lac d'Étain": 2}.get(room[0], 1)):
			_link(id, other)
	for mouth in Pays.MOUTHS:
		var id := _add(Vector2(mouth.x, mouth.y))
		marks.mouths.append(id)
		_link(id, _near(spots[id], count, 1)[0])
	marks.door = _add(DOOR)
	_link(marks.door, _near(DOOR, count, 1)[0])
	for goal: int in marks.mouths + [marks.rooms[1], marks.rooms[2], marks.door]:
		var way := _way(goal, marks.rooms[0])
		assert(not way.is_empty(), "un coin des galeries est coupé du village")
		if goal in marks.mouths or goal == marks.rooms[1]:
			for i in way.size() - 1:
				railed[Vector2i(mini(way[i], way[i + 1]), maxi(way[i], way[i + 1]))] = true
		routes.append(way.map(func(id): return spots[id]))
		var far := 0.0
		for i in way.size() - 1:
			far += spots[way[i]].distance_to(spots[way[i + 1]])
		print("vers (%d, %d) : %d m" % [spots[goal].x, spots[goal].y, far])
	return marks


func _way(from: int, to: int) -> Array:
	var before := {from: -1}
	var line := [from]
	while line:
		var one: int = line.pop_front()
		if one == to:
			var way := [to]
			while before[way[0]] != -1:
				way.push_front(before[way[0]])
			return way
		for next: int in links[one]:
			# On ne traverse pas le lac.
			if not before.has(next) and spots[next] != Pays.TIN:
				before[next] = one
				line.append(next)
	return []


func _dig(marks: Dictionary) -> void:
	field.resize(wide * tall)
	field.fill(-9.0)
	for a in spots.size():
		for b: int in links[a]:
			if b > a:
				paths.append([spots[a], spots[b]])
				_carve(spots[a], spots[b], HALF)
	for i in marks.rooms.size():
		_carve(spots[marks.rooms[i]], spots[marks.rooms[i]], ROOMS[i][2])
	for id: int in marks.mouths:
		_carve(spots[id], spots[id], 4.4)
	_carve(DOOR, DOOR, 4.6)


func _carve(a: Vector2, b: Vector2, ra: float) -> void:
	var reach := Vector2.ONE * (ra + 9.0)
	var low := Vector2i((a.min(b) - reach).floor()).clamp(FROM, TO)
	var high := Vector2i((a.max(b) + reach).ceil()).clamp(FROM, TO)
	for z in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var p := Vector2(x, z)
			var i := (z - FROM.y) * wide + x - FROM.x
			field[i] = maxf(field[i], ra - p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) + 1.1 * rough.get_noise_2dv(p))


## Mètres jusqu'à la paroi, négatif dans la roche.
func room_at(p: Vector2) -> float:
	var q := (p - Vector2(FROM)).clamp(Vector2.ZERO, Vector2(wide - 1.01, tall - 1.01))
	var i := int(q.y) * wide + int(q.x)
	var f := Vector2(fmod(q.x, 1.0), fmod(q.y, 1.0))
	return lerpf(lerpf(field[i], field[i + 1], f.x), lerpf(field[i + wide], field[i + wide + 1], f.x), f.y)


# --- Ce qu'on y pose -------------------------------------------------------------------------------------------------------

func _stand(model: String, at: Vector2, look: Vector2, size := 1.0) -> void:
	csv.append("%s;%.2f;%.2f;%.3f;%.2f" % [model, at.x, at.y, Props.toward(at, look), size])
	taken.append(Vector3(at.x, at.y, {"taupiniere_a": 3.6, "taupiniere_b": 3.2, "grande_boite": 5.6, "porte_violette": 3.0, "wagon": 1.6, "wagon_vide": 1.6}.get(model, 1.1) * size))


func _free(p: Vector2, r: float) -> bool:
	for one in taken:
		if p.distance_to(Vector2(one.x, one.y)) < one.z + r:
			return false
	return true


func _sow(model: String, at: Vector2, yaw: float, size: float, solid := 0.0) -> void:
	_plant(model, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(at.x, -0.03, at.y)), solid)


func _plant(model: String, pose: Transform3D, solid := 0.0) -> void:
	var at := Vector2(pose.origin.x, pose.origin.z)
	var key := [model, Vector2i((at / 40.0).floor())]
	if not lots.has(key):
		lots[key] = {"crop": [model, 0, 0, 0, 0, solid, SEEN.get(model, 60.0)], "poses": []}
	lots[key].poses.append(pose)


## Contre la paroi, à « gap » mètres d'elle, en partant de p.
func _against(p: Vector2, gap: float) -> Vector2:
	var best := Vector2.INF
	var turn := dice.randf() * TAU
	for i in 12:
		var way := Vector2.from_angle(turn + TAU * i / 12.0)
		for k in range(4, 14):
			var q := p + way * k * 0.5
			if room_at(q) < gap:
				# Dans un coin, pas au milieu d'une galerie qui s'ouvre plus loin.
				if q.distance_to(p) < best.distance_to(p) and q.distance_to(p) > 1.8 and _free(q, 0.6):
					best = q
				break
	return best


func _furnish(marks: Dictionary) -> void:
	# Taupinambour : cinq taupinières en rond autour du grand bouquet d'argent, une rue vers chaque galerie. Tout est
	# éteint : ce ne sont que des formes dans le noir, en attendant qu'on y rallume la lumière.
	var home: Vector2 = ROOMS[0][1]
	_stand("argent", home, home + Vector2.DOWN, 1.9)
	var streets: Array = links[marks.rooms[0]].map(func(i): return (spots[i] - home).angle())
	var houses := 0
	for i in 24:
		var a := TAU * i / 24.0
		var at := home + Vector2.from_angle(a) * 11.2
		if streets.any(func(s): return absf(angle_difference(s, a)) < 0.42) or not _free(at, 3.1):
			continue
		_stand("taupiniere_a" if houses % 2 == 0 else "taupiniere_b", at, home, 1.0)
		houses += 1
	for i in 8:
		var at := home + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * 5.2
		if i % 2 == 0 and _free(at, 0.6):
			_stand("lampe_mine", at, home)
	print("Taupinambour : %d taupinières" % houses)
	# La Grande Boîte et ses éclats d'argent.
	var den: Vector2 = ROOMS[1][1]
	var door: Vector2 = spots[links[marks.rooms[1]][0]]
	_stand("grande_boite", den + (den - door).normalized() * 3.0, door, 1.5)
	for i in 6:
		var at := den + Vector2.from_angle((door - den).angle() + PI / 6.0 + TAU * i / 6.0) * 11.0
		if i % 2 and _free(at, 0.8):
			_stand("argent", at, den, 1.4)
	# Le lac : une grande colonne sort de l'eau, à l'écart de ceux qui arrivent, et l'argent luit sur les berges.
	var lake: Vector2 = ROOMS[2][1]
	var best := lake
	for i in 24:
		var at := lake + Vector2.from_angle(TAU * i / 24.0) * 6.2
		var clear := func(p: Vector2) -> float: return links[marks.rooms[2]].map(func(id): return p.distance_to(Geometry2D.get_closest_point_to_segment(p, lake, spots[id]))).min()
		if clear.call(at) > clear.call(best) + 0.01:
			best = at
	_pillar(best, 1.7)
	taken.append(Vector3(lake.x, lake.y, 11.4))
	for i in 5:
		var at: Vector2 = lake + Vector2.from_angle(TAU * i / 5.0 + 0.4) * 14.6
		if _free(at, 0.6):
			_stand("argent", at, lake, 1.0 + 0.25 * (i % 3))
	# Les entrées restent libres, l'échelle au fond du puits. La porte violette fait face à qui arrive.
	for i in wells.size():
		taken.append(Vector3(wells[i].x, wells[i].y, 3.6))
		var foot := wells[i] - ways[i] * 1.15
		for k in ceili(SKY / 4.0):
			_plant("echelle", Transform3D(Basis(Vector3.UP, Props.toward(foot, foot + ways[i])), Vector3(foot.x, 4.0 * k - 0.05, foot.y)))
	var visitor: Vector2 = spots[links[marks.door][0]]
	var ahead := (visitor - DOOR).normalized()
	_stand("porte_violette", DOOR - ahead * 3.6, visitor)
	_stand("caisses_violettes", DOOR - ahead * 1.2 + ahead.orthogonal() * 2.3, visitor)
	_stand("caisses_violettes", DOOR - ahead * 1.0 - ahead.orthogonal() * 2.4, visitor, 0.85)
	# Les galeries : des rails là où il faut aller, un étai au milieu de certaines.
	for a in spots.size():
		for b: int in links[a]:
			if b < a:
				continue
			var way := (spots[b] - spots[a]).normalized()
			var yaw := Props.toward(spots[a], spots[b])
			var far := spots[a].distance_to(spots[b])
			# Dans une salle, la voie s'arrête à l'entrée.
			var to := far
			if b >= marks.cross and b in marks.rooms:
				to -= ROOMS[marks.rooms.find(b)][2] - 1.0
			elif b in marks.mouths:
				to -= 3.0
			if railed.has(Vector2i(a, b)):
				var n := floori(to / 2.1)
				for k in n:
					_plant("rails", Transform3D(Basis(Vector3.UP, yaw), Vector3(spots[a].x + way.x * to * (k + 0.5) / n, -0.03, spots[a].y + way.y * to * (k + 0.5) / n)))
			var mid := spots[a] + way * to / 2.0
			var side := way.orthogonal()
			if to > 6.0 and (railed.has(Vector2i(a, b)) or (a + b) % 3 == 0) and room_at(mid) < 4.4 and room_at(mid + side * 2.6) > 0.0 and room_at(mid - side * 2.6) > 0.0:
				_sow("etai", mid, yaw, 1.24)
				for s: float in [-2.67, 2.67]:
					taken.append(Vector3(mid.x + side.x * s, mid.y + side.y * s, 0.5))
	# Parfois un « Par ici » qui n'engage que les taupes ; au bout des culs-de-sac, un filon et un wagon oublié.
	for i in int(marks.cross):
		if links[i].is_empty():
			continue
		if links[i].size() > 1:
			if links[i].size() > 2 and i % 3 != 1:
				var at := _against(spots[i], 0.95)
				if at != Vector2.INF:
					_stand("par_ici", at, spots[i])
			continue
		var back := (spots[i] - spots[links[i][0]]).normalized()
		_stand("argent", spots[i] + back * 1.5, spots[i], 1.25)
		var beside := spots[i] + back.orthogonal() * (1.5 if i % 2 else -1.5) - back * 0.7
		_stand("wagon" if i % 3 else "wagon_vide", beside, beside + back)
	# Les wagons, pioches et caisses de ceux qui creusaient, au bord des voies.
	var left := 0
	for turn in 6000:
		if left == 22:
			break
		var p := _against(spots[dice.randi() % int(marks.cross)] + Vector2.from_angle(dice.randf() * TAU) * 3.0, 1.25)
		if p != Vector2.INF and room_at(p) > 0.9 and _free(p, 1.9) and not _on_rails(p) and _roomy(p, 1.0):
			_stand(["wagon", "wagon_vide"][left % 2], p, p + Vector2.from_angle(dice.randf() * TAU))
			left += 1
	print("%d wagons au bord des voies" % left)
	_grow()


## Le lac se découvre d'un coup : rien de gros devant ceux qui entrent.
func _in_sight(p: Vector2) -> bool:
	return paths.any(func(pair: Array) -> bool: return pair.has(Pays.TIN) and p.distance_to(Geometry2D.get_closest_point_to_segment(p, pair[0], pair[1])) < 6.0)


## Une colonne, du sol à la voûte.
func _pillar(p: Vector2, size: float) -> void:
	var tall := _roof(p) + 0.4 - _ground(p).y
	_plant("colonne", Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(size, tall / 6.0, size)), Vector3(p.x, _ground(p).y - 0.15, p.y)), 0.62)
	taken.append(Vector3(p.x, p.y, size * 1.3))


## Ce qui pousse : l'eau tombe de la voûte, donc chaque stalactite un peu longue a sa stalagmite dessous.
func _grow() -> void:
	var count := {}
	var spot := func() -> Vector2: return Vector2(dice.randf_range(FROM.x, TO.x), dice.randf_range(FROM.y, TO.y))
	# Quelques colonnes, dans les salles et là où une galerie s'élargit.
	for turn in 60000:
		if count.get("colonne", 0) >= 26:
			break
		var p: Vector2 = spot.call()
		var gap := room_at(p)
		var size := dice.randf_range(0.55, 0.95)
		if gap < 0.9 or gap > 5.5 or not _roomy(p, size) or not _free(p, size + 2.4) or _on_rails(p) or p.distance_to(Pays.TIN) < 19.0 and _in_sight(p):
			continue
		_pillar(p, size)
		count.colonne = count.get("colonne", 0) + 1
	for turn in 90000:
		if count.get("voûte", 0) >= 1150:
			break
		var p: Vector2 = spot.call()
		var gap := room_at(p)
		if gap < 0.2 or wells.any(func(w): return w.distance_to(p) < 3.4) or _crowded(p):
			continue
		var top := _roof(p)
		# Au milieu du passage, la pointe reste au-dessus des oreilles, et de la caméra.
		var most := top - (4.2 if gap > 1.3 else 1.6)
		if most < 0.5:
			continue
		var kind: String = ["stalactite_a", "stalactite_b", "stalactite_c", "stalactite_a"][dice.randi() % 4]
		var long: float = {"stalactite_a": 2.6, "stalactite_b": 1.65, "stalactite_c": 1.3}[kind]
		var size := minf(most / long, dice.randf_range(0.55, 1.15) * (1.0 + 0.09 * maxf(0.0, top - 6.0)))
		_plant(kind, Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * size), Vector3(p.x, top, p.y)))
		hung.append(p)
		count["voûte"] = count.get("voûte", 0) + 1
		if size * long > 1.5 and _roomy(p, 0.5) and _free(p, 0.7) and not _on_rails(p):
			_mite(p, size * dice.randf_range(0.6, 0.95), count)
	for turn in 90000:
		if count.get("sol", 0) >= 520:
			break
		var p: Vector2 = spot.call()
		var gap := room_at(p)
		if gap > 0.15 and gap < 1.25 and _free(p, 0.6):
			_mite(p, dice.randf_range(0.45, 1.15), count)
	# L'argent sort des parois, à toutes les hauteurs.
	for turn in 20000:
		if count.get("filon", 0) >= 210:
			break
		var p: Vector2 = spot.call()
		if room_at(p) < 1.5 or wells.any(func(w): return w.distance_to(p) < 6.0):
			continue
		var way := Vector2.from_angle(dice.randf() * TAU)
		var at := Vector3(p.x, dice.randf_range(0.5, 4.2), p.y)
		for k in 40:
			if _depth(at) <= 0.0:
				break
			at += Vector3(way.x, 0, way.y) * 0.2
		if _depth(at) > 0.0 or Vector2(at.x, at.z).distance_to(p) > 7.0:
			continue
		var out := (Vector3(_depth(at + Vector3.RIGHT * 0.4) - _depth(at - Vector3.RIGHT * 0.4), _depth(at + Vector3.UP * 0.4) - _depth(at - Vector3.UP * 0.4), _depth(at + Vector3.BACK * 0.4) - _depth(at - Vector3.BACK * 0.4))).normalized()
		_plant("argent", Transform3D(Basis(Quaternion(Vector3.UP, out)).scaled(Vector3.ONE * dice.randf_range(0.35, 0.75)), at - out * 0.12))
		count.filon = count.get("filon", 0) + 1
	# Des éclats au pied des parois : le milieu reste toujours libre.
	for crop: Array in [["butte_taupe", 45, 1.0, 1.7, 0.7, 1.1], ["eclats_mine", 260, 0.4, 1.7, 0.7, 1.4]]:
		for turn in 40000:
			if count.get(crop[0], 0) >= crop[1]:
				break
			var p: Vector2 = spot.call()
			var gap := room_at(p)
			var size := dice.randf_range(crop[4], crop[5])
			if gap < crop[2] or gap > crop[3] or not _free(p, size * 0.8) or crop[0] == "butte_taupe" and _on_rails(p):
				continue
			taken.append(Vector3(p.x, p.y, size * 0.8))
			_sow(crop[0], p, dice.randf() * TAU, size)
			count[crop[0]] = count.get(crop[0], 0) + 1
	print(count)


func _crowded(p: Vector2) -> bool:
	for q in hung:
		if p.distance_squared_to(q) < 1.3:
			return true
	return false


func _mite(p: Vector2, size: float, count: Dictionary) -> void:
	var kind: String = ["stalagmite_a", "stalagmite_b"][dice.randi() % 2]
	_plant(kind, Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(size, size * dice.randf_range(0.8, 1.35), size)), Vector3(p.x, _ground(p).y - 0.03, p.y)), 0.45 if kind == "stalagmite_a" else 0.4)
	taken.append(Vector3(p.x, p.y, size * 0.7))
	count.sol = count.get("sol", 0) + 1


## Reste-t-il de quoi passer d'un côté au moins, une fois ceci posé ? Le milieu d'une galerie n'est jamais bouché.
func _roomy(p: Vector2, r: float) -> bool:
	return room_at(p) < 0.9 + r * 0.5 or room_at(p) > 4.6 or paths.all(func(pair: Array) -> bool: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, pair[0], pair[1])) > r + 1.5)


func _on_rails(p: Vector2) -> bool:
	return railed.keys().any(func(pair: Vector2i) -> bool: return p.distance_to(Geometry2D.get_closest_point_to_segment(p, spots[pair.x], spots[pair.y])) < 1.7)


# --- La roche ----------------------------------------------------------------------------------------------------------------

func _soft_min(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## Hauteur de la voûte, à peu près : _roof donne la vraie.
func _vault(p: Vector2) -> float:
	var tall := 5.9 + 1.7 * rough.get_noise_2dv(p * 0.45 + Vector2(500, 0))
	for room: Array in ROOMS:
		tall = lerpf(room[3] + 1.6 * rough.get_noise_2dv(p * 0.6), tall, smoothstep(room[2] - 4.0, room[2] + 1.5, p.distance_to(room[1])))
	return tall


## Mètres jusqu'à la roche dans un volume, négatif dedans.
func _depth(at: Vector3) -> float:
	var p := Vector2(at.x, at.z)
	return _deep(at, room_at(p), _vault(p))


func _deep(at: Vector3, side: float, vault: float) -> float:
	var y := maxf(at.y, 0.0)
	# Les couches de la montagne, un peu penchées : certaines avancent en corniche, d'autres ont été mangées par l'eau.
	var bed := _bed(at.x, y, at.z) / 2.7
	var step := fposmod(bed, 1.0)
	var ledge := (step / 0.75 if step < 0.75 else (1.0 - step) / 0.25) - 0.5
	var wall := side + 0.55 * sin(clampf(y / vault, 0.0, 1.0) * PI) + ledge * 1.05 * smoothstep(0.3, 1.6, y)
	var made := _soft_min(wall, vault - y, 2.6) + smoothstep(0.0, 1.2, y) * (0.85 * rough.get_noise_3dv(at * 1.5) + 0.5 * rough.get_noise_3dv(at * 3.4))
	for well in wells:
		var off := Vector2(at.x, at.z).distance_to(well)
		if off < 5.0:
			made = -_soft_min(-made, -minf(SHAFT + 0.5 * rough.get_noise_3dv(at * 1.8) - off, SKY + 0.6 - y), 0.8)
	return made


## À quelle couche de la montagne on est, en mètres : elles ondulent, et une faille les décale par endroits.
func _bed(x: float, y: float, z: float) -> float:
	return y * (1.0 + 0.35 * rough.get_noise_2d(x * 0.2 + 90.0, z * 0.2)) + 0.05 * x + 0.03 * z + 2.4 * rough.get_noise_2d(x * 0.35, z * 0.35) + 1.5 * roundf(2.6 * rough.get_noise_2d(x * 0.22, z * 0.22 + 300.0))


## La vraie hauteur de la voûte au-dessus de p.
func _roof(p: Vector2) -> float:
	var y := 2.0
	while y < SKY and _depth(Vector3(p.x, y, p.y)) > 0.0:
		y += 0.25
	return y


## Le sol : presque plat, creusé sous le lac, dont la berge fait un petit bourrelet de calcaire.
func _ground(p: Vector2) -> Vector3:
	var y := 0.02 + 0.04 * rough.get_noise_2dv(p * 4.0)
	var off := ((p - Pays.TIN) / Pays.TIN_SIZE).length() + 0.16 * rough.get_noise_2dv(p * 0.9)
	if off < 1.3:
		y = lerpf(y - 1.5 * smoothstep(1.0, 0.7, off), 0.2, smoothstep(0.09, 0.0, absf(off - 1.06)))
	return Vector3(p.x, y, p.y)


func _build() -> void:
	var tree := Node3D.new()
	tree.name = "Galeries"
	tree.set_meta("ahead", ways)
	tree.set_meta("wells", wells)
	tree.set_meta("routes", routes)
	# La roche en chaque point de la grille, seulement autour des galeries.
	var rock := PackedFloat32Array()
	rock.resize(wide * tall * ROWS)
	rock.fill(-9.0)
	for z in tall:
		for x in wide:
			var side := field[z * wide + x]
			var p := Vector2(x + FROM.x, z + FROM.y)
			if side < -2.6 and not wells.any(func(w): return w.distance_to(p) < 4.0):
				continue
			var vault := _vault(p)
			for y in ROWS:
				rock[(y * tall + z) * wide + x] = _deep(Vector3(p.x, LOW + y * RISE, p.y), side, vault)
	var fences := PackedVector3Array()
	var faces := 0
	for cz in range(0, tall - 1, CHUNK):
		for cx in range(0, wide - 1, CHUNK):
			var skin := SurfaceTool.new()
			skin.begin(Mesh.PRIMITIVE_TRIANGLES)
			skin.set_smooth_group(-1)
			var floor_ := SurfaceTool.new()
			floor_.begin(Mesh.PRIMITIVE_TRIANGLES)
			floor_.set_smooth_group(-1)
			var solid := PackedVector3Array()
			var paved := false
			for z in range(cz, mini(cz + CHUNK, tall - 1)):
				for x in range(cx, mini(cx + CHUNK, wide - 1)):
					for y in ROWS - 1:
						_skin(rock, x, y, z, skin, solid)
					_fence(x, z, fences)
					paved = _pave(x, z, floor_) or paved
			if paved:
				_view(tree, "Sol_%d_%d" % [cx, cz], floor_)
			if solid.is_empty():
				continue
			faces += solid.size() / 3
			_view(tree, "Roc_%d_%d" % [cx, cz], skin)
			var form := ConcavePolygonShape3D.new()
			form.backface_collision = true
			form.set_faces(solid)
			_solid(tree, "Paroi_%d_%d" % [cx, cz], 1, form, Vector3.ZERO)
	print("%d triangles de roche" % faces)
	# Le lapin ne touche jamais la roche : une paroi lisse et droite, juste devant, que la caméra ignore.
	var walls := ConcavePolygonShape3D.new()
	walls.backface_collision = true
	walls.set_faces(fences)
	_solid(tree, "Murs", 1 << 4, walls, Vector3.ZERO)
	var ground := BoxShape3D.new()
	ground.size = Vector3(wide + 10, 1.0, tall + 10)
	_solid(tree, "Plancher", 1, ground, Vector3((FROM.x + TO.x) / 2.0, -0.5, (FROM.y + TO.y) / 2.0))
	var pack := PackedScene.new()
	pack.pack(tree)
	ResourceSaver.save(pack, "res://assets/models/galeries.scn", ResourceSaver.FLAG_COMPRESS)
	tree.free()


func _view(tree: Node3D, title: String, made: SurfaceTool) -> void:
	made.generate_normals()
	var view := MeshInstance3D.new()
	view.name = title
	view.mesh = made.commit()
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 6.0
	tree.add_child(view)
	view.owner = tree


func _solid(tree: Node3D, title: String, layer: int, form: Shape3D, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	tree.add_child(body)
	body.owner = tree
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position = at
	body.add_child(shape)
	shape.owner = tree


## Le point de la peau dans ce cube de la grille : le milieu de ses arêtes qui percent la roche. Un par cube, donc
## les faces voisines se touchent toujours, d'un morceau à l'autre aussi.
func _corner(rock: PackedFloat32Array, x: int, y: int, z: int) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for axis: Array in [[Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)], [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)], [Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)]]:
		for k in 4:
			var a: Vector3i = Vector3i(x, y, z) + axis[1] * (k & 1) + axis[2] * (k >> 1)
			var b: Vector3i = a + axis[0]
			var va := rock[(a.y * tall + a.z) * wide + a.x]
			var vb := rock[(b.y * tall + b.z) * wide + b.x]
			if (va > 0.0) != (vb > 0.0):
				sum += Vector3(a).lerp(Vector3(b), clampf(va / (va - vb), 0.05, 0.95))
				count += 1
	sum /= maxi(count, 1)
	return Vector3(sum.x + FROM.x, LOW + sum.y * RISE, sum.z + FROM.y)


## La peau entre ce point de la grille et ses trois voisins : une face par arête qui passe de l'air à la roche.
func _skin(rock: PackedFloat32Array, x: int, y: int, z: int, skin: SurfaceTool, solid: PackedVector3Array) -> void:
	var here := rock[(y * tall + z) * wide + x]
	for axis: Array in [[Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)], [Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 0)], [Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)]]:
		var b: Vector3i = Vector3i(x, y, z) + axis[0]
		if (here > 0.0) == (rock[(b.y * tall + b.z) * wide + b.x] > 0.0) or (axis[0].y == 0 and y == 0) or (axis[0].x == 0 and x == 0) or (axis[0].z == 0 and z == 0):
			continue
		var at := Vector3i(x, y, z)
		var four: Array[Vector3] = []
		for d: Vector3i in [Vector3i.ZERO, axis[1], axis[1] + axis[2], axis[2]]:
			var c := at - d
			four.append(_corner(rock, c.x, c.y, c.z))
		# Godot montre la face dont les points tournent comme une montre, vue de l'air.
		if here > 0.0:
			four.reverse()
		var middle := (four[0] + four[1] + four[2] + four[3]) / 4.0
		# Une teinte par couche de la montagne, plus sombre vers la voûte.
		var bed := floori(_bed(middle.x, middle.y, middle.z) / 1.35)
		skin.set_color(Color(STONES[posmod(bed * 7, STONES.size())]).darkened(clampf(middle.y * 0.022, 0.0, 0.28)))
		# Un filon d'argent court dans la paroi par endroits.
		if absf(rough.get_noise_3dv(middle * 0.55 + Vector3(0, 0, 700))) < 0.028 and rough.get_noise_2d(middle.x * 0.3, middle.z * 0.3 - 400.0) > -0.02 and middle.y < 7.0:
			skin.set_color(Color("e6eff8"))
		# La plus courte diagonale : pas d'aiguille de roche.
		var turn := 0 if four[0].distance_squared_to(four[2]) < four[1].distance_squared_to(four[3]) else 1
		for k: int in [0, 1, 2, 0, 2, 3]:
			var v := four[(k + turn) % 4]
			skin.add_vertex(v)
			solid.append(v)


## Le sol d'un carré, dès que la roche ne le couvre pas.
func _pave(x: int, z: int, made: SurfaceTool) -> bool:
	var i := z * wide + x
	if maxf(maxf(field[i], field[i + 1]), maxf(field[i + wide], field[i + wide + 1])) < -1.1:
		return false
	var at := Vector2(x + FROM.x, z + FROM.y)
	# Quatre fois plus fin autour du lac, jusque sous la roche : le raccord ne se voit pas.
	var cuts := 2 if at.distance_to(Pays.TIN) < ROOMS[2][2] + 3.0 else 1
	for u in cuts:
		for v in cuts:
			var four: Array[Vector3] = []
			for d: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				four.append(_ground(at + (Vector2(u, v) + d) / cuts))
			var middle := (four[0] + four[2]) / 2.0
			made.set_color(Color("a39d9c").lerp(Color("7b8194"), smoothstep(1.6, 0.0, room_at(Vector2(middle.x, middle.z)))).lerp(Color("c3c8d0"), smoothstep(0.08, 0.2, middle.y)))
			for k: int in [0, 1, 2, 0, 2, 3] if (x + z + u + v) % 2 else [0, 1, 3, 1, 2, 3]:
				made.add_vertex(four[k])
	return true


## Là où le lapin s'arrête : le tour des galeries, un peu en avant de la roche.
func _fence(x: int, z: int, fences: PackedVector3Array) -> void:
	var i := z * wide + x
	var at := Vector2(x + FROM.x, z + FROM.y)
	var a := [at, field[i]]
	var b := [at + Vector2(1, 0), field[i + 1]]
	var c := [at + Vector2(1, 1), field[i + wide + 1]]
	var d := [at + Vector2(0, 1), field[i + wide]]
	for three: Array in [[a, b, c], [a, c, d]] if (x + z) % 2 else [[a, b, d], [b, c, d]]:
		var cut := []
		for k in 3:
			var p: Array = three[k]
			var q: Array = three[(k + 1) % 3]
			if (p[1] > REST) != (q[1] > REST):
				cut.append(p[0].lerp(q[0], (p[1] - REST) / (p[1] - q[1])))
		if cut.size() == 2:
			var up := Vector3.UP * 5.0
			var p := Vector3(cut[0].x, -0.5, cut[0].y)
			var q := Vector3(cut[1].x, -0.5, cut[1].y)
			fences.append_array([p, p + up, q + up, p, q + up, q])
