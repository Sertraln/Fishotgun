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
const SKYLIGHT := Vector3(0.4, 5.35, BACK + 0.04)
const HEARTH := Vector3(-4.3, 0, -2.75)
const STAIRS := Vector2(6.7, 8.4)
const TABLE := Vector3(1.0, 0, 1.55)
const STAND := Vector3(4.55, 0, 0.5)
## La pelote de Mamie, entre le fauteuil et la table.
const WOOL := Vector3(-1.52, 0.18, 1.42)

const WALL := Color("d39c70")
const LOG := Color("8a5a38")
const DARK := Color("573a29")
const PLANK := Color("c78d55")
const CREAM := Color("fff0d2")
const LEAF := Color("6aa04f")

## Les quatre petits, dans l'ordre des lits, avec la couleur de leur couverture.
const KIDS := [["Pruneau", Color("6f83d6")], ["Civet", Color("c9713f")], ["Terrine", Color("e08cab")], ["Moutarde", Color("e6b63c")]]
## Celui de Pruneau est sous la lucarne.
const BEDS := [0.4, -2.0, 2.75, 4.85]
## La toise (x, z), la place de chacun devant elle, et la longueur d'un trait.
const TRUNK := Vector2(0.40, EDGE + 0.22)
const GAP := 0.77
const NOTCH := 0.66
const TRIFLES := [
	"Juste sous la lucarne. La couverture a gardé la forme d'une paire d'oreilles.",
	"Il y a des miettes. Beaucoup de miettes.",
	"Au carré, avec les chaussettes rangées par couleur.",
	"Une truite en peluche dort sur l'oreiller."]

var _fire: OmniLight3D
var _stew: Stew
var mamie: Mamie
## Le bouquet et la bougie de la table, rangés le jour du gâteau.
var posy: Node3D
## Les traits de la toise, dans l'ordre de KIDS.
var notches: Array[Node3D] = []
## Le Fishodex sur sa souche.
var book: Node3D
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
	_cosy()
	_store()
	_grain()
	_name_things()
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
	_skylight(SKYLIGHT)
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
	# Au-dessus de l'oreiller, deux oreilles sculptées.
	for s: float in [-1.0, 1.0]:
		var ear := Props.part(self, "ball", at + Vector3(0.2 * s, 1.62, -1.12), Vector3(0.2, 0.58, 0.1), PLANK)
		ear.rotation.z = -0.22 * s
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
	var lines := PackedStringArray([""])
	var views := [[head + Vector3(0.7, 2.1, 3.4), head, 42.0]]
	if i == 0:
		# Debout sur l'oreiller, on regarde dehors.
		lines.append_array(["Par la vitre, le pré, juste à hauteur de moustaches. Au loin, l'enseigne du casino clignote.",
			"Certains soirs, une longue voiture noire s'arrête au bord du chemin. Puis repart."])
		views.append_array([[SKYLIGHT + Vector3(0.5, 0.3, 4.2), SKYLIGHT + Vector3(0, -0.25, 0), 40.0], [SKYLIGHT + Vector3(0, 0, 2.6), SKYLIGHT + Vector3(0, -0.2, 0), 40.0]])
	_spot(at + Vector3(0, 0, 1.6), 1.05, "Examiner le lit", func():
		lines[0] = "%s. %s" % [bed_name(i), TRIFLES[i]]
		examine(KIDS[i][0], lines, views))


## Le lapin choisi au début du jeu a son lit à lui.
func name_beds() -> void:
	for i in 4:
		things[i][1] = bed_name(i)


