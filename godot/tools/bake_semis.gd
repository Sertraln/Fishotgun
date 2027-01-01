extends SceneTree
## Sème le décor des nouvelles zones : assets/models/semis.scn (un lot par modèle et par carré de 40 m, avec ses
## collisions) et assets/data/sapins.csv (les sapins, qu'on plante un par un : ils se laissent secouer).
## Une graine ne prend que si toute sa place est libre : dans sa zone, au sec, à plat, hors des chemins, des bâtiments,
## de leurs portes et de tout ce qui pousse déjà. À relancer si le relief, les chemins ou bourgs.gd changent, puis
## réimporter ; tests/decor_run.gd vérifie le résultat.
## xvfb-run godot --path godot --rendering-driver opengl3 --script res://tools/bake_semis.gd
## (avec un affichage : sans lui, Godot ne garde pas la place des lots.)

const OUT := "res://assets/models/semis.scn"
const PINES := "res://assets/data/sapins.csv"
const TILE := 40.0
## Les coins du centre, chacun ses arbres : centre et demi-axes d'un ovale.
const PLACE := Vector4(-23, 6, 30, 27)     # la place : fleurs, buissons taillés
const HAMEAU := Vector4(-64, -33, 32, 24)  # les terriers : pommiers et baies
const BOIS := Vector4(-112, -62, 26, 46)   # le bois de bouleaux
const OUEST := Vector4(-108, 8, 26, 22)
const PRE := Vector4(-108, 62, 28, 42)     # la grande prairie en fleurs
const ALLEE := Vector4(-13, 60, 15, 34)    # entre les deux lacs
const NORD := Vector4(28, -44, 46, 18)
const EST := Vector4(62, -10, 26, 38)      # les vieux chênes et les rochers
const SUD := Vector4(-40, 118, 50, 28)     # le bois sombre
const SUD_EST := Vector4(32, 88, 30, 22)
## Ce que couvre la tête d'un arbre, et la place qu'il garde à son pied : on se met à son ombre, mais deux têtes ne se touchent pas.
const CROWNS := {"arbre_chene": [2.85, 0.9], "arbre_bouleau": [1.8, 0.7], "arbre_cerisier": [2.9, 0.9], "arbre_pommier": [2.0, 0.9], "arbre_saule": [2.6, 2.5], "pine": [1.8, 1.8]}
## Modèle : combien, place qu'il prend, taille min et max, rayon solide (0 : on passe à travers), vu jusqu'à, et la
## manière : "" partout, "lac" au bord de l'eau, "bois" en bosquets, "pre" en nappes, ou un coin de pays.
const CROPS := {
	Pays.CENTRE: [
		# Les arbres : un seul cerisier par endroit, celui qu'on va voir.
		["arbre_cerisier", 1, 1.5, 1.05, 1.05, 0.34, 200.0, Vector4(-58, 53, 2, 2)], ["arbre_cerisier", 1, 1.5, 1.1, 1.1, 0.34, 200.0, Vector4(-110, -64, 4, 4)],
		["arbre_cerisier", 1, 1.5, 1.05, 1.05, 0.34, 200.0, Vector4(24, 80, 4, 4)], ["arbre_cerisier", 1, 1.5, 0.95, 0.95, 0.34, 200.0, Vector4(-8, 12, 5, 6)],
		["arbre_saule", 13, 1.5, 0.85, 1.1, 0.42, 200.0, "lac"],
		["arbre_chene", 5, 2.2, 0.8, 1.0, 0.4, 200.0, PLACE], ["arbre_chene", 9, 2.2, 0.85, 1.15, 0.4, 200.0, ALLEE], ["arbre_chene", 16, 2.2, 0.85, 1.25, 0.4, 200.0, EST],
		["arbre_chene", 10, 2.2, 0.85, 1.2, 0.4, 200.0, NORD], ["arbre_chene", 7, 2.2, 0.9, 1.25, 0.4, 200.0, PRE], ["arbre_chene", 7, 2.2, 0.85, 1.15, 0.4, 200.0, SUD_EST],
		["arbre_bouleau", 36, 1.6, 0.8, 1.25, 0.26, 200.0, BOIS], ["arbre_bouleau", 12, 1.6, 0.8, 1.15, 0.26, 200.0, OUEST], ["arbre_bouleau", 8, 1.6, 0.8, 1.15, 0.26, 200.0, SUD_EST],
		["arbre_bouleau", 6, 1.6, 0.8, 1.15, 0.26, 200.0, NORD],
		["arbre_pommier", 10, 1.7, 0.85, 1.1, 0.32, 200.0, HAMEAU], ["arbre_pommier", 5, 1.7, 0.85, 1.05, 0.32, 200.0, PLACE], ["arbre_pommier", 5, 1.7, 0.85, 1.1, 0.32, 200.0, ALLEE],
		["pine", 14, 2.0, 0.9, 1.4, 0.0, 0.0, SUD],
		["buisson_baies", 14, 1.2, 0.8, 1.2, 0.0, 120.0, HAMEAU], ["buisson_baies", 10, 1.2, 0.8, 1.3, 0.0, 120.0, EST], ["buisson_baies", 10, 1.2, 0.8, 1.2, 0.0, 120.0, BOIS],
		["buisson_rose", 14, 1.2, 0.75, 1.1, 0.0, 120.0, PLACE], ["buisson_rose", 10, 1.2, 0.8, 1.2, 0.0, 120.0, ALLEE], ["buisson_rose", 6, 1.2, 0.8, 1.1, 0.0, 120.0, HAMEAU],
		["buisson_bleu", 8, 1.2, 0.75, 1.1, 0.0, 120.0, PLACE], ["buisson_bleu", 10, 1.2, 0.8, 1.2, 0.0, 120.0, PRE], ["buisson_bleu", 10, 1.2, 0.8, 1.2, 0.0, 120.0, SUD_EST],
		["tronc_mousse", 5, 1.5, 0.9, 1.15, 0.7, 100.0, BOIS], ["tronc_mousse", 3, 1.5, 0.9, 1.15, 0.7, 100.0, SUD], ["tronc_mousse", 2, 1.5, 0.9, 1.15, 0.7, 100.0, EST],
		["rocher_mousse", 14, 1.2, 0.6, 1.25, 0.8, 130.0, EST], ["rocher_mousse", 12, 1.2, 0.6, 1.25, 0.8, 130.0, NORD], ["rocher_mousse", 5, 1.2, 0.6, 1.1, 0.8, 130.0, PRE],
		["rocher_mousse", 8, 1.2, 0.6, 1.2, 0.8, 130.0, SUD], ["rocher_mousse", 8, 1.2, 0.6, 1.2, 0.8, 130.0, BOIS], ["rocher_mousse", 12, 1.2, 0.5, 0.9, 0.8, 130.0, "lac"],
		["champignon", 26, 0.8, 0.7, 1.3, 0.3, 80.0, BOIS], ["champignon", 18, 0.8, 0.7, 1.3, 0.3, 80.0, SUD],
		["fougere", 80, 0.9, 0.6, 1.0, 0.0, 75.0, BOIS], ["fougere", 50, 0.9, 0.6, 1.0, 0.0, 75.0, SUD],
		["fleurs_pre_a", 272, 0.6, 1.1, 1.75, 0.0, 65.0, PRE], ["fleurs_pre_a", 72, 0.6, 1.1, 1.75, 0.0, 65.0, PLACE], ["fleurs_pre_a", 208, 0.6, 1.1, 1.75, 0.0, 65.0, "pre"],
		["fleurs_pre_b", 256, 0.6, 1.1, 1.75, 0.0, 65.0, PRE], ["fleurs_pre_b", 96, 0.6, 1.1, 1.75, 0.0, 65.0, OUEST], ["fleurs_pre_b", 160, 0.6, 1.1, 1.75, 0.0, 65.0, "pre"],
		["fleurs_pre_c", 72, 0.6, 1.1, 1.75, 0.0, 65.0, PLACE], ["fleurs_pre_c", 96, 0.6, 1.1, 1.75, 0.0, 65.0, HAMEAU], ["fleurs_pre_c", 160, 0.6, 1.1, 1.75, 0.0, 65.0, "pre"],
		["herbe_folle", 120, 0.5, 0.8, 1.3, 0.0, 60.0, PRE], ["herbe_folle", 220, 0.5, 0.8, 1.2, 0.0, 60.0, "pre"],
		["herbe_haute", 1100, 0.5, 0.7, 1.4, 0.0, 60.0, "pre"], ["galets_pre", 170, 0.5, 0.7, 1.4, 0.0, 60.0, ""]],
	Pays.RUCHE: [
		["fleur_d", 34, 0.9, 0.8, 1.2, 0.3, 150.0, "bois"], ["fleur_a", 26, 0.9, 0.7, 1.2, 0.28, 150.0, "bois"], ["fleur_f", 22, 0.9, 0.7, 1.2, 0.28, 150.0, "bois"], ["fleur_g", 26, 0.9, 0.7, 1.2, 0.28, 150.0, "bois"],
		["fleur_b", 24, 0.9, 0.7, 1.2, 0.26, 150.0, "bois"], ["fleur_h", 24, 0.9, 0.7, 1.2, 0.26, 150.0, "bois"], ["fleur_i", 18, 0.9, 0.7, 1.2, 0.26, 150.0, "bois"],
		["fleur_e", 34, 0.9, 0.75, 1.2, 0.22, 150.0, ""], ["fleur_c", 44, 1.0, 0.75, 1.15, 0.25, 130.0, "lac"],
		["feuillage", 60, 1.3, 0.7, 1.2, 0.0, 95.0, "lac"], ["feuillage", 70, 1.3, 0.7, 1.2, 0.0, 95.0, "bois"], ["bouton", 70, 0.8, 0.7, 1.3, 0.2, 95.0, "bois"],
		["cire_sauvage", 60, 1.4, 0.6, 1.35, 1.0, 130.0, ""], ["champignon", 110, 0.8, 0.8, 1.7, 0.3, 80.0, "bois"], ["fougere", 620, 0.95, 0.7, 1.25, 0.0, 75.0, "bois"],
		["touffe_miel", 900, 0.5, 0.8, 1.3, 0.0, 60.0, "pre"], ["fleurettes_a", 640, 0.55, 0.8, 1.25, 0.0, 65.0, "pre"], ["fleurettes_b", 600, 0.55, 0.8, 1.25, 0.0, 65.0, "pre"]],
	Pays.DESERT: [
		["os_poisson", 7, 4.6, 0.9, 1.35, 0.9, 150.0, ""], ["palmier", 62, 2.2, 0.85, 1.25, 0.35, 150.0, "lac"],
		["rocher_sable", 85, 1.7, 0.6, 1.5, 1.05, 130.0, ""], ["cactus_a", 75, 1.5, 0.8, 1.3, 0.45, 130.0, "bois"], ["cactus_b", 75, 1.1, 0.8, 1.35, 0.6, 110.0, "bois"],
		["cactus_c", 80, 0.8, 0.8, 1.4, 0.55, 90.0, ""], ["tas_epices", 16, 1.5, 0.8, 1.2, 0.8, 90.0, "lac"], ["arbre_mort", 16, 1.5, 0.9, 1.25, 0.3, 120.0, ""],
		["herbe_seche", 520, 0.7, 0.7, 1.2, 0.0, 60.0, "pre"], ["cailloux_sable", 420, 0.55, 0.7, 1.4, 0.0, 60.0, ""]],
	Pays.MINE: [
		["rocher_mine", 130, 1.7, 0.6, 1.4, 1.15, 130.0, ""], ["argent", 60, 1.2, 0.6, 1.2, 0.7, 120.0, "bois"], ["arbre_mort", 34, 1.5, 0.8, 1.2, 0.3, 120.0, ""],
		["butte_taupe", 85, 1.0, 0.7, 1.3, 0.0, 80.0, "bois"], ["eclats_mine", 520, 0.55, 0.7, 1.4, 0.0, 60.0, ""]],
	Pays.GLACE: [
		["pine", 175, 2.1, 0.85, 1.5, 0.0, 0.0, "bois"], ["cristal_a", 46, 1.4, 0.7, 1.3, 0.8, 130.0, "lac"], ["cristal_b", 60, 0.9, 0.7, 1.4, 0.45, 100.0, "lac"],
		["rocher_neige", 80, 1.5, 0.6, 1.5, 0.95, 120.0, ""], ["congere", 95, 1.9, 0.7, 1.4, 0.0, 100.0, ""], ["arbre_mort", 14, 1.5, 0.8, 1.1, 0.3, 110.0, ""],
		["herbe_givre", 620, 0.55, 0.8, 1.3, 0.0, 60.0, "pre"]],
	Pays.VOLCAN: [
		["orgues", 40, 1.5, 0.7, 1.5, 1.1, 130.0, "bois"], ["bloc_volcan", 50, 1.7, 0.6, 1.3, 1.1, 120.0, ""], ["bombe_lave", 14, 1.6, 0.7, 1.3, 1.1, 110.0, ""],
		["arbre_mort", 40, 1.5, 0.8, 1.3, 0.3, 120.0, ""], ["obsidienne", 24, 1.1, 0.7, 1.4, 0.6, 110.0, "bois"],
		["pousse_cendre", 420, 0.6, 0.8, 1.3, 0.0, 60.0, "pre"], ["cailloux_volcan", 460, 0.6, 0.7, 1.4, 0.0, 60.0, ""]],
}
## Les champs de la Ruche, semés en rangs avant tout le reste : on y entre, et l'on s'y perd. Un modèle par rang, à tour de rôle ;
## centre et demi-axes ; écart dans le rang, entre les rangs ; angle ; clairières, laissées vides pour y cacher des choses.
const FIELDS := [
	[["champ_lavande"], Vector4(-174, -68, 16, 12), 0.95, 1.1, 0.25, [Vector2(-181, -66), Vector2(-168, -73)]],
	[["champ_tournesol"], Vector4(-215, -64, 15, 20), 0.95, 1.2, -0.2, [Vector2(-218, -72), Vector2(-212, -55)]],
	[["champ_tulipe_a", "champ_tulipe_a", "champ_tulipe_b", "champ_tulipe_b", "champ_tulipe_c", "champ_tulipe_c"], Vector4(-148, 33, 11, 21), 0.95, 1.1, 0.12, [Vector2(-147, 40), Vector2(-150, 26)]],
	[["champ_coquelicot"], Vector4(-190, -164, 24, 17), 1.05, 1.15, 0.4, [Vector2(-197, -168), Vector2(-182, -160)]],
	[["champ_coquelicot"], Vector4(-217, -31, 10, 8), 1.05, 1.15, -0.3, []],
]
const GLADE := 2.3
## Des groupes composés : combien, l'écart entre leurs cœurs, puis qui s'y serre, du plus grand au plus petit : modèles tirés au
## sort, combien, à quelle distance du cœur, taille, place au sol, rayon solide, vu jusqu'à.
const CLUMPS := {
	Pays.RUCHE: [190, 6.4, [
		[["fleur_d", "fleur_a", "fleur_f", "fleur_g", "fleur_e", "fleur_b", "fleur_h"], 1, Vector2(0, 0.5), Vector2(1.45, 1.95), 0.7, 0.3, 170.0],
		[["fleur_a", "fleur_f", "fleur_g", "fleur_b", "fleur_h", "fleur_i", "fleur_d", "fleur_e"], 3, Vector2(1.5, 3.2), Vector2(0.95, 1.35), 0.7, 0.28, 150.0],
		[["fleur_b", "fleur_h", "fleur_i", "fleur_e", "fleur_a", "fleur_c"], 3, Vector2(2.0, 4.2), Vector2(0.55, 0.85), 0.7, 0.24, 130.0],
		[["feuillage"], 3, Vector2(1.0, 3.6), Vector2(0.75, 1.35), 0.85, 0.0, 95.0],
		[["bouton"], 2, Vector2(1.6, 4.4), Vector2(0.7, 1.3), 0.6, 0.2, 95.0],
		[["champignon"], 1, Vector2(1.6, 4.4), Vector2(0.8, 1.6), 0.8, 0.3, 80.0],
		[["fougere"], 4, Vector2(1.2, 4.8), Vector2(0.7, 1.2), 0.65, 0.0, 75.0]]],
	Pays.VOLCAN: [62, 9.0, [
		[["orgues", "bloc_volcan", "orgues"], 1, Vector2(0, 0.3), Vector2(1.35, 1.8), 1.5, 1.1, 150.0],
		[["bloc_volcan", "orgues"], 2, Vector2(2.4, 4.2), Vector2(0.7, 1.05), 1.4, 1.1, 130.0],
		[["obsidienne", "bombe_lave", "obsidienne"], 1, Vector2(2.2, 4.0), Vector2(0.9, 1.4), 1.3, 0.8, 120.0],
		[["cailloux_volcan"], 4, Vector2(1.8, 5.2), Vector2(0.8, 1.4), 0.6, 0.0, 65.0],
		[["pousse_cendre"], 4, Vector2(2.0, 5.4), Vector2(0.9, 1.3), 0.55, 0.0, 65.0]]],
}
## Les champs sont rangés par carrés plus petits : il y en a tant qu'on ne dessine que ceux d'à côté.
const PLOT := 20.0
## Les plantes de la Ruche ne sont dessinées par ces lots que de nom : scripts/flore.gd choisit leur finesse.

