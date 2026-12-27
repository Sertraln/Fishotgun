class_name CloudIsle
extends Node3D
## Le nuage où dépose la Théière (geyser.gd) : un œuf de phénix dans son nid, la boîte aux lettres de la cousine de
## Scarabienvenue, et toute la carte à ses pieds. Pour redescendre, il suffit de sauter : on plane (player.gd).

const ABOVE := 27.0
## Décalé vers le lac : la colonne passe à côté.
const ASIDE := Vector3(0.0, 0.0, 12.5)
const WIDE := 6.4
const LETTER := ["« Chers tous, ici tout va bien. On voit la maison. Elle est toute petite. Vous aussi. »",
	"« Quelqu'un a laissé tomber un œuf, je l'ai mis dans un nid. Il ronfle. Bises, votre cousine. P.-S. : je ne sais plus comment on descend. »"]

var world: Node3D


func plant(w: Node3D, spring: Vector3) -> void:
	name = "CloudIsle"
	world = w
	w.add_child(self)
	global_position = spring + Vector3.UP * ABOVE + ASIDE
	var fluff := Node3D.new()
	add_child(fluff)
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	for i in 30:
		var a := i * 2.4
		var out := WIDE * sqrt((i + 0.5) / 30.0)
		var size := dice.randf_range(3.0, 4.4)
		# Le dessus reste à plat : on y marche.
		Props.part(fluff, "ball", Vector3(cos(a) * out, -size * 0.36, sin(a) * out), Vector3(size, size * 0.72, size), Color("ffffff") if i % 4 else Color("e6f1fb"))
	Props.part(fluff, "drum", Vector3(0, -0.45, 0), Vector3(WIDE * 1.9, 0.9, WIDE * 1.9), Color("ffffff"))
	# Des bourrelets au bord, pour savoir où il s'arrête.
	for i in 13:
		var a := TAU * i / 13.0
		if absf(angle_difference(a, -PI / 2.0)) < 0.3:
			continue
		var size := dice.randf_range(1.1, 1.7)
		Props.part(fluff, "ball", Vector3(cos(a) * (WIDE + 0.3), 0.05, sin(a) * (WIDE + 0.3)), Vector3.ONE * size, Color("ffffff"))
	Props.batch(fluff)
	for one: GeometryInstance3D in fluff.find_children("*", "GeometryInstance3D", true, false):
		one.extra_cull_margin = 40.0
	var body := Props.obstacle(self)
	var flat := CylinderShape3D.new()
	flat.radius = WIDE + 0.6
	flat.height = 1.0
	Props._fit(body, flat, Vector3.DOWN * 0.5)
	var bed: Node3D = Phoenix.NEST.instantiate()
	add_child(bed)
	bed.position = Vector3(2.4, 0.0, 2.9)
	bed.scale = Vector3.ONE * 1.05
	Toon.apply(bed)
	Toon.outline(bed, 3.0)
	(w.get_node("Phoenix") as Phoenix).hide_egg("nuage", bed.global_position + Vector3.UP * 0.46, 1.9)
	_mailbox()


func _mailbox() -> void:
	var post := Node3D.new()
	add_child(post)
	post.position = Vector3(-2.9, 0, 2.2)
	post.rotation.y = -0.4
	Props.part(post, "drum", Vector3(0, 0.5, 0), Vector3(0.13, 1.0, 0.13), Color("8a5a3a"))
	Props.part(post, "box", Vector3(0, 1.12, 0), Vector3(0.52, 0.34, 0.72), Color("d8483f"))
	var lid := Props.part(post, "drum", Vector3(0, 1.29, 0), Vector3(0.52, 0.72, 0.52), Color("d8483f"))
	lid.rotation.x = PI / 2.0
	Props.part(post, "box", Vector3(0.31, 1.42, 0.1), Vector3(0.05, 0.34, 0.07), Color("ffd257"))
	Props.part(post, "box", Vector3(0.31, 1.55, -0.01), Vector3(0.05, 0.14, 0.24), Color("ffd257"))
	Props.part(post, "box", Vector3(0, 1.17, -0.40), Vector3(0.40, 0.24, 0.03), Color("fff4d8"))
	Toon.outline(post)
	Props.pillar(self, post.position, 0.3, 1.4)
	var read := Interactable.new()
	read.prompt = "[E]   Lire la carte postale"
	read.radius = 1.9
	post.add_child(read)
	read.position.y = 1.0
	read.interacted.connect(_read)


func _read(_by: Node) -> void:
	if Dialogue.active or world.travelling or world.held_up():
		return
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	await Dialogue.say("Carte postale", LETTER, 1.35)
	world.player.set_controls_enabled(true)


## Là-haut, on ne note aucun point de retour, et l'on ne tombe jamais : on plane.
func _physics_process(_delta: float) -> void:
	for one: CharacterBody3D in world.players:
		var gap := one.global_position - global_position
		one.aloft = gap.y > -3.0 and Vector2(gap.x, gap.z).length() < WIDE + 6.0