static func bed_name(i: int) -> String:
	return "Ton lit" if i == Kin.hero() else "Le lit de %s" % KIDS[i][0]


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
		Props.part(self, "ball", HEARTH + Vector3(-0.48 + 0.12 * i, 0.17, 0.3 + 0.1 * sin(i * 2.4)), Vector3(0.17, 0.1, 0.15), [Color("ff6a26"), Color("ffa23a"), Color("c93b1c")][i % 3], true)
	# Les mêmes flammes que les feux de camp, une grande et une petite derrière.
	for one: Array in [[Vector2(1.25, 1.2), Vector3(0, 0.2, 0.32), 0.0], [Vector2(0.8, 0.85), Vector3(0.32, 0.2, 0.12), 3.0]]:
		var flame := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = one[0]
		quad.center_offset = Vector3(0, one[0].y / 2.0, 0)
		flame.mesh = quad
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/campfire_flame.gdshader")
		paint.set_shader_parameter("phase", one[2])
		flame.material_override = paint
		flame.position = HEARTH + one[1]
		add_child(flame)
	var crackle := AudioStreamPlayer.new()
	crackle.stream = Campfire._crackle_sound()
	crackle.bus = "Effects"
	crackle.volume_db = -15.0
	crackle.autoplay = true
	add_child(crackle)
	_fire = Props.lamp(self, HEARTH + Vector3(0.2, 1.0, 1.7), Color("ff9a4a"), 7.5, 2.4)
	# Sur le manteau : une horloge, deux bougies, un poisson en bois.
	for x: float in [-1.25, 1.25]:
		Props.part(self, "drum", HEARTH + Vector3(x, 2.24, 0.4), Vector3(0.14, 0.32, 0.14), CREAM)
		Props.part(self, "ball", HEARTH + Vector3(x, 2.48, 0.4), Vector3(0.1, 0.2, 0.1), Color("ffd35e"), true)
	# Accroché devant la poutre de la mezzanine, sinon elle le coupe en deux.
	_portrait(HEARTH + Vector3(0, 3.32, 0.94), 1.2, "famille", Vector2(1.6, 1.4), "Papa et Maman")
	Props.lamp(self, HEARTH + Vector3(0, 4.4, 2.0), Color("ffe0b0"), 3.6, 1.2)
	var face := HEARTH + Vector3(0, 3.4, 0.92)
	_spot(HEARTH + Vector3(0, 0, 2.0), 1.7, "Examiner le portrait", func(): examine("Papa et Maman", [
		"Papa et Maman, l'année où ils ont creusé le terrier.",
		"« Partis en voyage », dit Mamie. Quand on demande où, elle tricote plus vite."],
		[[face + Vector3(0.4, -0.3, 4.4), face + Vector3(0, -0.45, 0), 40.0], [face + Vector3(0, 0, 2.9), face + Vector3(0, -0.3, 0), 38.0]]))
	# Le panier de bûches.
	Props.part(self, "drum", HEARTH + Vector3(-2.2, 0.3, 1.0), Vector3(1.0, 0.6, 1.0), Color("a8713f"))
	Props.pillar(self, HEARTH + Vector3(-2.2, 0, 1.0), 0.5, 0.8)
	for i in 5:
		var log_end := Props.part(self, "drum", HEARTH + Vector3(-2.42 + 0.11 * i, 0.62 + 0.09 * (i % 2), 0.85 + 0.07 * i), Vector3(0.2, 0.9, 0.2), DARK if i % 2 else LOG)
		log_end.rotation = Vector3(0.2 * (i - 2), 0, 0.16 * (2 - i))


## Le fauteuil de Mamie, et Mamie dedans.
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
	Props.part(seat, "ball", Vector3(0, 1.12, -0.36), Vector3(1.0, 0.95, 0.3), cloth.lightened(0.14))
	for i in 3:
		Props.part(seat, "ball", Vector3(-0.26 + 0.26 * i, 1.16 + 0.1 * (i % 2), -0.21), Vector3(0.09, 0.09, 0.05), GOLD)
	for i in 13:
		var a := PI + PI * i / 12.0
		Props.part(seat, "drum", Vector3(0.30 * cos(a), 1.82 + 0.26 * sin(a), -0.335), Vector3(0.12, 0.02, 0.12), CREAM).rotation.x = PI / 2
	Props.part(seat, "drum", Vector3(0, 1.80, -0.345), Vector3(0.6, 0.02, 0.5), CREAM).rotation.x = PI / 2
	Props.part(seat, "drum", Vector3(0, 1.78, -0.33), Vector3(0.36, 0.02, 0.3), Color("e9c9a0")).rotation.x = PI / 2
	Props.part(seat, "drum", Vector3(0, 1.78, -0.32), Vector3(0.2, 0.02, 0.17), CREAM).rotation.x = PI / 2
	Props.part(seat, "box", Vector3(0.7, 0.94, 0.1), Vector3(0.44, 0.03, 0.7), Color("c65a3c"))
	Props.part(seat, "box", Vector3(0.92, 0.72, 0.1), Vector3(0.03, 0.44, 0.7), Color("c65a3c"))
	for i in 3:
		Props.part(seat, "box", Vector3(0.94, 0.72, -0.1 + 0.2 * i), Vector3(0.02, 0.44, 0.05), CREAM)
	# Elle tricote ; la pelote a roulé par terre.
	mamie = Mamie.new()
	seat.add_child(mamie)
	mamie.position = Vector3(0, 0.76, 0.12)
	mamie.rotation.y = PI
	mamie.settle(world)
	mamie.wool.global_position = to_global(WOOL)
	_spot(Vector3(-2.3, 0, 1.0), 1.5, "Parler à Mamie", _talk)


