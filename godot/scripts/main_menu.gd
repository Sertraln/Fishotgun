extends Control

var options: Control
var world: Node3D
var shot: Camera3D
var time := 0.0
var active := false
var front: Control
var ready_to_play := false
var play: Button
var shotgun: MeshInstance3D
var holstered: Transform3D
var mitts: Node3D

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play_menu()
	world = preload("res://scenes/world.tscn").instantiate()
	world.preview = true
	add_child(world)
	_build_front()
	await world.built
	world.player.set_physics_process(false)
	world.player._shadow.hide()
	world.player.global_position = Vector3(-9, 0.01, 4)
	_pose()
	shot = Camera3D.new()
	world.add_child(shot)
	shot.fov = 43
	shot.make_current()
	_frame()
	ready_to_play = true
	play.text = "Continuer" if Game.catches or Game.pending_index() >= 0 else "Jouer"
	play.disabled = false
	if not is_instance_valid(options):
		play.grab_focus()

func _frame() -> void:
	var turn := sin(time * 0.28) * 0.11 if Game.motion else 0.0
	var center := Vector3(-9, 1.265, 4)
	shot.position = center + Vector3(3.9,0.25,1.45).rotated(Vector3.UP, turn)
	shot.look_at(center, Vector3.UP)
	shot.rotate_y(0.255)
	world.player.model.rotation.y = -2.22 + turn * 0.6
	world.player.model.scale.y = 1.0 + 0.012 * sin(time * 2.8)


func _pose() -> void:
	# Pose de vitrine sur le squelette existant. Les pistes reprennent en jeu.
	var model: Node3D = world.player.model
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	shotgun = model.find_child("Shotgun", true, false) as MeshInstance3D
	holstered = shotgun.transform
	world.player._anim.advance(0.0)
	world.player._anim.pause()
	for side in ["R","L"]:
		var elbow := Vector3(-0.25 if side == "R" else 0.30, 0.71, -0.15)
		var paw := Vector3(-0.21 if side == "R" else 0.31, 0.68 if side == "R" else 0.76, -0.44)
		var upper := skeleton.find_bone("Os.005." + side)
		var lower := skeleton.find_bone("Os.006." + side)
		_bend(model, skeleton, upper, elbow)
		_bend(model, skeleton, lower, paw)
	var axes := Basis(Vector3.BACK, Vector3(-0.98,-0.2,0), Vector3(0.2,-0.98,0)).orthonormalized()
	shotgun.global_transform = model.global_transform * Transform3D(axes.scaled(Vector3.ONE*0.347), Vector3(0.17,0.80,-0.345))
	# Les mains du modèle sont intégrées aux manches. Les bouts des pattes
	# refermées recouvrent le fût et la poignée dans la pose de présentation.
	mitts = Node3D.new()
	model.add_child(mitts)
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color("fff7ec")
	fur.next_pass = ShaderMaterial.new()
	fur.next_pass.shader = preload("res://shaders/line.gdshader")
	for x in [-0.235,0.315]:
		var paw := MeshInstance3D.new()
		paw.mesh = SphereMesh.new()
		paw.material_override = fur
		paw.position = Vector3(x,0.757+x*0.20,-0.427)
		paw.scale = Vector3(0.221,0.216,0.225)
		mitts.add_child(paw)


func _bend(model: Node3D, rig: Skeleton3D, bone: int, dest: Vector3) -> void:
	var local := rig.global_transform.affine_inverse() * model.global_transform
	var pose := rig.get_bone_global_pose(bone)
	var axis := (local * dest - pose.origin).normalized()
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), axis)) * pose.basis
	rig.set_bone_global_pose(bone, pose)

func _process(delta: float) -> void:
	if active or not ready_to_play:
		return
	time += delta
	_frame()

func _build_front() -> void:
	front = Control.new()
	add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shadow := GradientTexture2D.new()
	shadow.width = 1024
	shadow.gradient = Gradient.new()
	shadow.gradient.colors = PackedColorArray([Color("051a2eed"),Color("04182e94"),Color("04182e00")])
	shadow.gradient.offsets = PackedFloat32Array([0.0,0.32,0.66])
	var veil := TextureRect.new()
	veil.texture = shadow
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	front.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cover := Control.new()
	front.add_child(cover)
	cover.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	Ink.place(cover, 79, size.y / 2 - 208, 505, 435)
	var logo := TextureRect.new()
	logo.texture = preload("res://assets/textures/logo_color.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover.add_child(logo)
	Ink.place(logo, -41, -120, 546, 341)
	logo.rotation_degrees = -3
	Ink.pop(logo)
	var box := VBoxContainer.new()
	cover.add_child(box)
	Ink.place(box, 12, 176, 340, 220)
	box.add_theme_constant_override("separation", 8)
	play = _choice(box, "Chargement…", _on_play_pressed)
	play.disabled = true
	_choice(box, "Réglages", _settings)
	_choice(box, "Quitter", _on_quit_pressed)
	var credit := Ink.label(cover,"Un jeu de Rabbit Hole",16,Ink.PAPER)
	credit.position = Vector2(26,421)
	Ink.stroke(credit,4)

func _choice(parent: Node, copy: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = copy
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.flat = true
	b.custom_minimum_size = Vector2(320,61)
	b.add_theme_font_size_override("font_size", 32)
	for key in ["normal","hover","focus","pressed","disabled"]:
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 36
		b.add_theme_stylebox_override(key,style)
		b.add_theme_color_override("font_" + key + "_color", Ink.DARK if key in ["focus","hover","pressed"] else Ink.PAPER)
	b.add_theme_color_override("font_color",Ink.PAPER)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	var brush := Control.new()
	brush.show_behind_parent = true
	brush.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(brush)
	brush.draw.connect(func():
		if not b.has_focus() and not b.is_hovered():
			return
		var shape := PackedVector2Array([Vector2(-13,10),Vector2(268,-1),Vector2(252,7),Vector2(298,5),Vector2(276,14),Vector2(288,15),Vector2(257,45),Vector2(273,48),Vector2(192,51),Vector2(-6,59),Vector2(6,47),Vector2(-17,50),Vector2(1,36)])
		brush.draw_set_transform(Vector2(2,4))
		brush.draw_colored_polygon(shape, Ink.DARK)
		brush.draw_set_transform(Vector2.ZERO)
		brush.draw_colored_polygon(shape, Ink.GOLD)
		brush.draw_colored_polygon(PackedVector2Array([Vector2(8,20),Vector2(24,30),Vector2(8,40)]),Ink.DARK))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(brush.queue_redraw)
	b.focus_exited.connect(brush.queue_redraw)
	b.mouse_exited.connect(brush.queue_redraw)
	b.pressed.connect(func(): Music.cue(430))
	b.pressed.connect(action)
	return b

func _settings() -> void:
	if is_instance_valid(options):
		return
	options = preload("res://scripts/logbook.gd").new()
	add_child(options)
	options.open("settings")

func _on_play_pressed() -> void:
	if not ready_to_play or Transition.busy or active:
		return
	active = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	await Transition.play(func():
		front.queue_free()
		shot.queue_free()
		mitts.queue_free()
		shotgun.transform = holstered
		world.player.model.scale = Vector3.ONE
		world.player._anim.play()
		world.player.camera.make_current()
		world.player.set_physics_process(true)
		world.player._shadow.show()
		world.player.arrive(world.player.spawn_point, world.SHOP_POS)
		world.enter_game())

func _on_quit_pressed() -> void:
	Music.quit_game()