var dice := RandomNumberGenerator.new()
var drift := FastNoiseLite.new()
## Ce qui occupe déjà le terrain, rangé par cases de 5 m : x, z, rayon.
var taken := {}
var plots := []
## Les grands lieux du volcan : rien n'y tombe.
var wide: Array[Vector3] = []
var bridge: GDScript
## Les corolles déjà en place : leur milieu et leur rayon, leur pied ; rangées par cases de 8 m.
var heads := {}
var _shapes := {}
var yard := {}
## Les têtes des arbres du centre : x, z, rayon.
var crowns: Array[Vector3] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	dice.seed = 77
	drift.seed = 12
	drift.frequency = 0.045
	_mark_plots()
	_mark_old()
	await _mark_world()
	var lots := {}
	var pines: Array[String] = ["x;z;size;zone"]
	for one in _ring():
		pines.append("%.2f;%.2f;%.2f;%d" % [one.x, one.y, dice.randf_range(1.0, 1.4), Pays.CENTRE])
	_fields(lots)
	for who: int in CROPS:
		# Chaque zone a son propre tirage : en changer une ne déplace rien chez les autres.
		dice.seed = 77 + who
		var land := _land(who)
		if CLUMPS.has(who):
			_clumps(lots, who, land)
		if who == Pays.VOLCAN:
			_flank(lots)
		if who == Pays.CENTRE:
			_shore(lots)
		# Les plus gros d'abord : le petit se glisse dans ce qui reste.
		for crop: Array in CROPS[who]:
			var sown := 0
			var tries := 0
			while sown < crop[1] and tries < (int(crop[1]) * 60 + 2000) * (6 if crop[7] is String and crop[7] == "lac" else 1):
				tries += 1
				var p := Vector2.ZERO
				if crop[7] is Vector4:
					p = Vector2(crop[7].x, crop[7].y) + Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf()) * Vector2(crop[7].z, crop[7].w)
				else:
					p = land[dice.randi() % land.size()] + Vector2(dice.randf() - 0.5, dice.randf() - 0.5)
				if crop[7] is String and not _likes(p, crop[7], who):
					continue
				# Une sorte de fleur par nappe.
				if String(crop[0]).begins_with("fleurs_pre") and drift.get_noise_2dv(p * 2.2 + Vector2(700 * String(crop[0]).unicode_at(11), 0)) < 0.0:
					continue
				var size := dice.randf_range(crop[3], crop[4])
				var crown: Array = CROWNS.get(crop[0], []) if who == Pays.CENTRE else []
				if crown and crowns.any(func(one: Vector3) -> bool: return p.distance_to(Vector2(one.x, one.y)) < one.z + crown[0] * size):
					continue
				var foot := _room(p, float(crop[2]) * size, maxf(float(crop[5]), 0.35) * size, who)
				var yaw := _facing(p, crop[0])
				if foot == INF or not _blooms(p, foot, crop[0], size, yaw):
					continue
				_take(p, float(crown[1] if crown else crop[2]) * size)
				if crown:
					crowns.append(Vector3(p.x, p.y, crown[0] * size))
				sown += 1
				# Contre une muraille : la place reste vide, sans changer le tirage des suivants.
				if Pays.rampart(p, float(crop[2]) * size):
					continue
				if crop[0] == "pine":
					# Pas une branche dans la muraille de glace.
					if range(8).any(func(k: int) -> bool: return Pays.ward(p.x + cos(k * PI / 4.0) * (1.75 * size + 2.0), p.y + sin(k * PI / 4.0) * (1.75 * size + 2.0)) != Pays.ward(p.x, p.y)):
						continue
					pines.append("%.2f;%.2f;%.2f;%d" % [p.x, p.y, size, who])
					continue
				var key := [crop[0], Vector2i((p / TILE).floor())]
				if not lots.has(key):
					lots[key] = {"crop": crop, "poses": []}
				# Les arbres du centre ne sont pas tous de la même taille ni du même élan ; un buisson s'enfonce dans son herbe.
				var tall := size * (dice.randf_range(0.86, 1.18) if crown else 1.0)
				var sunk := 0.16 * size if String(crop[0]).begins_with("buisson") else 0.04
				lots[key].poses.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size, tall, size)), Vector3(p.x, foot - sunk, p.y)))
			print("%-15s zone %d : %d sur %d" % [crop[0], who, sown, crop[1]])
	var file := FileAccess.open(PINES, FileAccess.WRITE)
	file.store_string("\n".join(pines) + "\n")
	file.close()
	save(lots, OUT)
	quit()