func _talk() -> void:
	busy = true
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	var story: bool = await mamie.talk_to()
	busy = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	world.player.set_controls_enabled(true)
	if story:
		world.play_intro("album")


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
	_stew = Stew.new()
	add_child(_stew)
	_stew.position = stove + Vector3(0.1, 1.21, 0.18)
	# La bouilloire, à côté.
	var kettle := stove + Vector3(0.36, 1.21, -0.56)
	Props.turned(self, [Vector2(0.12, 0), Vector2(0.19, 0.03), Vector2(0.2, 0.14), Vector2(0.13, 0.25), Vector2(0.05, 0.28), Vector2(0, 0.28)], kettle, Color("6f9fb5"))
	Props.part(self, "ball", kettle + Vector3.UP * 0.31, Vector3.ONE * 0.08, GOLD)
	Props.root(self, [kettle + Vector3(0.14, 0.1, 0), kettle + Vector3(0.24, 0.15, 0), kettle + Vector3(0.29, 0.26, 0)], 0.08, 0.05, Color("6f9fb5"))
	Props.root(self, [kettle + Vector3(-0.13, 0.2, 0), kettle + Vector3(-0.08, 0.42, 0), kettle + Vector3(0.08, 0.42, 0), kettle + Vector3(0.13, 0.2, 0)], 0.04, 0.04, DARK)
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
			var kind := (i + level * 2) % 4
			var jam: Color = [Color("e8823c"), Color("9bbf5c"), Color("d9566a"), Color("f0cf6b")][kind]
			var cloth: Color = [Color("c65a3c"), CREAM, Color("6f83d6"), Color("7e9a5a")][(i * 3 + level) % 4]
			var tall := 0.36 + 0.09 * (i % 3)
			var foot := jar - Vector3.UP * 0.22
			Props.turned(self, [Vector2(0.13, 0), Vector2(0.17, 0.03), Vector2(0.17, tall - 0.06), Vector2(0.12, tall)], foot, jam, 16)
			Props.turned(self, [Vector2(0.19, tall - 0.06), Vector2(0.145, tall - 0.01), Vector2(0.15, tall + 0.05), Vector2(0, tall + 0.08)], foot, cloth, 12)
			Props.turned(self, [Vector2(0.15, tall - 0.015), Vector2(0.165, tall), Vector2(0.15, tall + 0.015)], foot, GOLD, 12)
			# L'étiquette, et ce qu'il y a dedans.
			Props.part(self, "box", foot + Vector3(0.166, tall * 0.44, 0), Vector3(0.02, 0.16, 0.2), CREAM)
			Props.part(self, "ball", foot + Vector3(0.178, tall * 0.44, 0), Vector3(0.012, 0.09, 0.09), jam.darkened(0.12))
	for i in 3:
		var hook := Vector3(wall - 0.1, 3.1, -0.05)
		Props.part(self, "drum", hook + Vector3(0.05, -0.28 * i + 0.6, 0.55 - 0.02 * i), Vector3(0.52 - 0.1 * i, 0.12, 0.52 - 0.1 * i), Color("c98247")).rotation.z = PI / 2
	Props.lamp(self, Vector3(wall + 1.4, 2.7, 1.2), Color("ffcf90"), 5.0, 1.0)
	var pot := _stew.position + Vector3.UP * Stew.LEVEL
	_spot(stove + Vector3(1.5, 0, 0.3), 1.5, "Goûter la soupe", func():
		_stew.stir()
		examine("La marmite", [
			"Soupe de carottes, bouillante. Mamie la surveille du coin de l'oreille.",
			"Dans les assiettes, elle a refroidi. Pas le temps de manger : le Fishodex doit être rempli au plus vite !"],
			[[pot + Vector3(1.25, 1.75, 0.75), pot + Vector3(0, 0.0, 0.12), 40.0], [TABLE + Vector3(0.5, 2.5, 2.2), TABLE + Vector3(0, 0.72, 0.42), 42.0]]))


