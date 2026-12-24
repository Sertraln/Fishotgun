class_name Den
extends Room
## Le terrier de la famille Clapier, sur deux niveaux : le salon en bas, avec la cheminée, la cuisine
## et le Fishodex ; en haut, la mezzanine et les lits des quatre petits. L'escalier monte dans une racine.

const HALF := 8.4
const BACK := -5.8
const FRONT := 5.6
const HIGH := 7.0
## La mezzanine : hauteur de son plancher, et bord côté salon.
const LOFT := 3.0
const EDGE := -2.2
const HEARTH := Vector3(-4.3, 0, -2.75)
const STAIRS := Vector2(6.7, 8.4)
const TABLE := Vector3(1.0, 0, 1.55)
const STAND := Vector3(4.55, 0, 0.5)

const WALL := Color("d39c70")
const LOG := Color("8a5a38")
const DARK := Color("573a29")
const PLANK := Color("c78d55")
const CREAM := Color("fff0d2")
const LEAF := Color("6aa04f")

## Les quatre petits, dans l'ordre des lits, avec la couleur de leur couverture.
const KIDS := [["Pruneau", Color("6f83d6")], ["Civet", Color("c9713f")], ["Terrine", Color("e08cab")], ["Moutarde", Color("e6b63c")]]
const BEDS := [-7.2, -2.0, 2.75, 4.85]
const TRIFLES := [
	"Ton lit. La couverture a gardé la forme de tes oreilles.",
	"Le lit de Civet. Il y a des miettes. Beaucoup de miettes.",
	"Le lit de Terrine, au carré. Elle a rangé ses chaussettes par couleur.",
	"Le lit de Moutarde. Une truite en peluche dort à sa place."]

var _flames: Array[MeshInstance3D] = []
var _fire: OmniLight3D
var _steam: Array[MeshInstance3D] = []
var _clock := 0.0


func open(w: Node3D) -> void:
	world = w
	name = "Den"
	position = Vector3(0, 145, 0)
	_shell()
	_roots()
	_loft()
	_stairs()
	_hearth()
	_armchair()
	_kitchen()
	_table()
	_fishodex()
	_bookcase()
	_entry()
	_hint_line()
	_spot(Vector3(0, 0, 4.7), 1.6, "Sortir", _leave)
	world.player.arrive(global_position + Vector3(0, 0.3, 2.9), global_position + Vector3.FORWARD * 5.0)
	_open_eye(Vector3(0, 9.7, 14.6), Vector3(0, 2.0, -0.4), 50)
	eye.environment.background_color = Color("1a100d")
	world.player.set_view(Vector3(-29.0, 0, 0))
	Props.lamp(self, Vector3(0.6, 5.2, 2.6), Color("ffdcae"), 15, 1.9)


# --- La pièce ----------------------------------------------------------------------

func _shell() -> void:
	Props.part(self, "box", Vector3(0, -1.5, 0), Vector3(60, 0.4, 60), Color("1a100d"), true)
	Props.solid(self, Vector3(0, -0.25, 0), Vector3(HALF * 2 + 1, 0.5, 12))
	_clad(Vector3(0, 0, (BACK + FRONT) / 2), Vector2(HALF * 2, FRONT - BACK), Vector3(-PI / 2, 0, 0), "plancher", Color("c08650"), 3.2)
	# La tranche de terre sous le plancher, coupée net comme une part de gâteau.
	Props.part(self, "box", Vector3(0, -0.12, FRONT + 0.05), Vector3(HALF * 2, 0.22, 0.14), LOG)
	Props.part(self, "box", Vector3(0, -0.7, FRONT), Vector3(HALF * 2 + 1.4, 0.95, 0.2), Color("6b4530")).material_override = Props.stone(Color("6b4530"))
	Props.solid(self, Vector3(0, 3.5, BACK - 0.2), Vector3(HALF * 2 + 1, 8, 0.4))
	Props.solid(self, Vector3(0, 3.5, FRONT + 0.2), Vector3(HALF * 2 + 1, 8, 0.4))
	_clad(Vector3(0, HIGH / 2, BACK), Vector2(HALF * 2, HIGH), Vector3.ZERO, "terre", WALL, 3.4)
	Props.part(self, "box", Vector3(0, HIGH / 2, BACK - 0.4), Vector3(HALF * 2 + 1.4, HIGH, 0.7), DARK)
	for s in [-1, 1]:
		var x: float = HALF * s
		Props.solid(self, Vector3(x + 0.2 * s, 3.5, 0), Vector3(0.4, 8, 12))
		_clad(Vector3(x, HIGH / 2, (BACK + FRONT) / 2), Vector2(FRONT - BACK, HIGH), Vector3(0, -PI / 2 * s, 0), "terre", WALL, 3.4)
		Props.part(self, "box", Vector3(x + 0.36 * s, HIGH / 2, 0), Vector3(0.68, HIGH, FRONT - BACK + 0.3), DARK)
		# Soubassement en planches et sa baguette.
		_clad(Vector3(x - 0.05 * s, 0.6, (BACK + FRONT) / 2), Vector2(FRONT - BACK, 1.2), Vector3(0, -PI / 2 * s, 0), "plancher", Color("a8713f"), 3.2)
		Props.part(self, "box", Vector3(x - 0.06 * s, 1.24, 0), Vector3(0.16, 0.12, FRONT - BACK), LOG)
		for z: float in [-5.5, -1.95, 1.7, 5.35]:
			Props.part(self, "drum", Vector3(x - 0.05 * s, HIGH / 2, z), Vector3(0.42, HIGH, 0.42), LOG)
	# Par-dessus, la terre puis l'herbe du pré : on voit bien qu'on est dessous.
	for edge: Array in [[Vector3(0, 0, BACK - 0.35), Vector3(HALF * 2 + 1.5, 1, 1.0)], [Vector3(-HALF - 0.4, 0, 0), Vector3(1.0, 1, FRONT - BACK + 0.3)], [Vector3(HALF + 0.4, 0, 0), Vector3(1.0, 1, FRONT - BACK + 0.3)]]:
		Props.part(self, "box", edge[0] + Vector3.UP * (HIGH + 0.14), edge[1] * Vector3(1, 0.36, 1), Burrow.EARTH).material_override = Props.stone(Burrow.EARTH)
		Props.part(self, "box", edge[0] + Vector3.UP * (HIGH + 0.4), edge[1] * Vector3(1.03, 0.22, 1.12), Burrow.GRASS).material_override = Props.stone(Burrow.GRASS)
	for i in 34:
		var x := -HALF + i * HALF * 2 / 33.0
		var tuft := Props.part(self, "box", Vector3(x, HIGH + 0.62, BACK - 0.1 - 0.4 * (i % 3) * 0.5), Vector3(0.09, 0.34, 0.05), [Burrow.DARK_GRASS, Color("8fcb63"), Burrow.GRASS][i % 3])
		tuft.rotation.z = 0.35 * sin(i * 1.9)


