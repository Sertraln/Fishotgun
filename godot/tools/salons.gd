extends SceneTree
## Les deux images de la page « tu joues comment ? » (save_page.gd), en vrais lapins : un seul salon et une seule télé
## pour quatre, ou deux maisons, chacune la sienne, reliées par un fil.
## À lancer avec une fenêtre : godot --path . --script tools/salons.gd, puis --import. OUT= pour essayer ailleurs.
const SIZE := Vector2i(864, 496)
const RUG := Color("c65a3c")
const PEAK := 1.3

var out := OS.get_environment("OUT") if OS.get_environment("OUT") else ProjectSettings.globalize_path("res://assets/ui/parties")
var Props
var Kin
var kids := []


func _initialize() -> void:
	boot.call_deferred()


func boot() -> void:
	await process_frame
	root.get_node("Game").ds_size = 0.0
	root.get_node("Game").changed.emit()
	Props = load("res://scripts/props.gd")
	Kin = load("res://scripts/kin.gd")
	kids = load("res://scripts/intro.gd").KIDS
	await shoot("ensemble", func(set_: Node3D):
		var home := room(set_, Vector3.ZERO, 7.8, Color("dba274"), "ecran", 3.1)
		sofa(home, 5.7, Color("7e9a5a"))
		for i in 4:
			rabbit(home, i, i, -2.04 + 1.36 * i, [-0.30, -0.1, 0.1, 0.30][i]), Vector3(0, 2.25, -0.3), 7.5)
	await shoot("en_ligne", func(set_: Node3D):
		var homes := []
		for i in 2:
			var home := room(set_, Vector3(-2.75 + 5.5 * i, 0, 0), 4.1, [Color("dba274"), Color("8fb0c9")][i], ["chez_toi", "chez_lui"][i], 2.2)
			sofa(home, 1.55, [Color("7e9a5a"), Color("c98a4a")][i])
			rabbit(home, [0, 3][i], i, 0.0, 0.0)
			homes.append(home)
		# Le fil va d'un toit à l'autre, par-dessus le vide.
		var line := PackedVector3Array()
		for k in 9:
			var t := k / 8.0
			line.append(Vector3(lerpf(-2.75, 2.75, t), 5.5 - 1.25 * sin(t * PI), -2.4))
		Props.root(set_, line, 0.10, 0.10, Color("ffd23a")), Vector3(0, 2.25, -0.3), 7.5)
	quit()


## Le sol, le mur du fond et celui de gauche, coupés comme une maison de poupée ; la télé contre le mur.
func room(set_: Node3D, at: Vector3, wide: float, wall: Color, image: String, screen: float) -> Node3D:
	var home := Node3D.new()
	set_.add_child(home)
	home.position = at
	var plank := Color("b97d48")
	Props.part(home, "box", Vector3(0, -0.15, 0), Vector3(wide, 0.3, 4.6), Color("573a29"))
	for i in 6:
		Props.part(home, "box", Vector3(0, 0.01, -1.92 + 0.767 * i), Vector3(wide, 0.04, 0.72), plank.lightened(0.07 * (i % 2)))
	Props.part(home, "box", Vector3(0, 1.75, -2.4), Vector3(wide, 3.8, 0.2), wall)
	# Le pignon et ses deux pans : une maison, pas une boîte.
	var gable := MeshInstance3D.new()
	gable.mesh = PrismMesh.new()
	gable.mesh.size = Vector3(wide, PEAK, 0.2)
	gable.material_override = Props.material(wall)
	home.add_child(gable)
	gable.position = Vector3(0, 3.65 + PEAK / 2.0, -2.4)
	for s: float in [-1.0, 1.0]:
		var slope := Vector2(wide / 2.0 + 0.25, PEAK * (wide / 2.0 + 0.25) / (wide / 2.0))
		var roof: Node3D = Props.part(home, "box", Vector3(s * slope.x / 2.0, 3.75 + PEAK - slope.y / 2.0, -2.3), Vector3(slope.length() + 0.1, 0.24, 0.5), Color("7a3f33"))
		roof.rotation.z = -s * slope.angle()
	Props.part(home, "ball", Vector3(0, 3.92 + PEAK, -2.3), Vector3.ONE * 0.42, Color("ffd23a"))
	Props.part(home, "box", Vector3(0, 0.22, -2.27), Vector3(wide, 0.36, 0.08), Color("8a5a38"))
	Props.turned(home, [Vector2(1.0, 0), Vector2(1.0, 0.03), Vector2(0, 0.03)], Vector3(0, 0.04, 0.1), RUG).scale.x = wide * 0.40
	# La télé, sur son meuble.
	var tall := screen * 0.56
	var mid := Vector3(0, 1.12 + tall / 2.0 + 0.14, -1.85)
	Props.part(home, "box", Vector3(0, 0.53, -1.85), Vector3(screen + 0.5, 0.95, 0.7), Color("8a5a38"))
	for s: float in [-1.0, 1.0]:
		Props.part(home, "box", Vector3(s * (screen + 0.5) / 4.0, 0.45, -1.49), Vector3((screen + 0.3) / 2.0, 0.55, 0.04), Color("a8703f"))
		Props.part(home, "ball", Vector3(s * 0.14, 0.47, -1.44), Vector3.ONE * 0.1, Color("f2c230"))
	Props.part(home, "box", mid, Vector3(screen + 0.34, tall + 0.34, 0.5), Color("3b2a22"))
	for s: float in [-1.0, 1.0]:
		var rod: Node3D = Props.part(home, "drum", mid + Vector3(s * 0.3, tall / 2.0 + 0.38, 0), Vector3(0.06, 0.5, 0.06), Color("3b2a22"))
		rod.rotation.z = -s * 0.6
		Props.part(home, "ball", mid + Vector3(s * 0.46, tall / 2.0 + 0.6, 0), Vector3.ONE * 0.15, RUG)
	var glass := MeshInstance3D.new()
	glass.mesh = QuadMesh.new()
	glass.mesh.size = Vector2(screen, tall)
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_texture = load("res://assets/ui/parties/%s.png" % image)
	glass.material_override = lit
	home.add_child(glass)
	glass.position = mid + Vector3(0, 0, 0.27)
	return home