func _table() -> void:
	_rug(TABLE, 2.5, 0.86, [Color("8d3f3a"), CREAM, Color("b5554a"), Color("8d3f3a"), Color("d9895f"), CREAM, Color("cf7a5a")])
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
		_place(TABLE + out * 0.84 + Vector3.UP * 0.86, -a, KIDS[i][1] if i < 4 else Color("7e9a5a"))
	# Au milieu, un bouquet de fanes et une bougie.
	posy = Node3D.new()
	add_child(posy)
	Props.part(posy, "drum", TABLE + Vector3(-0.1, 1.02, 0), Vector3(0.28, 0.32, 0.28), Color("6fa7b8"))
	for i in 5:
		var stem := Props.part(posy, "ball", TABLE + Vector3(-0.1 + 0.09 * (i - 2), 1.36 - 0.03 * absi(i - 2), 0.05 * (i % 2)), Vector3(0.13, 0.46, 0.1), LEAF if i % 2 else Color("85bf5e"))
		stem.rotation.z = 0.25 * (2 - i)
	Props.part(posy, "drum", TABLE + Vector3(0.28, 0.98, 0.06), Vector3(0.12, 0.24, 0.12), CREAM)
	Props.part(posy, "ball", TABLE + Vector3(0.28, 1.17, 0.06), Vector3(0.09, 0.18, 0.09), Color("ffd35e"), true)
	_spot(TABLE + Vector3(0, 0, 1.75), 0.95, "Regarder la table", func(): examine("La table", [
		"Cinq assiettes. Il y en a toujours eu cinq, jamais sept."],
		[[TABLE + Vector3(0.3, 3.0, 3.0), TABLE + Vector3(0, 0.6, 0.4), 44.0]]))


## Tapis tressé rond, un peu écrasé, ses anneaux du bord au centre et ses franges.
func _rug(at: Vector3, radius: float, flat: float, tints: Array) -> void:
	var rug := Node3D.new()
	add_child(rug)
	rug.position = at
	rug.scale.z = flat
	var n := tints.size()
	for i in n:
		var r := radius * (1.0 - float(i) / n * 0.86)
		Props.turned(rug, [Vector2(r, 0.0), Vector2(r, 0.02 + 0.004 * i), Vector2(0, 0.02 + 0.004 * i)], Vector3.ZERO, tints[i], 64)
		# Une maille sur deux, plus claire : le tressage.
		var knots := int(r * 16.0)
		for k in knots if i % 2 == 0 else 0:
			var a := TAU * k / knots
			var out := r - radius * 0.06
			Props.part(rug, "box", Vector3(cos(a) * out, 0.022 + 0.004 * i, sin(a) * out), Vector3(0.05, 0.008, 0.15), tints[i].lightened(0.22)).rotation.y = -a + 0.6
	for k in 60:
		var a := TAU * k / 60.0
		Props.part(rug, "box", Vector3(cos(a) * (radius + 0.05), 0.012, sin(a) * (radius + 0.05)), Vector3(0.17, 0.014, 0.05), CREAM).rotation.y = -a


## Un couvert : l'assiette creuse bordée de couleur, la soupe figée, la cuillère, le gobelet.
func _place(at: Vector3, turn: float, tint: Color) -> void:
	var spot := Node3D.new()
	add_child(spot)
	spot.position = at
	spot.rotation.y = turn
	Props.turned(spot, [Vector2(0.13, 0), Vector2(0.16, 0.01), Vector2(0.27, 0.075), Vector2(0.28, 0.085), Vector2(0.21, 0.07), Vector2(0.15, 0.03)], Vector3.ZERO, CREAM)
	Props.turned(spot, [Vector2(0.255, 0.084), Vector2(0.27, 0.087)], Vector3.ZERO, tint)
	Stew.surface(spot, 0.2, 0.068, true)
	var slice := Stew.carrot(spot, 0.09)
	slice.position = Vector3(0.05, 0.062, 0.06)
	slice.rotation = Vector3(0.12, 0.4, 0.1)
	Props.part(spot, "ball", Vector3(-0.07, 0.07, -0.03), Vector3(0.05, 0.02, 0.035), Color("5e7d43"))
	# La cuillère posée à droite, une serviette dessous.
	Props.part(spot, "box", Vector3(0.03, 0.008, -0.36), Vector3(0.36, 0.012, 0.16), tint.lightened(0.3))
	Props.part(spot, "box", Vector3(0.1, 0.022, -0.36), Vector3(0.24, 0.018, 0.035), PLANK)
	Props.part(spot, "ball", Vector3(-0.06, 0.028, -0.36), Vector3(0.12, 0.03, 0.085), PLANK)
	Props.turned(spot, [Vector2(0.05, 0), Vector2(0.065, 0.02), Vector2(0.075, 0.15), Vector2(0.06, 0.15), Vector2(0.055, 0.05), Vector2(0, 0.05)], Vector3(-0.3, 0, 0.27), tint, 16)