## Les racines du grand sapin d'au-dessus, qui percent le plafond et courent sur les murs.
func _roots() -> void:
	var bark := Color("7a5136")
	for one: Array in [
		[[Vector3(-8.2, 7.0, -4.6), Vector3(-7.4, 6.0, -5.4), Vector3(-5.6, 5.9, -5.55), Vector3(-4.9, 6.5, -5.5), Vector3(-3.4, 6.2, -5.5), Vector3(-2.3, 6.8, -5.5)], 0.42, 0.12],
		[[Vector3(-5.9, 6.0, -5.5), Vector3(-5.8, 5.2, -5.6), Vector3(-6.2, 4.7, -5.6)], 0.2, 0.06],
		[[Vector3(1.6, 7.1, -5.5), Vector3(1.9, 6.4, -5.5), Vector3(3.6, 6.5, -5.5), Vector3(5.2, 5.9, -5.5), Vector3(6.6, 6.2, -5.4), Vector3(8.1, 5.2, -4.8)], 0.4, 0.2],
		[[Vector3(3.9, 6.4, -5.5), Vector3(4.1, 5.7, -5.6), Vector3(3.8, 5.2, -5.6)], 0.18, 0.05],
		[[Vector3(8.3, 7.0, 3.6), Vector3(8.15, 5.4, 2.6), Vector3(8.2, 4.4, 0.6), Vector3(8.2, 3.6, 0.2)], 0.4, 0.1],
		[[Vector3(-8.3, 7.0, 4.4), Vector3(-8.15, 5.6, 3.4), Vector3(-8.2, 5.0, 1.2), Vector3(-8.2, 5.9, -0.4)], 0.42, 0.12]]:
		Props.root(self, PackedVector3Array(one[0]), one[1], one[2], bark)
	# Trois lanternes pendues à des cordes.
	for spot: Vector3 in [Vector3(-1.5, 5.75, 0.4), Vector3(5.6, 5.9, -0.6), Vector3(-7.3, 5.5, 2.6)]:
		_lantern(spot)


func _lantern(p: Vector3) -> void:
	Props.part(self, "drum", p + Vector3.UP * 0.95, Vector3(0.05, 1.4, 0.05), DARK)
	Props.part(self, "ball", p, Vector3(0.46, 0.52, 0.46), Color("ffd98a"), true)
	for y: float in [-0.27, 0.27]:
		Props.part(self, "drum", p + Vector3.UP * y, Vector3(0.38, 0.09, 0.38), DARK)
	for i in 4:
		var a := i * PI / 2 + 0.4
		Props.part(self, "drum", p + Vector3(cos(a) * 0.23, 0, sin(a) * 0.23), Vector3(0.05, 0.5, 0.05), DARK)


# --- La mezzanine --------------------------------------------------------------------

func _loft() -> void:
	var deep := EDGE - BACK
	var middle := (EDGE + BACK) / 2
	Props.solid(self, Vector3(0, LOFT - 0.15, middle), Vector3(HALF * 2, 0.3, deep))
	Props.part(self, "box", Vector3(0, LOFT - 0.16, middle), Vector3(HALF * 2, 0.28, deep), LOG)
	_clad(Vector3(0, LOFT + 0.002, middle), Vector2(HALF * 2, deep), Vector3(-PI / 2, 0, 0), "plancher", PLANK, 2.6)
	# Un tronc couché tout au bord, sur trois piliers.
	Props.part(self, "drum", Vector3(0, LOFT - 0.16, EDGE + 0.04), Vector3(0.44, HALF * 2, 0.44), LOG).rotation.z = PI / 2
	for x: float in [-8.0, 0.35, STAIRS.x - 0.25]:
		Props.pillar(self, Vector3(x, 0, EDGE), 0.24, LOFT - 0.2)
		Props.part(self, "drum", Vector3(x, LOFT / 2 - 0.1, EDGE), Vector3(0.44, LOFT - 0.2, 0.44), LOG)
		for s: float in [-1.0, 1.0]:
			Props.root(self, [Vector3(x, 1.9, EDGE), Vector3(x + 0.35 * s, 2.35, EDGE), Vector3(x + 0.8 * s, 2.72, EDGE)], 0.2, 0.16, LOG)
	# Le garde-corps, ouvert devant l'escalier et coupé par la cheminée.
	for run: Array in [[-HALF + 0.2, HEARTH.x - 1.2], [HEARTH.x + 1.2, STAIRS.x - 0.2]]:
		var from: float = run[0]
		var to: float = run[1]
		Props.solid(self, Vector3((from + to) / 2, LOFT + 0.6, EDGE), Vector3(to - from, 1.4, 0.2))
		Props.part(self, "drum", Vector3((from + to) / 2, LOFT + 0.86, EDGE), Vector3(0.17, to - from + 0.1, 0.17), LOG).rotation.z = PI / 2
		var count := maxi(2, roundi((to - from) / 0.62))
		for i in count + 1:
			Props.part(self, "drum", Vector3(lerpf(from, to, float(i) / count), LOFT + 0.42, EDGE), Vector3(0.13, 0.86, 0.13), PLANK)
	for i in 4:
		_bed(i)
	_skylight(Vector3(0.4, 5.35, BACK + 0.04))
	# Une guirlande de fanions, un par anniversaire.
	var string: Array[Vector3] = []
	for i in 9:
		var t := i / 8.0
		string.append(Vector3(lerpf(HEARTH.x + 1.3, STAIRS.x - 0.3, t), LOFT + 0.72 - 0.34 * sin(t * PI * 3.0) * sin(t * PI * 3.0), EDGE + 0.16))
	Props.root(self, PackedVector3Array(string), 0.035, 0.035, CREAM)
	for i in 15:
		var t := (i + 0.5) / 15.0
		var at := Vector3(lerpf(HEARTH.x + 1.3, STAIRS.x - 0.3, t), LOFT + 0.55 - 0.34 * pow(sin(t * PI * 3.0), 2), EDGE + 0.17)
		var flag := Props.part(self, "box", at, Vector3(0.2, 0.2, 0.02), KIDS[i % 4][1])
		flag.rotation.z = PI / 4