## Des rangs serrés, un peu tremblés, sur un ovale aux bords mous ; ni sur un chemin ni dans une clairière.
func _fields(lots: Dictionary) -> void:
	for field: Array in FIELDS:
		var mid := Vector2(field[1].x, field[1].y)
		var half := Vector2(field[1].z, field[1].w)
		var sown: Array[Vector2] = []
		# Un champ de tournesols regarde tout entier du même côté : vers le chemin.
		var sun: float = _to_road(mid) if "champ_tournesol" in field[0] else field[4]
		var rows := int(half.length() / field[3]) + 1
		for row in range(-rows, rows + 1):
			for k in range(-rows * 2, rows * 2 + 1):
				var p := mid + Vector2(k * field[2] + 0.5 * field[2] * (row % 2), row * field[3]).rotated(field[4]) + Vector2(dice.randf_range(-0.14, 0.14), dice.randf_range(-0.14, 0.14))
				var q := (p - mid) / half
				var a := q.angle()
				if q.length() > 0.92 + 0.08 * sin(3.0 * a + mid.x) + 0.05 * sin(7.0 * a) or field[5].any(func(glade: Vector2) -> bool: return p.distance_to(glade) < GLADE):
					continue
				var foot := _room(p, 0.45, 0.35, Pays.RUCHE)
				if foot == INF:
					continue
				sown.append(p)
				var model: String = field[0][posmod(row, field[0].size())]
				var key := [model, Vector2i((p / PLOT).floor())]
				if not lots.has(key):
					lots[key] = {"crop": [model, 0, 0.0, 0.0, 0.0, 0.0, 85.0, ""], "poses": []}
				var size := dice.randf_range(0.86, 1.14)
				lots[key].poses.append(Transform3D(Basis(Vector3.UP, dice.randf_range(-0.5, 0.5) * (0.6 if "champ_tournesol" in field[0] else 1.0) + sun).scaled(Vector3(size, size * dice.randf_range(0.9, 1.08), size)), Vector3(p.x, foot - 0.04, p.y)))
		# Rien d'autre dedans, et les clairières restent vides.
		for p in sown:
			_take(p, 0.5)
		for glade: Vector2 in field[5]:
			_take(glade, GLADE)
		print("%-15s champ : %d pieds" % [field[0][0], sown.size()])