## Le Fishodex sur sa souche, comme une relique.
func _fishodex() -> void:
	Props.pillar(self, STAND, 0.55, 1.2)
	_rug(STAND, 0.98, 0.86, [Color("5468b8"), CREAM, Color("6f83d6")])
	Props.part(self, "drum", STAND + Vector3(0, 0.5, 0), Vector3(0.86, 0.95, 0.86), LOG)
	for i in 5:
		var a := TAU * i / 5 + 0.3
		Props.root(self, [STAND + Vector3(cos(a) * 0.36, 0.5, sin(a) * 0.36), STAND + Vector3(cos(a) * 0.5, 0.16, sin(a) * 0.5), STAND + Vector3(cos(a) * 0.76, 0.02, sin(a) * 0.76)], 0.2, 0.08, LOG)
	Props.part(self, "drum", STAND + Vector3(0, 0.99, 0), Vector3(1.0, 0.08, 1.0), PLANK)
	Props.part(self, "ball", STAND + Vector3(0, 1.07, 0), Vector3(0.94, 0.24, 0.8), Color("8d3f63"))
	for s: float in [-1.0, 1.0]:
		Props.part(self, "ball", STAND + Vector3(0.45 * s, 1.07, 0.3), Vector3.ONE * 0.12, GOLD, true)
	book = preload("res://assets/models/fishodex.glb").instantiate()
	add_child(book)
	Toon.apply(book)
	Toon.outline(book)
	book.position = STAND + Vector3(0, 1.14, 0.05)
	book.rotation = Vector3(0.28, PI, 0)
	book.scale = Vector3.ONE * 1.25
	Props.lamp(self, STAND + Vector3(0, 2.2, 1.3), Color("ffe6a8"), 3.8, 1.7)
	var cover := STAND + Vector3(0, 1.65, 0)
	_spot(STAND + Vector3(0, 0, 1.0), 1.5, "Examiner le Fishodex", func(): examine("Le Fishodex", [
		"Le Fishodex, sur son coussin. Il est tombé d'une voiture noire, la nuit où Papa et Maman ont disparu.",
		"Mamie a tant relu la première page que le coin en est usé."],
		[[cover + Vector3(0.7, 0.9, 3.0), cover + Vector3(0, -0.25, 0), 38.0], [cover + Vector3(0.1, 0.5, 1.9), cover + Vector3(0, -0.12, 0), 38.0]], 0.9, _read))



## On l'ouvre : la première page d'abord, puis le vrai carnet, celui qu'on a toujours sur soi.
func _read(close: Camera3D) -> void:
	if await Dialogue.ask("Le Fishodex", "Il sent encore le cuir et la vase.", ["L'ouvrir", "Le reposer"]) != 0:
		return
	var page := book.position + Vector3(0, 0.46, 0)
	_glide(close, page + Vector3(-0.36, 0.22, 1.62), page + Vector3(-0.36, 0.0, 0), 40.0, 0.9)
	await leaf(book, true).finished
	await get_tree().create_timer(0.9, false).timeout
	world.hud.show()
	world.hud.open_book("dex")
	await world.hud.book.closed
	await leaf(book, false).finished