func _bed(i: int) -> void:
	var at := Vector3(BEDS[i], LOFT, BACK + 1.25)
	var tint: Color = KIDS[i][1]
	Props.solid(self, at + Vector3(0, 0.35, 0), Vector3(1.4, 0.7, 2.3))
	Props.part(self, "box", at + Vector3(0, 0.24, 0), Vector3(1.4, 0.3, 2.3), LOG)
	Props.part(self, "box", at + Vector3(0, 0.45, 0.02), Vector3(1.26, 0.22, 2.16), CREAM)
	Props.part(self, "ball", at + Vector3(0, 0.62, -0.72), Vector3(0.98, 0.34, 0.6), Color.WHITE)
	Props.part(self, "box", at + Vector3(0, 0.55, 0.42), Vector3(1.36, 0.2, 1.44), tint)
	Props.part(self, "box", at + Vector3(0, 0.6, -0.24), Vector3(1.38, 0.16, 0.24), CREAM)
	# Le patchwork.
	for k in 6:
		Props.part(self, "box", at + Vector3(-0.42 + 0.42 * (k % 3), 0.652, 0.2 + 0.46 * (k / 3)), Vector3(0.3, 0.012, 0.32), tint.lightened(0.3) if k % 2 else tint.darkened(0.18))
	for z: float in [-1.12, 1.12]:
		var tall := 1.15 if z < 0 else 0.72
		Props.part(self, "box", at + Vector3(0, tall / 2, z), Vector3(1.44, tall, 0.12), PLANK)
		Props.part(self, "drum", at + Vector3(0, tall, z), Vector3(1.44, 0.12, 0.62 if z < 0 else 0.3), PLANK).rotation.x = PI / 2
		for x: float in [-0.7, 0.7]:
			Props.part(self, "drum", at + Vector3(x, tall / 2 + 0.06, z), Vector3(0.16, tall + 0.12, 0.16), LOG)
			Props.part(self, "ball", at + Vector3(x, tall + 0.16, z), Vector3.ONE * 0.22, LOG)
	# Au-dessus de l'oreiller, deux oreilles sculptées et le prénom.
	for s: float in [-1.0, 1.0]:
		var ear := Props.part(self, "ball", at + Vector3(0.2 * s, 1.62, -1.12), Vector3(0.2, 0.58, 0.1), PLANK)
		ear.rotation.z = -0.22 * s
	Props.label(self, KIDS[i][0], at + Vector3(0, 0.47, 1.2), 0.27, CREAM)
	match i:
		0: # Une canne à pêche en bois contre le mur.
			Props.part(self, "drum", at + Vector3(1.0, 0.95, -0.95), Vector3(0.06, 1.9, 0.06), PLANK).rotation.z = 0.12
			Props.part(self, "ball", at + Vector3(0.95, 0.42, -0.9), Vector3(0.18, 0.18, 0.1), Color("c65a3c"))
		1: # Un trognon et une pile de tartines.
			for k in 3:
				Props.part(self, "box", at + Vector3(1.0, 0.1 + 0.12 * k, 0.3), Vector3(0.4, 0.1, 0.4), Color("d9a05b") if k % 2 else Color("f2d79c"))
		2: # Trois livres bien droits.
			for k in 3:
				Props.part(self, "box", at + Vector3(-1.0 + 0.14 * k, 0.28, -0.9), Vector3(0.12, 0.56, 0.4), KIDS[(k + 1) % 4][1])
		3: # La truite en peluche.
			Props.part(self, "ball", at + Vector3(0.05, 0.84, -0.6), Vector3(0.86, 0.36, 0.28), Color("7fb8c9"))
			Props.part(self, "box", at + Vector3(-0.42, 0.84, -0.6), Vector3(0.28, 0.28, 0.08), Color("5f9aae")).rotation.z = PI / 4
			Props.part(self, "ball", at + Vector3(0.32, 0.9, -0.46), Vector3.ONE * 0.09, Color("2a2230"))
	var head := at + Vector3(0, 0.6, 0)
	_spot(at + Vector3(0, 0, 1.6), 1.15, "Examiner le lit", func(): examine(KIDS[i][0], [TRIFLES[i]], [[head + Vector3(0.7, 2.1, 3.4), head + Vector3(0, 0.0, 0), 42.0]]))