## Des massifs : autour d'un cœur, les plus grands d'abord, puis ce qui se serre à leur pied.
func _clumps(lots: Dictionary, who: int, land: PackedVector2Array) -> void:
	var hearts: Array[Vector2] = []
	var count := 0
	for tries in 60000:
		if hearts.size() >= CLUMPS[who][0]:
			break
		var heart := land[dice.randi() % land.size()] + Vector2(dice.randf() - 0.5, dice.randf() - 0.5)
		if hearts.any(func(one: Vector2) -> bool: return one.distance_to(heart) < CLUMPS[who][1]):
			continue
		var first := true
		for layer: Array in CLUMPS[who][2]:
			for i in layer[1]:
				for again in 1 if first else 26:
					var p := heart + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(layer[2].x, layer[2].y)
					var model: String = layer[0][dice.randi() % layer[0].size()]
					var size := dice.randf_range(layer[3].x, layer[3].y)
					var foot := _room(p, float(layer[4]) * size, maxf(layer[5], 0.35) * size, who)
					var yaw := _facing(p, model)
					if foot == INF or Pays.rampart(p, float(layer[4]) * size) or not _blooms(p, foot, model, size, yaw):
						continue
					_take(p, float(layer[4]) * size)
					# Un seul lot par modèle et par carré, quel que soit l'étage.
					var key := [model, Vector2i((p / TILE).floor())]
					if not lots.has(key):
						lots[key] = {"crop": [model, 0, 0.0, 0.0, 0.0, layer[5], layer[6], ""], "poses": []}
					lots[key].poses.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(p.x, foot - 0.04, p.y)))
					count += 1
					if first:
						hearts.append(heart)
						first = false
					break
				if first:
					break
			if first:
				break
	print("massifs zone %d : %d, %d pieds" % [who, hearts.size(), count])