## Tourne la couverture du Fishodex : ouverte, elle montre la promesse à gauche et les poissons à droite.
static func leaf(of: Node3D, open_it: bool) -> Tween:
	var cover: Node3D = of.find_child("Couverture", true, false)
	Music.foley("etoffe", -4.0, 1.3)
	var turn := of.create_tween()
	turn.tween_property(cover, "rotation:y", -2.85 if open_it else 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return turn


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


## La toise : un gros tronc fendu, le même pour les quatre. Un trait chacun, de la couleur de son pelage ; à chaque
## anniversaire, le nouveau efface l'ancien.
func _gauge() -> void:
	var at := Vector3(TRUNK.x, 1.32, TRUNK.y)
	# Un bois clair et uni, à quelques fibres près : on doit y lire les traits.
	Props.part(self, "box", at, Vector3(3.10, 2.56, 0.10), Color("efcf9c"))
	for i in 11:
		Props.part(self, "box", at + Vector3(-1.12 + 0.245 * i, 0.5 * sin(i * 2.4), 0.049), Vector3(0.022, 0.7 + 0.45 * absf(sin(i * 1.7)), 0.008), Color("dcb67e"))
	for s: float in [-1.0, 1.0]:
		# L'écorce, de chaque côté, et un nœud du bois.
		var bark := PackedVector3Array()
		for i in 9:
			bark.append(Vector3(at.x + s * (1.56 + 0.035 * sin(i * 2.1 + s)), 0.02 + 0.325 * i, at.z))
		Props.root(self, bark, 0.24, 0.20, DARK)
	for one: Array in [[Vector2(1.12, 0.52), 0.20], [Vector2(-0.55, 0.36), 0.15]]:
		for k in 3:
			Props.part(self, "ball", at + Vector3(one[0].x, one[0].y - 1.0, 0.045 + 0.003 * k), Vector3(1.0, 1.35, 0.03) * one[1] * (1.0 - 0.3 * k), [DARK, Color("c99a5e"), DARK][k])
	for i in 45:
		var long := 0.14 if i % 5 == 0 else 0.07
		Props.part(self, "box", Vector3(at.x - 1.42 + long / 2.0, 0.30 + 0.05 * i, at.z + 0.052), Vector3(long, 0.014, 0.01), DARK)
	for k in 4:
		var line := Node3D.new()
		add_child(line)
		Props.part(line, "box", Vector3(NOTCH / 2.0, 0, 0), Vector3(NOTCH + 0.035, 0.066, 0.012), DARK)
		Props.part(line, "box", Vector3(NOTCH / 2.0, 0, 0.006), Vector3(NOTCH, 0.034, 0.012), Kin.FUR[k])
		notches.append(line)
	measure()


## Pose les quatre traits : « grown », leur taille par rapport à aujourd'hui. Celui de Moutarde se prend au bout des oreilles.
func measure(grown := 1.0) -> void:
	for k in 4:
		notches[k].position = notch_at(k, grown, k == 3)
		notches[k].scale = Vector3.ONE
		notches[k].show()


## Le bout gauche du trait d'un petit, au ras de la tête ou des oreilles.
static func notch_at(k: int, grown: float, ears: bool) -> Vector3:
	return Vector3(TRUNK.x + (k - 1.5) * GAP - NOTCH / 2.0, (2.64 if ears else 2.05) * grown * Kin.LIST[k].size, TRUNK.y + 0.058)


## Ce qui fait qu'on y habite : bouquets d'herbes, écharpes, dessins, la toise, la lumière de la lucarne.
func _cosy() -> void:
	# Au bord de la mezzanine, au-dessus du fourneau : herbes, ail et carottes qui sèchent.
	Props.root(self, [Vector3(-7.75, 2.72, EDGE + 0.32), Vector3(-6.7, 2.6, EDGE + 0.34), Vector3(-5.75, 2.72, EDGE + 0.32)], 0.035, 0.035, CREAM)
	for i in 5:
		var at := Vector3(-7.5 + 0.4 * i, 2.62 - 0.05 * sin(i * 0.8), EDGE + 0.34)
		Props.part(self, "drum", at + Vector3.DOWN * 0.08, Vector3(0.05, 0.16, 0.05), CREAM)
		for k in 5:
			var side := k - 2.0
			match i % 3:
				0: Props.part(self, "ball", at + Vector3(0.05 * side, -0.32 + 0.02 * absf(side), 0.02 * (k % 2)), Vector3(0.09, 0.36, 0.08), LEAF if k % 2 else Color("85bf5e")).rotation.z = 0.16 * side
				1: Props.part(self, "ball", at + Vector3(0.06 * (k % 2) - 0.03, -0.16 - 0.1 * k, 0.03 * (k % 2)), Vector3.ONE * 0.15, Color("f6ead6") if k % 2 else Color("e5cfe0"))
				2: Props.part(self, "ball", at + Vector3(0.05 * side, -0.32 + 0.03 * absf(side), 0), Vector3(0.09, 0.34, 0.09), Color("f08a35")).rotation.z = 0.2 * side
	# Sous la mezzanine : quatre patères, quatre écharpes, et les dessins des petits.
	Props.part(self, "box", Vector3(-1.75, 2.05, BACK + 0.08), Vector3(2.3, 0.16, 0.1), LOG)
	for i in 4:
		var peg := Vector3(-2.62 + 0.58 * i, 2.02, BACK + 0.2)
		var wool: Color = KIDS[i][1]
		Props.part(self, "ball", peg, Vector3.ONE * 0.12, GOLD)
		for s: float in [-1.0, 1.0]:
			var long := 0.78 if s > 0 else 0.6
			for k in 5:
				Props.part(self, "box", peg + Vector3(0.09 * s, -long * (k + 0.5) / 5.0, 0.02 * s), Vector3(0.16, long / 5.0, 0.07), wool if k % 2 else wool.lightened(0.3)).rotation.z = 0.06 * s
		Props.part(self, "ball", peg + Vector3(0, -0.03, 0.03), Vector3(0.3, 0.16, 0.14), wool)
	for i in 3:
		var sheet := Vector3(-0.35 + 0.62 * i, 1.5 + 0.12 * (i % 2), BACK + 0.04)
		Props.part(self, "box", sheet, Vector3(0.5, 0.4, 0.02), CREAM).rotation.z = 0.07 * (1 - i)
		match i:
			0: # Un poisson.
				Props.part(self, "ball", sheet + Vector3(0.03, 0, 0.012), Vector3(0.26, 0.15, 0.02), Color("6f83d6"))
				Props.part(self, "box", sheet + Vector3(-0.13, 0, 0.012), Vector3(0.09, 0.09, 0.012), Color("6f83d6")).rotation.z = PI / 4
			1: # La maison.
				Props.part(self, "ball", sheet + Vector3(0, -0.04, 0.012), Vector3(0.32, 0.22, 0.02), LEAF)
				Props.part(self, "ball", sheet + Vector3(0, -0.06, 0.02), Vector3(0.12, 0.13, 0.02), Color("c65a3c"))
			2: # Le soleil et une carotte.
				Props.part(self, "ball", sheet + Vector3(0.13, 0.08, 0.012), Vector3(0.12, 0.12, 0.02), Color("ffcf4a"))
				Props.part(self, "ball", sheet + Vector3(-0.08, -0.04, 0.012), Vector3(0.09, 0.22, 0.02), Color("f08a35")).rotation.z = 0.5
	Props.lamp(self, Vector3(-0.6, 2.3, -4.0), Color("ffc98a"), 4.2, 1.1)
	_gauge()
	# Le jour tombe en rais de la lucarne.
	var day := smoothstep(5.5, 8.0, Game.time_of_day) * (1.0 - smoothstep(18.0, 20.5, Game.time_of_day))
	if day > 0.3:
		for i in 3:
			var ray := Props.part(self, "box", Vector3(-0.15 + 0.62 * i, 3.0, -2.9 + 0.05 * i), Vector3(0.34 - 0.07 * i, 6.6, 0.02), Color(1.0, 0.92, 0.68, 0.085), true)
			ray.rotation = Vector3(-0.86, 0, 0.1)
	var dust := CPUParticles3D.new()
	dust.amount = 34
	dust.lifetime = 11.0
	dust.preprocess = 11.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(6.5, 2.4, 3.6)
	dust.gravity = Vector3.ZERO
	dust.direction = Vector3(1, 0.4, 0)
	dust.initial_velocity_min = 0.05
	dust.initial_velocity_max = 0.16
	var mote := QuadMesh.new()
	mote.size = Vector2.ONE * 0.035
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1.0, 0.88, 0.6, 0.55)
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mote.material = glow
	dust.mesh = mote
	dust.position = Vector3(0, 3.0, 0.4)
	add_child(dust)