## La lucarne ronde : le ciel de l'heure qu'il est.
func _skylight(at: Vector3) -> void:
	var hour := Game.time_of_day
	var day := smoothstep(5.5, 8.0, hour) * (1.0 - smoothstep(18.0, 20.5, hour))
	var dusk := maxf(1.0 - absf(hour - 6.5) / 1.6, 1.0 - absf(hour - 19.0) / 1.8)
	var sky := Color("22305c").lerp(Color("9bdcf2"), day).lerp(Color("ff9d6b"), clampf(dusk, 0.0, 0.8))
	for ring: Array in [[2.5, 0.0, 0.3, LOG], [2.15, 0.06, 0.3, PLANK]]:
		Props.part(self, "drum", at + Vector3(0, 0, ring[1]), Vector3(ring[0], ring[2], ring[0]), ring[3]).rotation.x = PI / 2
	Props.part(self, "drum", at + Vector3(0, 0, 0.215), Vector3(1.86, 0.02, 1.86), sky, true).rotation.x = PI / 2
	var orb := Vector3(0.36, 0.34, 0.235)
	Props.part(self, "drum", at + orb, Vector3(0.44, 0.012, 0.44), Color("fff6cf") if day > 0.4 else Color("f3ecd8"), true).rotation.x = PI / 2
	for k in 3:
		var puff := at + Vector3(-0.42 + 0.2 * k, -0.2 + 0.06 * (k % 2), 0.235)
		if day > 0.4:
			Props.part(self, "drum", puff, Vector3(0.36, 0.012, 0.24), Color.WHITE, true).rotation.x = PI / 2
		else:
			Props.part(self, "box", puff + Vector3(0, 0.3 * k, 0), Vector3(0.05, 0.05, 0.01), Color.WHITE, true)
	for turn: float in [0.0, PI / 2]:
		Props.part(self, "box", at + Vector3(0, 0, 0.25), Vector3(1.9, 0.09, 0.05), PLANK).rotation.z = turn
	Props.lamp(self, at + Vector3(0, 0, 1.2), sky.lightened(0.3), 6.5, 1.3)
	_spot(Vector3(at.x, LOFT, BACK + 1.0), 1.2, "Regarder dehors", func(): examine("La lucarne", [
		"Le pré, juste à hauteur de moustaches. Au loin, l'enseigne du casino clignote.",
		"Certains soirs, une longue voiture noire s'arrête au bord du chemin. Puis repart."],
		[[at + Vector3(0.5, 0.3, 4.2), at + Vector3(0, -0.25, 0), 40.0], [at + Vector3(0, 0, 2.6), at + Vector3(0, -0.2, 0), 40.0]]))


## Marches taillées dans une énorme racine, contre le mur de droite.
func _stairs() -> void:
	var steps := 11
	var foot := 3.9
	var x := (STAIRS.x + STAIRS.y) / 2
	var wide := STAIRS.y - STAIRS.x
	for i in steps:
		var t := float(i) / steps
		var z := lerpf(foot, EDGE + 0.1, t + 0.5 / steps)
		var y := LOFT * (i + 1) / steps
		Props.part(self, "box", Vector3(x, y / 2, z), Vector3(wide, y, (foot - EDGE) / steps + 0.02), DARK if i % 2 else Color("63432f"))
		Props.part(self, "box", Vector3(x, y - 0.04, z + 0.04), Vector3(wide + 0.06, 0.11, (foot - EDGE) / steps + 0.1), PLANK)
	# Une rampe lisse sous les pattes, plutôt que onze marches à sauter.
	var way := Vector3(0, LOFT, EDGE - foot)
	var ramp := Props.solid(self, Vector3(x, LOFT / 2 - 0.14, (foot + EDGE) / 2), Vector3(wide, 0.3, way.length() + 0.3))
	ramp.rotation.x = atan2(LOFT, foot - EDGE)
	var bark := Color("7a5136")
	var side := STAIRS.x - 0.12
	Props.root(self, [Vector3(side - 0.7, 0.0, 5.0), Vector3(side - 0.1, 0.45, 4.2), Vector3(side, 1.5, 2.3), Vector3(side, 2.7, 0.0), Vector3(side - 0.05, 3.95, -2.0), Vector3(side + 0.2, 5.4, -3.6), Vector3(side + 0.9, 7.1, -5.0)], 0.52, 0.4, bark)
	Props.root(self, [Vector3(side - 0.4, 0.0, 3.0), Vector3(side, 0.7, 2.6), Vector3(side + 0.05, 1.2, 1.4), Vector3(side, 0.7, 0.3), Vector3(side - 0.2, 0.0, -0.3)], 0.34, 0.26, bark)
	Props.solid(self, Vector3(side, 2.1, 0.6), Vector3(0.24, 4.2, 6.0))
	for k in 4:
		Props.part(self, "ball", Vector3(side - 0.16, 1.2 + 0.72 * k, 2.4 - 1.15 * k), Vector3(0.34, 0.16, 0.42), LEAF)


# --- Le salon -------------------------------------------------------------------------