## Les flancs du cône : des blocs roulés là, à demi pris dans la cendre, loin du sentier, de la lave et de l'entrée.
func _flank(lots: Dictionary) -> void:
	var set: Array[Vector2] = []
	for tries in 6000:
		if set.size() >= 26:
			break
		var p := Volcano.PEAK + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(15.0, 31.0)
		var size := dice.randf_range(0.7, 1.7)
		if set.any(func(one: Vector2) -> bool: return one.distance_to(p) < 4.6) or Volcano.shut(p) < 1.2 * size + 1.0:
			continue
		var free := true
		for i in 9:
			var q := p + (Vector2.from_angle(TAU * i / 8.0) * 1.3 * size if i else Vector2.ZERO)
			free = free and Volcano.shape(q.x, q.y, 0.0).z < 0.02 and Trails.worn(q.x, q.y) < 0.05 and Pays.height(q.x, q.y) > Volcano.LEVEL + 0.5
		if not free:
			continue
		set.append(p)
		var key := ["bloc_volcan", Vector2i((p / TILE).floor())]
		if not lots.has(key):
			lots[key] = {"crop": [key[0], 0, 0.0, 0.0, 0.0, 1.1, 150.0, ""], "poses": []}
		# Couché sur la pente et bien pris dedans : ses éclats la touchent aussi.
		var up := Vector3(Pays.height(p.x - 1.0, p.y) - Pays.height(p.x + 1.0, p.y), 2.0, Pays.height(p.x, p.y - 1.0) - Pays.height(p.x, p.y + 1.0)).normalized()
		var lying := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, dice.randf() * TAU)
		lots[key].poses.append(Transform3D(lying.scaled(Vector3.ONE * size), Vector3(p.x, Pays.height(p.x, p.y), p.y) - up * 0.22 * size))
	print("flancs du volcan : %d" % set.size())
	print(set.map(func(p): return "%d:%d:%.1f" % [rad_to_deg((p - Volcano.PEAK).angle()), p.distance_to(Volcano.PEAK), Pays.height(p.x, p.y)]))


## Au bord des lacs du centre : des roseaux dans l'eau basse, des nénuphars un peu plus loin ; jamais là où l'on pêche.
func _shore(lots: Dictionary) -> void:
	var free: Array[Vector2] = []
	for row in root.get_node("Game").read_csv("res://assets/data/pdpeche.csv"):
		free.append(Vector2(float(row.x), float(row.z)))
		free.append(Vector2(float(row.bank_x), float(row.bank_z)))
	var wet := PackedVector2Array()
	for x in range(-105, 75):
		for z in range(-32, 88):
			if Pays.zone(x, z) == Pays.CENTRE and Trails.depth(x, z) > 0.2:
				wet.append(Vector2(x, z))
	# Des touffes : combien, combien dans chacune, de quelle distance à quelle distance de la rive, écart entre deux pieds.
	for crop: Array in [["roseaux", 34, 5, 0.25, 1.3, 0.75, 0.8, 1.25, 90.0], ["nenuphar", 15, 4, 2.4, 7.0, 1.9, 0.8, 1.2, 90.0], ["nenuphar_fleur", 15, 2, 2.4, 7.0, 1.9, 0.8, 1.1, 90.0]]:
		var count := 0
		var hearts := 0
		for tries in 9000:
			if hearts >= crop[1]:
				break
			var heart := wet[dice.randi() % wet.size()]
			if not _wet(heart, crop, free):
				continue
			hearts += 1
			for i in crop[2]:
				for again in 30:
					var p := heart + Vector2.from_angle(dice.randf() * TAU) * dice.randf() * 3.2
					if not _wet(p, crop, free):
						continue
					_take(p, crop[5] * 0.5)
					var key := [crop[0], Vector2i((p / TILE).floor())]
					if not lots.has(key):
						lots[key] = {"crop": [crop[0], 0, 0.0, 0.0, 0.0, 0.0, crop[8], ""], "poses": []}
					lots[key].poses.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(crop[6], crop[7])), Vector3(p.x, water(p), p.y)))
					count += 1
					break
		print("%-15s rives : %d" % [crop[0], count])


