class_name BusStop
extends Interactable
## Arrêt du Fishobus : permet de voyager d'un arrêt à l'autre, une fois qu'on y est venu à pied.

## À cette distance du panneau, on découvre l'arrêt.
const NOTICE := 5.0
## Le bus s'arrête derrière le panneau : le lapin et l'écriteau restent visibles devant lui. L'arrêt est tourné (« turn »,
## dans World.BUS_STOPS) : le bus suit son axe x, la caméra est du côté de son axe z.
const LANE := -2.7

var id := ""
var stop_name := ""
## Prises de vue et répliques de la découverte (voir World.BUS_STOPS).
var tour: Array = []


## Celui d'une zone fermée s'oublie, le temps qu'elle rouvre : le bus n'y mène pas.
func known() -> bool:
	return Game.stops.has(id) and Game.zone_open(Pays.ward(global_position.x, global_position.z))


func _ready() -> void:
	prompt = "[E]   Appeler le FishoBus"
	radius = 3.0
	super._ready()
	var stand := post(self, stop_name if known() else "???")
	var label: Label3D = stand.get_node("Nom")
	Game.changed.connect(func(): label.text = stop_name if known() else "???")
	Props.pillar(self, Vector3.ZERO, 0.14, label.position.y - 0.45)


## Le panneau, son ombre et son nom au-dessus.
static func post(parent: Node3D, copy: String) -> Node3D:
	var stand := Node3D.new()
	parent.add_child(stand)
	var sign: Node3D = (load("res://assets/models/bus_sign.glb") as PackedScene).instantiate()
	sign.scale = Vector3.ONE * 0.42
	stand.add_child(sign)
	var top := _stretch_pole(sign)
	Toon.apply(sign)
	Toon.outline(sign)
	var blob := Toon.blob_shadow(1.4)
	blob.position.y = 0.04
	stand.add_child(blob)
	var label := Label3D.new()
	label.name = "Nom"
	label.text = copy
	label.font_size = 48
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = top * sign.scale.y + 0.45
	label.visibility_range_end = 30.0
	label.no_depth_test = false
	label.modulate = Color(1, 0.95, 0.8)
	stand.add_child(label)
	return stand


## Point où le lapin apparaît en arrivant (devant le panneau, côté caméra).
func arrival_point() -> Vector3:
	return to_global(Vector3(0, 0.5, 2.0))


## Rallonge le poteau du modèle pour retrouver les proportions d'origine :
## 5/6 de poteau, 1/6 de panneau. Renvoie le haut du panneau (repère du modèle).
static func _stretch_pole(sign: Node3D) -> float:
	var pole := sign.find_child("Pole", true, false) as MeshInstance3D
	var board := sign.find_child("Sign", true, false) as MeshInstance3D
	if pole == null or board == null:
		return 5.0
	var pole_box := pole.transform * pole.get_aabb()
	var board_box := board.transform * board.get_aabb()
	var ground := pole_box.position.y
	var board_h := board_box.size.y
	var lift := ground + board_h * 5.0 - board_box.position.y
	var overlap := pole_box.end.y - board_box.position.y
	var stretch := (board_h * 5.0 + overlap) / pole_box.size.y
	for part in [board, sign.find_child("Stick", true, false)]:
		if part:
			if part == board:
				part.position.y += lift
			else:
				# Le petit support garde sa place relative le long du poteau.
				var box: AABB = part.transform * part.get_aabb()
				var f := (box.get_center().y - ground) / pole_box.size.y
				part.position.y += ground + f * pole_box.size.y * stretch - box.get_center().y
	pole.scale.y *= stretch
	var grown := pole.transform * pole.get_aabb()
	pole.position.y += ground - grown.position.y
	return board_box.end.y + lift