## La grande cheminée de pierre, et le portrait des parents au-dessus.
func _hearth() -> void:
	var stone := Color("a4948c")
	var block := func(at: Vector3, size: Vector3, color := stone):
		Props.part(self, "box", HEARTH + at, size, color).material_override = Props.stone(color)
	Props.solid(self, HEARTH + Vector3(0, 3.5, 0), Vector3(2.7, 7, 1.5))
	for s: float in [-1.0, 1.0]:
		block.call(Vector3(1.05 * s, 0.85, 0), Vector3(0.62, 1.7, 1.4))
	block.call(Vector3(0, 1.62, 0), Vector3(2.7, 0.5, 1.4), Color("b3a39a"))
	block.call(Vector3(0, 3.0, -0.15), Vector3(2.35, 2.6, 1.05))
	block.call(Vector3(0, 5.7, -0.25), Vector3(1.9, 2.9, 0.85), Color("988880"))
	block.call(Vector3(0, 0.06, 0.95), Vector3(2.9, 0.16, 1.1), Color("8b7c76"))
	Props.part(self, "box", HEARTH + Vector3(0, 0.75, -0.3), Vector3(1.6, 1.4, 0.5), Color("1c1210"), true)
	Props.part(self, "box", HEARTH + Vector3(0, 1.98, 0.22), Vector3(3.0, 0.2, 1.25), LOG)
	Props.part(self, "box", HEARTH + Vector3(0, 1.84, 0.2), Vector3(2.8, 0.1, 1.15), DARK)
	for i in 3:
		var wood := Props.part(self, "drum", HEARTH + Vector3(-0.3 + 0.3 * i, 0.27 + 0.1 * (i % 2), 0.2), Vector3(0.2, 1.0, 0.2), DARK)
		wood.rotation = Vector3(PI / 2, 0.6 - 0.6 * i, 0)
	for i in 9:
		var hot := i % 3
		_flames.append(Props.part(self, "ball", HEARTH + Vector3(-0.42 + 0.105 * i, 0.5, 0.22 + 0.05 * hot), Vector3(0.3, 0.7, 0.2), [Color("ff7a2e"), Color("ffb03b"), Color("ffe88a")][hot], true))
	_fire = Props.lamp(self, HEARTH + Vector3(0.2, 1.0, 1.7), Color("ff9a4a"), 7.5, 2.4)
	# Sur le manteau : une horloge, deux bougies, un poisson en bois.
	for x: float in [-1.25, 1.25]:
		Props.part(self, "drum", HEARTH + Vector3(x, 2.24, 0.4), Vector3(0.14, 0.32, 0.14), CREAM)
		Props.part(self, "ball", HEARTH + Vector3(x, 2.48, 0.4), Vector3(0.1, 0.2, 0.1), Color("ffd35e"), true)
	var family: Node3D = preload("res://assets/models/tableau_parents.glb").instantiate()
	add_child(family)
	Toon.apply(family)
	# Accroché devant la poutre de la mezzanine, sinon elle le coupe en deux.
	family.position = HEARTH + Vector3(0, 2.2, 0.98)
	family.rotation.y = PI
	family.scale = Vector3.ONE * 1.62
	Props.lamp(self, HEARTH + Vector3(0, 4.4, 2.0), Color("ffe0b0"), 3.6, 1.6)
	var face := HEARTH + Vector3(0, 3.4, 0.92)
	_spot(HEARTH + Vector3(0, 0, 2.0), 1.7, "Examiner le portrait", func(): examine("Papa et Maman", [
		"Papa et Maman, le printemps où ils ont creusé le terrier.",
		"« Partis en voyage », dit Mamie. Quand on demande où, elle tricote plus vite."],
		[[face + Vector3(0.4, -0.3, 4.4), face + Vector3(0, -0.45, 0), 40.0], [face + Vector3(0, 0, 2.9), face + Vector3(0, -0.3, 0), 38.0]]))
	# Le panier de bûches.
	Props.part(self, "drum", HEARTH + Vector3(-2.2, 0.3, 1.0), Vector3(1.0, 0.6, 1.0), Color("a8713f"))
	Props.pillar(self, HEARTH + Vector3(-2.2, 0, 1.0), 0.5, 0.8)
	for i in 5:
		var log_end := Props.part(self, "drum", HEARTH + Vector3(-2.42 + 0.11 * i, 0.62 + 0.09 * (i % 2), 0.85 + 0.07 * i), Vector3(0.2, 0.9, 0.2), DARK if i % 2 else LOG)
		log_end.rotation = Vector3(0.2 * (i - 2), 0, 0.16 * (2 - i))


## Le fauteuil de Mamie, vide, son tricot encore chaud.
func _armchair() -> void:
	var seat := Node3D.new()
	add_child(seat)
	seat.position = Vector3(-1.75, 0, 0.05)
	seat.rotation.y = -0.62
	var cloth := Color("7e9a5a")
	Props.pillar(self, seat.position, 0.75, 1.3)
	Props.part(seat, "box", Vector3(0, 0.3, 0), Vector3(1.35, 0.36, 1.2), cloth.darkened(0.25))
	Props.part(seat, "ball", Vector3(0, 0.55, 0.08), Vector3(1.2, 0.42, 1.2), cloth.lightened(0.14))
	Props.part(seat, "box", Vector3(0, 1.05, -0.52), Vector3(1.3, 1.3, 0.32), cloth)
	Props.part(seat, "drum", Vector3(0, 1.7, -0.52), Vector3(1.3, 0.32, 0.9), cloth).rotation.x = PI / 2
	for s: float in [-1.0, 1.0]:
		Props.part(seat, "drum", Vector3(0.7 * s, 0.72, 0.02), Vector3(0.4, 1.25, 0.4), cloth).rotation.x = PI / 2
		Props.part(seat, "ball", Vector3(0.7 * s, 0.72, 0.64), Vector3(0.38, 0.38, 0.1), PLANK)
		for z: float in [-0.45, 0.5]:
			Props.part(seat, "drum", Vector3(0.55 * s, 0.08, z), Vector3(0.14, 0.2, 0.14), DARK)
	# Un napperon au crochet et un plaid à carreaux.
	Props.part(seat, "drum", Vector3(0, 1.62, -0.34), Vector3(0.66, 0.02, 0.7), CREAM).rotation.x = PI / 2 - 0.05
	Props.part(seat, "box", Vector3(0.7, 0.94, 0.1), Vector3(0.44, 0.03, 0.7), Color("c65a3c"))
	Props.part(seat, "box", Vector3(0.92, 0.72, 0.1), Vector3(0.03, 0.44, 0.7), Color("c65a3c"))
	for i in 3:
		Props.part(seat, "box", Vector3(0.94, 0.72, -0.1 + 0.2 * i), Vector3(0.02, 0.44, 0.05), CREAM)
	# Le tricot : un bonnet à deux trous, ses aiguilles et la pelote par terre.
	Props.part(seat, "ball", Vector3(-0.08, 0.8, 0.12), Vector3(0.5, 0.3, 0.46), Color("e08cab"))
	for s: float in [-1.0, 1.0]:
		Props.part(seat, "drum", Vector3(-0.08 + 0.13 * s, 0.93, 0.12), Vector3(0.12, 0.04, 0.12), Color("8d4a63"))
		Props.part(seat, "drum", Vector3(-0.05 + 0.16 * s, 0.98, 0.25), Vector3(0.035, 0.6, 0.035), Color("f3e6c8")).rotation = Vector3(0.8, 0, 0.6 * s)
	var wool := Vector3(-0.72, 0.17, 1.05)
	Props.part(self, "ball", wool, Vector3.ONE * 0.36, Color("e08cab"))
	Props.root(self, [wool, wool + Vector3(-0.3, -0.13, 0.12), wool + Vector3(-0.5, 0.1, -0.35), seat.to_global(Vector3(0.1, 0.72, 0.5)) - global_position], 0.03, 0.03, Color("e08cab"))
	_spot(Vector3(-1.1, 0, 0.95), 1.25, "Examiner le fauteuil", func(): examine("Le fauteuil de Mamie", [
		"Quatre bonnets en cours, avec deux trous chacun. Mamie voit toujours juste pour les oreilles.",
		"Sous le coussin, une vieille photo du casino, pliée en huit. Quelqu'un y a rayé la porte, très fort."],
		[[Vector3(0.6, 2.5, 3.4), Vector3(-1.7, 0.75, 0.05), 38.0], [Vector3(-0.4, 1.9, 2.0), Vector3(-1.75, 0.7, 0.05), 36.0]]))