## Derrière la cheminée et à sa gauche, on ne va pas : le garde-manger, fermé de planches, et le grenier
## au-dessus, plein à ras bord.
func _store() -> void:
	var right := HEARTH.x + 1.35
	Props.solid(self, Vector3((right - HALF) / 2, HIGH / 2, (BACK + EDGE) / 2), Vector3(right + HALF, HIGH, EDGE - BACK))
	for y: float in [0.0, LOFT]:
		var tall := 2.7 if y == 0.0 else 1.25
		for i in 4:
			Props.part(self, "box", Vector3(right - 0.06, y + tall / 2, BACK + 0.32 + 0.56 * i), Vector3(0.1, tall - 0.05 * (i % 2), 0.53), PLANK if i % 2 else Color("a8713f"))
		Props.part(self, "box", Vector3(right - 0.02, y + tall * 0.72, BACK + 1.15), Vector3(0.12, 0.13, 2.25), LOG)
	var left := HEARTH.x - 1.3
	for i in 5:
		var wide := (left + HALF) / 5.0
		Props.part(self, "box", Vector3(-HALF + wide * (i + 0.5), 1.36, EDGE - 0.3), Vector3(wide - 0.03, 2.72, 0.1), PLANK if i % 2 else Color("a8713f"))
	for y: float in [0.62, 2.0]:
		Props.part(self, "box", Vector3((left - HALF) / 2, y, EDGE - 0.23), Vector3(left + HALF, 0.15, 0.08), LOG)
	# Caisses, sacs de carottes, citrouilles et la malle des déguisements.
	for one: Array in [[Vector3(-7.6, 0.5, -3.2), 1.0, 0.1], [Vector3(-7.7, 1.38, -3.3), 0.76, -0.2], [Vector3(-6.4, 0.42, -4.6), 0.84, 0.3], [Vector3(-7.7, 0.55, -4.7), 1.1, 0.0]]:
		var box := Node3D.new()
		add_child(box)
		box.position = one[0] + Vector3.UP * LOFT
		box.rotation.y = one[2]
		var side: float = one[1]
		Props.part(box, "box", Vector3.ZERO, Vector3.ONE * side * 0.94, Color("a8713f"))
		for s: float in [-0.5, 0.5]:
			for t: float in [-0.44, 0.44]:
				Props.part(box, "box", Vector3(s * 0.92, t, 0.0) * side, Vector3(0.12, 0.13, 1.0) * side, PLANK)
				Props.part(box, "box", Vector3(0, t, s * 0.96) * side, Vector3(1.0, 0.13, 0.06) * side, PLANK)
	for i in 2:
		var sack := Vector3(-6.45 + 0.62 * i, LOFT, -2.95 - 0.3 * i)
		Props.turned(self, [Vector2(0.24, 0), Vector2(0.36, 0.2), Vector2(0.33, 0.55), Vector2(0.17, 0.74), Vector2(0.25, 0.84), Vector2(0, 0.8)], sack, Color("cdae7c"), 12)
		for k in 4:
			Props.part(self, "ball", sack + Vector3(0.09 * (k - 1.5), 0.9 + 0.04 * (k % 2), 0.04 * (k % 2)), Vector3(0.11, 0.34, 0.11), Color("f08a35")).rotation.z = 0.2 * (1.5 - k)
	for one: Array in [[Vector3(-6.4, 1.02, -4.6), 0.5], [Vector3(-7.62, 1.92, -3.3), 0.42]]:
		for k in 5:
			var a := TAU * k / 5
			Props.part(self, "ball", one[0] + Vector3(cos(a), 0, sin(a)) * one[1] * 0.2 + Vector3.UP * LOFT, Vector3(0.62, 0.72, 0.62) * one[1], Color("e8823c") if k % 2 else Color("f29a4a"))
		Props.part(self, "drum", one[0] + Vector3.UP * (LOFT + 0.42 * one[1]), Vector3(0.12, 0.3, 0.12) * one[1], LEAF)