## Vu de dos : bas de dossier, pour que les lapins dépassent.
func sofa(home: Node3D, wide: float, cloth: Color) -> void:
	Props.part(home, "box", Vector3(0, 0.32, 0.95), Vector3(wide, 0.4, 1.0), cloth.darkened(0.15))
	Props.part(home, "box", Vector3(0, 0.62, 1.42), Vector3(wide, 0.62, 0.26), cloth)
	Props.part(home, "drum", Vector3(0, 0.93, 1.42), Vector3(0.3, wide, 0.3), cloth.lightened(0.12)).rotation.z = PI / 2
	for s: float in [-1.0, 1.0]:
		Props.part(home, "box", Vector3(s * wide / 2.0, 0.5, 0.95), Vector3(0.28, 0.6, 1.05), cloth)
		Props.part(home, "drum", Vector3(s * wide / 2.0, 0.82, 0.95), Vector3(0.36, 1.1, 0.36), cloth.lightened(0.12)).rotation.x = PI / 2


func rabbit(home: Node3D, kid: int, seat: int, x: float, turn: float) -> void:
	var made: Node3D = kids[kid].instantiate()
	home.add_child(made)
	var toon = load("res://scripts/toon.gd")
	toon.apply(made)
	toon.as_character(made)
	toon.outline(made)
	var gun := made.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.hide()
	var size: float = Kin.LIST[kid].size
	var sit = load("res://scripts/sit_pose.gd")
	sit.freeze(made, true)
	sit.apply(made, true)
	made.scale = Vector3.ONE * size
	made.rotation.y = -turn
	made.position = Vector3(x, 0.54 - sit.BASE * size, 0.9)
	var tag: Label3D = Props.label(home, "P%d" % (seat + 1), Vector3(x, 0.56, 1.7), 0.62, Kin.SEATS[seat])
	tag.outline_modulate = Color("2b1c14")
	tag.outline_size = 22
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true


func shoot(called: String, build: Callable, aim: Vector3, high: float) -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var set_ := Node3D.new()
	view.add_child(set_)
	build.call(set_)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.8
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.78, 0.75)
	env.environment.ambient_light_energy = 0.22
	view.add_child(env)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = high
	cam.look_at_from_position(aim + Vector3(0, 4.4, 9.0), aim)
	cam.make_current()
	await create_timer(1.0).timeout
	var im := view.get_texture().get_image()
	im.save_png("%s/%s.png" % [out, called])
	print(called, " ", im.get_used_rect())
	view.queue_free()