func _kitchen() -> void:
	var wall := -HALF + 0.55
	Props.solid(self, Vector3(wall + 0.15, 0.7, 1.2), Vector3(1.5, 1.4, 5.0))
	# Le fourneau en fonte, son tuyau et la soupe.
	var stove := Vector3(wall + 0.2, 0, -0.45)
	Props.part(self, "box", stove + Vector3(0, 0.62, 0), Vector3(1.25, 1.0, 1.5), Color("3f3a44"))
	Props.part(self, "box", stove + Vector3(0, 1.16, 0), Vector3(1.38, 0.1, 1.62), Color("55505c"))
	Props.part(self, "box", stove + Vector3(0.64, 0.62, -0.05), Vector3(0.04, 0.5, 0.86), Color("2a262e"))
	Props.part(self, "box", stove + Vector3(0.66, 0.6, -0.05), Vector3(0.03, 0.3, 0.6), Color("ff9a4a"), true)
	Props.part(self, "box", stove + Vector3(0.7, 0.92, -0.05), Vector3(0.05, 0.05, 0.8), GOLD)
	Props.root(self, [stove + Vector3(-0.35, 1.2, -0.4), stove + Vector3(-0.35, 4.2, -0.4), stove + Vector3(-0.7, 4.7, -0.4)], 0.3, 0.3, Color("4c4652"))
	Props.part(self, "drum", stove + Vector3(0.12, 1.5, 0.2), Vector3(0.86, 0.6, 0.86), Color("c65a3c"))
	Props.part(self, "drum", stove + Vector3(0.12, 1.81, 0.2), Vector3(0.92, 0.07, 0.92), Color("a84a30"))
	Props.part(self, "drum", stove + Vector3(0.12, 1.85, 0.2), Vector3(0.74, 0.03, 0.74), Color("f0953c"), true)
	for i in 3:
		_steam.append(Props.part(self, "ball", stove + Vector3(0.12, 2.0, 0.2), Vector3.ONE * 0.2, Color(1, 1, 1, 0.35)))
	# Le plan de travail et l'évier.
	var bench := Vector3(wall + 0.2, 0, 2.05)
	Props.part(self, "box", bench + Vector3(0, 0.56, 0), Vector3(1.2, 1.1, 3.1), Color("8fb0a2"))
	Props.part(self, "box", bench + Vector3(0, 1.16, 0), Vector3(1.36, 0.12, 3.24), PLANK)
	for i in 3:
		Props.part(self, "box", bench + Vector3(0.61, 0.56, -1.02 + 1.02 * i), Vector3(0.04, 0.82, 0.86), Color("a5c4b6"))
		Props.part(self, "ball", bench + Vector3(0.66, 0.72, -0.74 + 1.02 * i), Vector3.ONE * 0.12, GOLD)
	Props.part(self, "box", bench + Vector3(0.05, 1.2, 0.75), Vector3(0.9, 0.08, 1.0), Color("dfe7ea"))
	Props.part(self, "box", bench + Vector3(0.05, 1.25, 0.75), Vector3(0.72, 0.02, 0.82), Color("6fb6cf"))
	Props.root(self, [bench + Vector3(-0.5, 1.2, 0.75), bench + Vector3(-0.5, 1.75, 0.75), bench + Vector3(-0.15, 1.85, 0.75), bench + Vector3(-0.08, 1.6, 0.75)], 0.09, 0.08, GOLD)
	# Une planche à découper, trois carottes, un bocal.
	Props.part(self, "box", bench + Vector3(0.1, 1.25, -0.7), Vector3(0.75, 0.06, 0.95), Color("e2b67c"))
	for i in 3:
		var carrot := Props.part(self, "ball", bench + Vector3(0.1, 1.35, -0.98 + 0.27 * i), Vector3(0.62, 0.17, 0.17), Color("f08a35"))
		carrot.rotation.y = 0.2 - 0.2 * i
		Props.part(self, "ball", bench + Vector3(-0.3, 1.37, -1.0 + 0.27 * i), Vector3(0.26, 0.1, 0.12), LEAF)
	# L'étagère à bocaux et les casseroles.
	for level in 2:
		var y := 2.55 + 0.85 * level
		Props.part(self, "box", Vector3(wall - 0.2, y, 2.05), Vector3(0.6, 0.1, 2.9), LOG)
		for i in 6:
			var jar := Vector3(wall - 0.15, y + 0.27, 0.92 + 0.45 * i)
			Props.part(self, "drum", jar, Vector3(0.32, 0.42, 0.32), [Color("e8823c"), Color("9bbf5c"), Color("d9566a"), Color("f0cf6b")][(i + level * 2) % 4])
			Props.part(self, "drum", jar + Vector3.UP * 0.24, Vector3(0.34, 0.08, 0.34), CREAM)
	for i in 3:
		var hook := Vector3(wall - 0.1, 3.1, -0.05)
		Props.part(self, "drum", hook + Vector3(0.05, -0.28 * i + 0.6, 0.55 - 0.02 * i), Vector3(0.52 - 0.1 * i, 0.12, 0.52 - 0.1 * i), Color("c98247")).rotation.z = PI / 2
	Props.lamp(self, Vector3(wall + 1.4, 2.7, 1.2), Color("ffcf90"), 5.0, 1.0)
	var pot := stove + Vector3(0.12, 1.6, 0.2)
	_spot(stove + Vector3(1.5, 0, 0.3), 1.5, "Goûter la soupe", func(): examine("La marmite", [
		"Soupe de carottes, encore chaude. Mamie ne doit pas être bien loin.",
		"Il y a cinq assiettes à table. Il y en a toujours eu cinq, jamais sept."],
		[[pot + Vector3(3.0, 1.7, 1.6), pot, 38.0], [TABLE + Vector3(0.6, 3.0, 3.8), TABLE + Vector3(0, 0.6, 0), 42.0]]))