## Ce que la souris annonce : l'essentiel, le reste se regarde. Les quatre lits d'abord (name_beds).
func _name_things() -> void:
	for i in 4:
		_thing(bed_name(i), Vector3(BEDS[i], LOFT + 0.55, BACK + 1.25), Vector3(1.5, 1.1, 2.4))
	for one: Array in [["Papa et Maman", HEARTH + Vector3(0, 3.4, 0.9), Vector3(1.9, 1.7, 0.3)], ["Mamie", Vector3(-1.75, 1.2, 0.05), Vector3(1.7, 2.4, 1.6)],
		["La marmite", _stew.position + Vector3.UP * 0.25, Vector3(0.8, 0.6, 0.8)], ["Le Fishodex", STAND + Vector3(0, 1.0, 0), Vector3(1.0, 2.0, 1.0)],
		["Dehors", Vector3(0, 0.05, 4.75), Vector3(2.5, 0.2, 1.2)]]:
		_thing(one[0], one[1], one[2])


## Tout ce qui est en bois prend ses veines.
func _grain() -> void:
	var plain := {}
	for color: Color in [LOG, PLANK, PLANK.darkened(0.1), DARK, Color("63432f"), Color("7a5136"), Color("a8713f"), Color("e2b67c")]:
		plain[Props.material(color)] = Props.wood(color)
	for one: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if plain.has(one.material_override):
			one.material_override = plain[one.material_override]


# --- Vie de la maison ------------------------------------------------------------------

func _leave() -> void:
	busy = true
	world.player.set_process_unhandled_input(true)
	world.leave_room(Burrow.SPOT)


func _process(delta: float) -> void:
	_clock += delta
	var t := _clock if Game.motion else 0.0
	_fire.light_energy = 2.3 + 0.3 * sin(t * 11.0) + 0.2 * sin(t * 6.7)
	_browse()


func _unhandled_input(event: InputEvent) -> void:
	if busy or world.travelling or Transition.busy or Dialogue.active:
		return
	if event.is_action_pressed("interact") and _near:
		get_viewport().set_input_as_handled()
		_near.act.call()