func _wet(p: Vector2, crop: Array, free: Array[Vector2]) -> bool:
	var far := Trails.depth(p.x, p.y)
	if far < crop[3] or far > crop[4] or Pays.height(p.x, p.y) > water(p) - 0.05 or free.any(func(one: Vector2) -> bool: return one.distance_to(p) < 6.5):
		return false
	var cell := Vector2i((p / 5.0).floor())
	for x in range(-2, 3):
		for y in range(-2, 3):
			for one: Vector3 in taken.get(cell + Vector2i(x, y), []):
				if p.distance_to(Vector2(one.x, one.y)) < one.z + crop[5] * 0.5:
					return false
	return true


## Un tournesol et une marguerite regardent le chemin le plus proche ; le reste, n'importe où.
func _facing(p: Vector2, model: String) -> float:
	var free: float = {"fleur_d": 0.5, "fleur_a": 1.1, "fleur_f": 1.1, "fleur_g": 1.1}.get(model, PI)
	return _to_road(p) + dice.randf_range(-free, free)


func _to_road(p: Vector2) -> float:
	for far in range(3, 40, 3):
		for i in 16:
			var way := Vector2.from_angle(TAU * i / 16.0)
			if Trails.worn(p.x + way.x * far, p.y + way.y * far) > 0.3:
				return atan2(-way.x, -way.y)
	return 0.0