func _table() -> void:
	for ring: Array in [[5.0, Color("8d3f3a"), 0.012], [4.7, CREAM, 0.018], [4.5, Color("b5554a"), 0.024], [3.0, CREAM, 0.03], [2.85, Color("cf7a5a"), 0.036]]:
		Props.part(self, "drum", TABLE + Vector3(0, ring[2], 0), Vector3(ring[0], 0.02, ring[0] * 0.86), ring[1])
	Props.pillar(self, TABLE, 1.15, 0.9)
	Props.part(self, "drum", TABLE + Vector3(0, 0.36, 0), Vector3(0.62, 0.72, 0.62), LOG)
	Props.part(self, "drum", TABLE + Vector3(0, 0.78, 0), Vector3(2.5, 0.14, 2.5), PLANK)
	# Une rondelle de tronc : ses cernes se voient.
	for i in 3:
		Props.part(self, "drum", TABLE + Vector3(0, 0.852 + 0.002 * i, 0), Vector3(2.1 - 0.62 * i, 0.01, 2.1 - 0.62 * i), PLANK.darkened(0.1) if i % 2 == 0 else PLANK)
	for i in 5:
		var a := TAU * i / 5 + PI / 2 + 0.63
		var out := Vector3(cos(a), 0, sin(a))
		var stool := TABLE + out * 1.78
		Props.pillar(self, stool, 0.34, 0.5)
		Props.part(self, "drum", stool + Vector3.UP * 0.2, Vector3(0.5, 0.4, 0.5), DARK)
		Props.part(self, "drum", stool + Vector3.UP * 0.44, Vector3(0.68, 0.1, 0.68), KIDS[i][1] if i < 4 else Color("7e9a5a"))
		var plate := TABLE + out * 0.86 + Vector3.UP * 0.87
		Props.part(self, "drum", plate, Vector3(0.46, 0.04, 0.46), CREAM)
		Props.part(self, "drum", plate + Vector3.UP * 0.025, Vector3(0.3, 0.03, 0.3), Color("f0953c"))
	# Au milieu, un bouquet de fanes et une bougie.
	Props.part(self, "drum", TABLE + Vector3(-0.1, 1.02, 0), Vector3(0.28, 0.32, 0.28), Color("6fa7b8"))
	for i in 5:
		var stem := Props.part(self, "ball", TABLE + Vector3(-0.1 + 0.09 * (i - 2), 1.36 - 0.03 * absi(i - 2), 0.05 * (i % 2)), Vector3(0.13, 0.46, 0.1), LEAF if i % 2 else Color("85bf5e"))
		stem.rotation.z = 0.25 * (2 - i)
	Props.part(self, "drum", TABLE + Vector3(0.28, 0.98, 0.06), Vector3(0.12, 0.24, 0.12), CREAM)
	Props.part(self, "ball", TABLE + Vector3(0.28, 1.17, 0.06), Vector3(0.09, 0.18, 0.09), Color("ffd35e"), true)


## Le Fishodex sur sa souche, comme une relique.
func _fishodex() -> void:
	Props.pillar(self, STAND, 0.55, 1.2)
	Props.part(self, "drum", STAND + Vector3(0, 0.04, 0), Vector3(1.9, 0.08, 1.6), Color("6f83d6"))
	Props.part(self, "drum", STAND + Vector3(0, 0.05, 0), Vector3(1.6, 0.08, 1.35), CREAM)
	Props.part(self, "drum", STAND + Vector3(0, 0.5, 0), Vector3(0.86, 0.95, 0.86), LOG)
	for i in 5:
		var a := TAU * i / 5 + 0.3
		Props.root(self, [STAND + Vector3(cos(a) * 0.36, 0.5, sin(a) * 0.36), STAND + Vector3(cos(a) * 0.5, 0.16, sin(a) * 0.5), STAND + Vector3(cos(a) * 0.76, 0.02, sin(a) * 0.76)], 0.2, 0.08, LOG)
	Props.part(self, "drum", STAND + Vector3(0, 0.99, 0), Vector3(1.0, 0.08, 1.0), PLANK)
	Props.part(self, "ball", STAND + Vector3(0, 1.07, 0), Vector3(0.94, 0.24, 0.8), Color("8d3f63"))
	for s: float in [-1.0, 1.0]:
		Props.part(self, "ball", STAND + Vector3(0.45 * s, 1.07, 0.3), Vector3.ONE * 0.12, GOLD, true)
	var book: Node3D = preload("res://assets/models/fishodex.glb").instantiate()
	add_child(book)
	Toon.apply(book)
	Toon.outline(book)
	book.position = STAND + Vector3(0, 1.14, 0.05)
	book.rotation = Vector3(0.28, PI, 0)
	book.scale = Vector3.ONE * 1.25
	Props.lamp(self, STAND + Vector3(0, 2.2, 1.3), Color("ffe6a8"), 3.8, 1.7)
	var cover := STAND + Vector3(0, 1.65, 0)
	_spot(STAND + Vector3(0, 0, 1.0), 1.5, "Examiner le Fishodex", func(): examine("Le Fishodex", [
		"Le Fishodex, sur son coussin. Un cadeau, paraît-il. Mamie n'a jamais dit de qui.",
		"Sur la page de garde : « Le paradis vous attend au Terminus ! ». Mamie a renversé du thé dessus. Exprès, on dirait."],
		[[cover + Vector3(0.7, 0.9, 3.0), cover + Vector3(0, -0.25, 0), 38.0], [cover + Vector3(0.1, 0.5, 1.9), cover + Vector3(0, -0.12, 0), 38.0]]))


