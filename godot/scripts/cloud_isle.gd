class_name CloudIsle
extends Node3D
## Le nuage où dépose la Théière (geyser.gd) : un œuf de phénix dans son nid, la boîte aux lettres de la cousine de
## Scarabienvenue, et toute la carte à ses pieds. Pour redescendre, il suffit de sauter : on plane (player.gd).

const CLOUD := preload("res://assets/models/nuage.glb")
const ABOVE := 27.0
## Décalé vers le lac : la colonne passe à côté.
const ASIDE := Vector3(0.0, 0.0, 12.5)
const WIDE := 6.4

var world: Node3D


func plant(w: Node3D, spring: Vector3) -> void:
	name = "CloudIsle"
	world = w
	w.add_child(self)
	global_position = spring + Vector3.UP * ABOVE + ASIDE
	var puff: Node3D = CLOUD.instantiate()
	add_child(puff)
	for one: MeshInstance3D in puff.find_children("*", "MeshInstance3D", true, false):
		var coat: ShaderMaterial
		# Des flocons au bord, de plus en plus rares ; puis le nuage lui-même.
		for fluff: float in [0.34, 0.16, 0.0]:
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://shaders/nuage.gdshader")
			paint.set_shader_parameter("fluff", fluff)
			paint.next_pass = coat
			coat = paint
		one.material_override = coat
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.extra_cull_margin = 40.0
	# De petits nuages qui passent autour, lentement.
	w.volcano._puffs("CloudWisps", 22, {"period": 11.0, "rise": 0.8, "drift": 1.5, "wind": Vector2(-3.4, 1.2), "sizes": Vector2(1.0, 3.2), "young": Color(1, 1, 1, 0.62), "old": Color(0.86, 0.94, 1.0, 0.2)},
		func(dice: RandomNumberGenerator) -> Vector3: return global_position + Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU) * dice.randf_range(7.0, 10.0) + Vector3.DOWN * dice.randf_range(0.8, 4.0))
	var body := Props.obstacle(self)
	var flat := CylinderShape3D.new()
	flat.radius = WIDE + 0.6
	flat.height = 1.0
	Props._fit(body, flat, Vector3.DOWN * 0.5)
	# Les deux grosses tours de nuage, au fond (tools/scarabourg.py).
	Props.pillar(self, Vector3(4.9, 0, -3.6), 1.9, 5.0)
	Props.pillar(self, Vector3(-5.8, 0, -3.0), 1.2, 3.0)
	var bed: Node3D = Phoenix.NEST.instantiate()
	add_child(bed)
	bed.position = Vector3(2.4, 0.08, 2.9)
	bed.scale = Vector3.ONE * 1.05
	Toon.apply(bed)
	Toon.melt(bed)
	Toon.outline(bed, 3.0)
	(w.get_node("Phoenix") as Phoenix).hide_egg("nuage", bed.global_position + Vector3.UP * 0.46, 1.9)
	for spot: Array in [[Vector3(2.4, 0.05, 2.9), 3.0], [Vector3(-2.9, 0.05, 2.2), 1.3]]:
		var shade := Toon.blob_shadow(spot[1])
		add_child(shade)
		shade.position = spot[0]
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
	Props.inked(post)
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
	await Dialogue.say("Carte postale", Textes.lines("nuage.carte_postale"), 1.35)
	world.player.set_controls_enabled(true)


## Là-haut, on ne note aucun point de retour, et l'on ne tombe jamais : on plane.
func _physics_process(_delta: float) -> void:
	for one: CharacterBody3D in world.players:
		var gap := one.global_position - global_position
		one.aloft = gap.y > -3.0 and Vector2(gap.x, gap.z).length() < WIDE + 6.0