## Vrai si sa corolle a la place : elle ne traverse ni une autre corolle, ni une tige, ni un mur. Elle est alors retenue.
func _blooms(p: Vector2, foot: float, model: String, size: float, yaw: float) -> bool:
	if not model.begins_with("fleur_") and model != "bouton":
		return true
	if not _shapes.has(model):
		var points: PackedVector3Array = Bourgs.mesh(model).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var tall := Bourgs.mesh(model).get_aabb().end.y
		var box := AABB()
		for v in points:
			if v.y > tall * (0.62 if model != "fleur_c" else 0.55):
				box = box.expand(v) if box.size != Vector3.ZERO or box.position != Vector3.ZERO else AABB(v, Vector3.ZERO)
		# Une tulipe est plus haute que large : sa boule la contient toute.
		_shapes[model] = [box.get_center(), maxf(maxf(box.size.x, box.size.z), box.size.y * 0.9) * 0.5]
	var root := Vector3(p.x, foot, p.y)
	var heart: Vector3 = root + Basis(Vector3.UP, yaw) * (_shapes[model][0] * size)
	var r: float = _shapes[model][1] * size
	var at := Vector2(heart.x, heart.z)
	if Pays.rampart(at, r) or yard.get(Vector2i((at / TILE).floor()), []).any(func(plot: Array) -> bool: return Bourgs.gap(at, plot) < r + 0.3):
		return false
	var cell := Vector2i((at / 8.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for one: Array in heads.get(cell + Vector2i(x, y), []):
				if heart.distance_to(one[0]) < r + one[1] + 0.05 \
						or heart.distance_to(Geometry3D.get_closest_point_to_segment(heart, one[2], one[0])) < r + 0.2 \
						or one[0].distance_to(Geometry3D.get_closest_point_to_segment(one[0], root, heart)) < one[1] + 0.2:
					return false
	heads.get_or_add(cell, []).append([heart, r, root])
	return true


## Tout ce que le jeu pose lui-même (volcano.gd, les histoires…), relevé dans le vrai monde.
func _mark_world() -> void:
	for one: Array in [[Volcano.TOWN, 26.0], [Volcano.PEAK, 31.0], [Volcano.NEST, 8.0], [Volcano.CAVE_DOOR, 9.0], [Volcano.MOUND, 13.0], [Volcano.CRATER_DOOR, 6.0], [Volcano.QUAY, 8.0], [Volcano.BEETLE, 6.0], [Volcano.FORD_FROM, 5.0], [Volcano.FORD_TO, 5.0]]:
		wide.append(Vector3(one[0].x, one[0].y, one[1]))
	for g: Vector3 in Volcano.GEYSERS + [Volcano.DEAD]:
		wide.append(Vector3(g.x, g.y, g.z + 6.0))
	bridge = load("res://scripts/bridge.gd")
	var game: Node = root.get_node("Game")
	game.profile = "user://semis.cfg"
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	# Chargée ici : elle a besoin des autoloads.
	var town: GDScript = load("res://scripts/contes/byzzance.gd")
	for spot: Vector2 in town.BEDS + town.ROW + [town.THRONE, town.UNION, town.PUMP, town.VALVE]:
		_take(spot, 2.0)
	for pool: Vector3 in town.PUDDLES:
		_take(Vector2(pool.x, pool.y), pool.z * 1.15)
	# Le parvis reste ouvert : de la place, on voit la porte du palais et qui se tient devant.
	for q in [0.2, 0.5, 0.8]:
		_take(town.THRONE.lerp(town.SQUARE, q), 4.2)
	# Le trajet du piment, au Désert : un cactus dessus, et la quête est bloquée.
	for line: Array in [load("res://scripts/contes/sable.gd").ROAD]:
		for i in line.size() - 1:
			for k in 11:
				_take(line[i].lerp(line[i + 1], k / 10.0), 2.4)
	# Au centre : les collines des terriers, la route du bus de la fin et le tour de caméra de l'accueil.
	for home: Array in load("res://scripts/hameau.gd").HOMES.values():
		_take(home[0] + Vector2(0, 1.5), 8.0)
	var den: Vector3 = load("res://scripts/burrow.gd").SPOT
	_take(Vector2(den.x, den.z + 1.5), 8.5)
	for way: Array in load("res://scripts/hameau.gd").WAYS:
		for i in way.size() - 1:
			for k in 7:
				_take(way[i].lerp(way[i + 1], k / 6.0), 1.0)
				# Aucun feuillage devant les portes : on les voit depuis l'allée.
				crowns.append(Vector3(way[i].lerp(way[i + 1], k / 6.0).x, way[i].lerp(way[i + 1], k / 6.0).y, 1.6))
	var ending = load("res://scripts/ending.gd").new()
	ending.world = world
	ending._pick_route()
	var from := Vector2(ending.start.x, ending.start.z)
	var to := Vector2(ending.crash_tree.global_position.x, ending.crash_tree.global_position.z)
	for k in range(-28, int(from.distance_to(to)) - 2, 2):
		_take(from.move_toward(to, k), 5.0)
	ending.free()
	var count := 0
	var seen := {}
	for view: GeometryInstance3D in world.find_children("*", "GeometryInstance3D", true, false):
		var path := String(world.get_path_to(view))
		if ["Semis", "Flore", "Muraille", "Bourgs", "Bordures", "Fireflies", "HUD", "SkyDome"].any(func(part: String) -> bool: return part in path) or path.get_slice("/", 0) in ["Trees", "Groves"] or view is Label3D:
			continue
		var poses: Array[Transform3D] = [view.global_transform]
		var box := view.get_aabb()
		if view is MultiMeshInstance3D:
			poses.clear()
			for i in view.multimesh.instance_count if view.multimesh and view.multimesh.mesh and view.multimesh.transform_format == MultiMesh.TRANSFORM_3D else 0:
				poses.append(view.global_transform * view.multimesh.get_instance_transform(i))
			box = view.multimesh.mesh.get_aabb() if view.multimesh and view.multimesh.mesh else AABB()
		for pose in poses:
			var real := pose * box
			var r := maxf(real.size.x, real.size.z) * 0.5
			var p := Vector2(real.get_center().x, real.get_center().z)
			if real.size.y > 0.12 and r < 8.0 and real.position.y < Pays.height(p.x, p.y) + 1.5 and Pays.zone(p.x, p.y) in [Pays.VOLCAN, Pays.RUCHE, Pays.CENTRE] and not (path.begins_with("Cendres") and Pays.zone(p.x, p.y) == Pays.CENTRE):
				_take(p, r * 0.9)
				count += 1
				if Pays.zone(p.x, p.y) == Pays.CENTRE:
					seen[path.get_slice("/", 0)] = seen.get(path.get_slice("/", 0), 0) + 1
	print("%d choses déjà là, dont au centre %s" % [count, seen])
	world.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://semis.cfg"))


## Bâtiments : leur emprise, et devant comme derrière de quoi passer.
func _mark_plots() -> void:
	for plot: Array in Bourgs.plots():
		var half: Vector2 = plot[2]
		if half.length() > 2.6:
			half.y += 3.5
		var one := [plot[0], plot[1], half]
		plots.append(one)
		var reach := Vector2.ONE * (half.length() + 6.0)
		var from := Vector2i(((plot[0] - reach) / TILE).floor())
		var to := Vector2i(((plot[0] + reach) / TILE).floor())
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				yard.get_or_add(Vector2i(x, y), []).append(one)


## Ce qui est posé par d'autres scripts.
func _mark_old() -> void:
	for row in root.get_node("Game").read_csv("res://assets/data/trees.csv"):
		_take(Vector2(float(row.x), -float(row.y)) * 3.0, 2.2)
		crowns.append(Vector3(float(row.x) * 3.0, -float(row.y) * 3.0, 1.9))
	for row in root.get_node("Game").read_csv("res://assets/data/groves.csv"):
		_take(Vector2(float(row.x), float(row.z)), 2.2)
		crowns.append(Vector3(float(row.x), float(row.z), 2.0))
	for row in root.get_node("Game").read_csv("res://assets/data/pdpeche.csv"):
		_take(Vector2(float(row.bank_x), float(row.bank_z)), 5.0)
	for stop: Dictionary in load("res://scripts/world.gd").BUS_STOPS:
		_take(Vector2(stop.pos.x, stop.pos.z), 7.0)
		# La route du bus, tant que la caméra la voit (tests/bus_run.gd).
		for m in range(-20, 12, 2):
			var lane := Vector2(m, load("res://scripts/bus_stop.gd").LANE).rotated(-deg_to_rad(stop.turn))
			_take(Vector2(stop.pos.x, stop.pos.z) + lane, 2.6)
	for one: Dictionary in load("res://scripts/curios.gd").LIST:
		_take(Vector2(one.pos.x, one.pos.z), 5.0)
	# De la place, on voit la façade du casino et sa porte.
	# Chargé ici, comme les autres : nommé au chargement, il casserait le monde (pas encore d'autoloads).
	var casino: Vector3 = load("res://scripts/casino/casino_building.gd").SPOT
	for k in 7:
		_take(Vector2(-19, -4).lerp(Vector2(casino.x, casino.z + 6.0), k / 6.0), 5.0)
	var decor: Script = load("res://scripts/decor.gd")
	for p: Vector3 in decor.TABLES + decor.FIRES + decor.TOILETS:
		_take(Vector2(p.x, p.z), 6.0)
	for p: Vector2 in load("res://scripts/banquise.gd").SNOWMEN:
		_take(p, 1.5)


func _take(p: Vector2, r: float) -> void:
	taken.get_or_add(Vector2i((p / 5.0).floor()), []).append(Vector3(p.x, p.y, r))


## Chaque mètre carré de la zone.
func _land(who: int) -> PackedVector2Array:
	var list := PackedVector2Array()
	for x in range(Pays.FROM.x + 2, Pays.TO.x - 2):
		for z in range(Pays.FROM.y + 2, Pays.TO.y - 2):
			if Pays.zone(x, z) == who:
				list.append(Vector2(x, z))
	return list


func _likes(p: Vector2, way: String, who: int) -> bool:
	match way:
		"lac":
			# À quelques pas de l'eau d'un lac de la zone.
			for i in 8:
				var q := p + Vector2.from_angle(TAU * i / 8.0) * 9.0
				if (Pays.lake(q.x, q.y) or Glacier.frozen(q.x, q.y) or who == Pays.CENTRE and Trails.depth(q.x, q.y) > 0.3) and Pays.height(q.x, q.y) < water(q) - 0.1:
					return true
			return false
		"bois":
			return drift.get_noise_2dv(p + Vector2(who * 200, 0)) > 0.02
		"pre":
			return drift.get_noise_2dv(p * 1.7 + Vector2(0, who * 300)) > -0.12
	return true


static func water(p: Vector2) -> float:
	if Volcano.high(p.x, p.y):
		return Volcano.LEVEL
	var pool := Pays.lake(p.x, p.y)
	return Pays.level(pool) if pool else Glacier.LEVEL if Glacier.frozen(p.x, p.y) else -1.0 / 3.0


## Hauteur du pied si la place est libre sur « reach » mètres, sinon INF ; « foot » : ce qui touche vraiment le sol.
func _room(p: Vector2, reach: float, foot: float, who: int) -> float:
	if Pays.border(p.x, p.y) < reach + 2.0 or Pays.rampart(p) or Trails.on_paving(p.x, p.y, reach + 0.6):
		return INF
	if who == Pays.VOLCAN and (wide.any(func(one: Vector3) -> bool: return p.distance_to(Vector2(one.x, one.y)) < one.z + reach) or bridge.gap(p.x, p.y) < reach + 3.0):
		return INF
	var cell := Vector2i((p / 5.0).floor())
	for x in range(-2, 3):
		for y in range(-2, 3):
			for one: Vector3 in taken.get(cell + Vector2i(x, y), []):
				if p.distance_to(Vector2(one.x, one.y)) < one.z + reach:
					return INF
	for plot: Array in yard.get(Vector2i((p / TILE).floor()), []):
		if Bourgs.gap(p, plot) < reach + 0.5:
			return INF
	var low := Pays.height(p.x, p.y)
	var high := low
	for i in 10:
		var way := Vector2.from_angle(TAU * i / 10.0)
		var rim := p + way * reach
		if Pays.zone(rim.x, rim.y) != who or Pays.height(rim.x, rim.y) < water(rim) + 0.3 or Trails.worn(rim.x + way.x * 0.6, rim.y + way.y * 0.6) > 0.12:
			return INF
		var base := p + way * foot
		var h := Pays.height(base.x, base.y)
		low = minf(low, h)
		high = maxf(high, h)
	if Trails.worn(p.x, p.y) > 0.12 or low < water(p) + 0.3 or high - low > 0.18 + 0.3 * foot:
		return INF
	# Pas de palmier perché sur un rocher du Désert.
	return low if who != Pays.DESERT or low < Pays.FLOOR[who] + 4.6 else INF


## Deux rangs de sapins serrés autour de la maison bâchée ; on se glisse entre eux par le nord.
func _ring() -> Array[Vector2]:
	var made: Array[Vector2] = []
	for row: Array in [[13.6, 20], [17.2, 25], [20.8, 30]]:
		for i in row[1]:
			var a: float = TAU * (i + 0.5 * (int(row[1]) / 5 % 2)) / row[1]
			var p := Vector2(-14, 122.5) + Vector2.from_angle(a + dice.randf_range(-0.05, 0.05)) * (float(row[0]) + dice.randf_range(-0.6, 0.6))
			if absf(angle_difference(a, -PI / 2.0)) < 0.24:
				continue
			if _room(p, 1.25, 0.5, Pays.CENTRE) < INF:
				_take(p, 1.25)
				crowns.append(Vector3(p.x, p.y, 2.2))
				made.append(p)
	return made


static func save(lots: Dictionary, out: String) -> void:
	var tree := Node3D.new()
	tree.name = "Semis"
	for key: Array in lots:
		var crop: Array = lots[key].crop
		var poses: Array = lots[key].poses
		# Sans le modèle : semis.gd le remet, ainsi un modèle retouché se voit sans tout resemer.
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.instance_count = poses.size()
		for i in poses.size():
			many.set_instance_transform(i, poses[i])
		var view := MultiMeshInstance3D.new()
		view.name = "%s_%d_%d" % [key[0], key[1].x, key[1].y]
		view.multimesh = many
		# Comptée depuis le milieu du carré.
		view.visibility_range_end = float(crop[6]) + TILE * 0.5
		if crop[5] == 0.0:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(view)
		view.owner = tree
		if crop[5] == 0.0:
			continue
		var body := StaticBody3D.new()
		body.name = "Corps_%s_%d_%d" % [key[0], key[1].x, key[1].y]
		body.collision_layer = 1 << 4
		tree.add_child(body)
		body.owner = tree
		var tall: float = Bourgs.mesh(key[0]).get_aabb().end.y
		for pose: Transform3D in poses:
			var size := pose.basis.get_scale().x
			var tube := CylinderShape3D.new()
			tube.radius = float(crop[5]) * size
			tube.height = tall * size
			var shape := CollisionShape3D.new()
			shape.shape = tube
			shape.position = pose.origin + Vector3.UP * tall * size * 0.5
			body.add_child(shape)
			shape.owner = tree
	var pack := PackedScene.new()
	pack.pack(tree)
	ResourceSaver.save(pack, out, ResourceSaver.FLAG_COMPRESS)
	tree.free()