func _bookcase() -> void:
	var at := Vector3(3.0, 0, EDGE - 0.35)
	Props.solid(self, at + Vector3.UP * 1.1, Vector3(3.2, 2.2, 0.8))
	Props.part(self, "box", at + Vector3(0, 1.1, -0.3), Vector3(3.2, 2.2, 0.1), DARK)
	for x: float in [-1.6, 0.0, 1.6]:
		Props.part(self, "box", at + Vector3(x, 1.12, 0), Vector3(0.12, 2.24, 0.74), LOG)
	for i in 4:
		Props.part(self, "box", at + Vector3(0, 0.08 + 0.72 * i, 0), Vector3(3.3, 0.1, 0.78), LOG)
	for level in 3:
		for i in 14:
			if (i + level * 5) % 9 == 4:
				# Entre les livres, un pot, une boule de laine, un coquillage.
				Props.part(self, "ball", at + Vector3(-1.4 + 0.215 * i, 0.27 + 0.72 * level, 0.08), Vector3.ONE * 0.28, KIDS[level][1])
				continue
			var tall := 0.44 + 0.05 * sin(i * 2.7 + level)
			var spine := Props.part(self, "box", at + Vector3(-1.4 + 0.215 * i, 0.13 + 0.72 * level + tall / 2, 0.06), Vector3(0.15, tall, 0.46), [Color("a8483c"), Color("4f7f8f"), Color("d0a04a"), Color("6f8f55"), Color("7d5a86")][(i * 3 + level) % 5])
			spine.rotation.z = 0.16 if (i + level) % 6 == 5 else 0.0


## Le paillasson, les bottes, les cannes à pêche et les manteaux.
func _entry() -> void:
	Props.part(self, "box", Vector3(0, 0.03, 4.75), Vector3(2.5, 0.06, 1.2), Color("a8713f"))
	Props.part(self, "box", Vector3(0, 0.045, 4.75), Vector3(2.25, 0.06, 0.95), Color("d9a566"))
	Props.label(self, "BIENVENUE", Vector3(0, 0.1, 4.75), 0.32, CREAM).rotation.x = -PI / 2
	for i in 4:
		var boot := Vector3(-2.0 - 0.52 * i, 0, 4.95)
		for s: float in [-0.12, 0.12]:
			Props.part(self, "box", boot + Vector3(s, 0.2, -0.06), Vector3(0.17, 0.4, 0.2), KIDS[i][1])
			Props.part(self, "box", boot + Vector3(s, 0.08, 0.06), Vector3(0.18, 0.16, 0.36), KIDS[i][1].darkened(0.12))
	var barrel := Vector3(-7.5, 0, 4.6)
	Props.pillar(self, barrel, 0.5, 1.2)
	Props.part(self, "drum", barrel + Vector3.UP * 0.5, Vector3(0.95, 1.0, 0.95), LOG)
	for y: float in [0.2, 0.8]:
		Props.part(self, "drum", barrel + Vector3.UP * y, Vector3(1.0, 0.09, 1.0), Color("4c4652"))
	for i in 4:
		var rod := Props.part(self, "drum", barrel + Vector3(-0.2 + 0.14 * i, 1.7, -0.15 + 0.1 * i), Vector3(0.06, 2.3, 0.06), PLANK)
		rod.rotation = Vector3(0.1 * (i - 1), 0, 0.12 * (1.5 - i))
		Props.part(self, "ball", rod.position + Vector3(0.05, 0.4, 0.06), Vector3(0.14, 0.2, 0.14), KIDS[i][1])


# --- Vie de la maison ------------------------------------------------------------------

func _leave() -> void:
	busy = true
	world.player.set_process_unhandled_input(true)
	world.leave_room(Burrow.SPOT)


func _process(delta: float) -> void:
	_clock += delta
	var t := _clock if Game.motion else 0.0
	for i in _flames.size():
		var lick := 0.62 + 0.3 * absf(sin(t * (5.0 + i % 4) + i * 1.7))
		_flames[i].scale.y = lick * (1.0 - 0.09 * absi(i - 4))
		_flames[i].position.y = HEARTH.y + 0.24 + _flames[i].scale.y * 0.45
	_fire.light_energy = 2.3 + 0.3 * sin(t * 11.0) + 0.2 * sin(t * 6.7)
	for i in _steam.size():
		var up := fposmod(t * 0.45 + i / 3.0, 1.0)
		_steam[i].position = Vector3(-HALF + 0.87 + 0.1 * sin(up * 7.0 + i), 1.95 + up * 1.3, -0.25)
		_steam[i].scale = Vector3.ONE * (0.16 + 0.3 * sin(up * PI))
	_browse()


func _unhandled_input(event: InputEvent) -> void:
	if busy or world.travelling or Transition.busy or Dialogue.active:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_leave()
	elif event.is_action_pressed("interact") and _near:
		get_viewport().set_input_as_handled()
		_near.act.call()
