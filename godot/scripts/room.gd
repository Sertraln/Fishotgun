class_name Room
extends Node3D
## Pièce intérieure à part, loin au-dessus du village : sa caméra fixe sur fond noir, sa ligne
## d'aide, et les étoffes communes aux salles du Don.

const GOLD := Color("ffbe5e")
const VELVET := Color("4b2a66")
const PLUM := Color("2c1a38")
const BLACK := Color("120b18")

static var _cloths := {}

var world: Node3D
var hint: Label
var eye: Camera3D
## Ce qu'on peut toucher : {at, reach, prompt, act}. Une scène en cours les fait taire.
var spots: Array[Dictionary] = []
var busy := false
## Ce que la souris reconnaît en passant dessus : [boîte (repère de la pièce), nom].
var things: Array[Array] = []
var _near := {}
var _tip: Label


## Écran noir autour de la pièce, caméra « from » tournée vers « to » (repères de la pièce).
func _open_eye(from: Vector3, to: Vector3, fov: float) -> void:
	eye = Camera3D.new()
	add_child(eye)
	eye.position = from
	eye.look_at(to_global(to))
	eye.fov = fov
	var env: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment.duplicate()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0d0810")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = false
	eye.environment = env
	eye.make_current()


func _hint_line() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hint = Ink.label(layer, "", 22, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -500
	hint.offset_right = 500
	hint.offset_top = -76
	hint.offset_bottom = -18
	Ink.stroke(hint, 8)
	_tip = Ink.label(layer, "", 20)
	Ink.tag(_tip)
	_tip.hide()


func _thing(title: String, middle: Vector3, size: Vector3) -> void:
	things.append([AABB(middle - size / 2.0, size), title])


## Ce qu'il y a sous un point de l'écran : la chose la plus proche de la caméra, ou rien.
func thing_at(point: Vector2) -> String:
	var cam := get_viewport().get_camera_3d()
	var from := to_local(cam.project_ray_origin(point))
	var way := global_basis.inverse() * cam.project_ray_normal(point)
	var found := ""
	var best := INF
	for one in things:
		var hit: Variant = one[0].intersects_ray(from, way)
		if hit != null and from.distance_to(hit) < best:
			best = from.distance_to(hit)
			found = one[1]
	return found


## La caméra d'une pièce ne tourne pas : la souris est libre, et dit ce qu'elle montre.
func _hover(quiet := false) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and world.player.controls_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var shown: Variant = Pad.hands.pointer()
	var at: Vector2 = shown if shown != null else Vector2.ZERO
	_tip.text = "" if quiet or Dialogue.active or Transition.busy or shown == null else thing_at(at)
	_tip.visible = _tip.text != ""
	if _tip.visible:
		_tip.reset_size()
		# À droite du curseur, ou à gauche quand l'écran s'arrête.
		var right := at.x + 74.0 + _tip.size.x < get_viewport().get_visible_rect().size.x
		_tip.position = Vector2(at.x + 62.0 if right else at.x - 36.0 - _tip.size.x, clampf(at.y + 6.0, 16.0, get_viewport().get_visible_rect().size.y - 44.0))


## Une autre caméra de la même pièce, qui part de la vue actuelle et glisse jusqu'à « from ».
func _approach(from: Vector3, to: Vector3, fov: float, time := 1.1) -> Camera3D:
	var close := Camera3D.new()
	add_child(close)
	close.environment = eye.environment
	close.global_transform = eye.global_transform
	close.fov = eye.fov
	close.make_current()
	_glide(close, from, to, fov, time)
	return close


func _glide(cam: Camera3D, from: Vector3, to: Vector3, fov: float, time := 1.1) -> Tween:
	var goal := Transform3D(Basis.IDENTITY, from).looking_at(to)
	var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(cam, "transform", goal, time)
	tw.tween_property(cam, "fov", fov, time)
	return tw


## Rien en cours : on peut ouvrir la pause (hud.gd). On ne sort d'une pièce que par sa porte.
func idle() -> bool:
	return not busy


# --- Ce qu'on peut toucher ------------------------------------------------------------

func _spot(at: Vector3, reach: float, prompt: String, act: Callable) -> void:
	spots.append({"at": at, "reach": reach, "prompt": prompt, "act": act})


## Le plus proche des endroits à portée d'un lapin, annoncé dans la ligne d'aide. P1 passe d'abord.
func _browse() -> void:
	_near = {}
	for one in world.players:
		_near = _reach_of(one)
		if _near:
			break
	hint.visible = not (busy or Dialogue.active)
	_hover(busy)
	Ink.button_prompt(hint, "[E]   " + _near.prompt if _near else "")


## Celui dont c'est le geste touche ce qu'il a sous la main, et devient celui qui agit.
func _touch(event: InputEvent) -> void:
	for one in world.players:
		if event.is_action_pressed(Party.act(one.seat, "interact")):
			var found := _reach_of(one)
			if found:
				world.player = one
				get_viewport().set_input_as_handled()
				found.act.call()
			return


func _reach_of(one: Node3D) -> Dictionary:
	var here := to_local(one.global_position)
	var found := {}
	var best := INF
	for spot in spots:
		var far := Vector2(here.x - spot.at.x, here.z - spot.at.z).length()
		# Ce qui est à l'étage ne se touche pas du rez-de-chaussée.
		if far < spot.reach and far < best and absf(here.y - spot.at.y) < 1.8:
			best = far
			found = spot
	return found


## Décrit quelque chose : la caméra s'approche, et suit une vue [d'où, vers quoi, angle] par réplique.
## Une vue de plus que de répliques : elle y glisse tout doucement. « admire » : secondes avant la première.
func examine(title: String, lines: PackedStringArray, views: Array, admire := 0.9) -> void:
	busy = true
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	player.hide()
	var close := _approach(views[0][0], views[0][1], views[0][2])
	var line := [0]
	var follow := func(_copy: String):
		if line[0] > 0 and line[0] < views.size():
			_glide(close, views[line[0]][0], views[line[0]][1], views[line[0]][2], 1.3)
		elif line[0] == 0 and views.size() > lines.size():
			_glide(close, views[-1][0], views[-1][1], views[-1][2], 9.0)
		line[0] += 1
	Dialogue.spoke.connect(follow)
	await get_tree().create_timer(admire).timeout
	await Dialogue.say(title, lines, 0.8)
	Dialogue.spoke.disconnect(follow)
	eye.make_current()
	close.queue_free()
	player.show()
	player.set_controls_enabled(true)
	busy = false


# --- Étoffes ----------------------------------------------------------------------

## Panneau tendu de motif, « turn » en radians ; « tile » : largeur d'un motif en mètres.
func _clad(p: Vector3, size: Vector2, turn: Vector3, cloth: String, color: Color, tile: float) -> MeshInstance3D:
	return panel(self, p, size, turn, cloth, color, tile)


## Le même, sur n'importe quel décor (la façade du casino).
static func panel(parent: Node3D, p: Vector3, size: Vector2, turn: Vector3, cloth: String, color: Color, tile: float) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	made.mesh = quad
	made.position = p
	made.rotation = turn
	var m := Props.material(color).duplicate() as ShaderMaterial
	m.set_shader_parameter("albedo_tex", _cloth(cloth))
	m.set_shader_parameter("use_tex", true)
	m.set_shader_parameter("uv_scale", Vector3(size.x / tile, size.y / tile, 1))
	made.material_override = m
	parent.add_child(made)
	return made


## « capiton » : losanges rembourrés et boutons dorés ; « damier » : dalles de marbre ;
## « plancher » : lames de bois ; « terre » : paroi de terre battue, piquée de cailloux.
static func _cloth(kind: String) -> Texture2D:
	if not _cloths.has(kind):
		var wide := 64
		var image := Image.create_empty(wide, wide, false, Image.FORMAT_RGB8)
		for y in wide:
			for x in wide:
				var at := Vector2(x + 0.5, y + 0.5) / wide
				var c: Color
				match kind:
					"capiton": c = _quilt(at)
					"damier": c = _marble(at)
					"plancher": c = _planks(x, y)
					_: c = _earth(at, x, y)
				image.set_pixel(x, y, c)
		_cloths[kind] = ImageTexture.create_from_image(image)
	return _cloths[kind]


static func _quilt(at: Vector2) -> Color:
	var a := fposmod(at.x + at.y, 1.0)
	var b := fposmod(at.x - at.y, 1.0)
	var seam := minf(minf(a, 1.0 - a), minf(b, 1.0 - b))
	# Un bouton doré à chaque croisement de coutures.
	var knot := minf(at.distance_to(Vector2(0.5, 0.5)), minf(minf(at.length(), at.distance_to(Vector2.ONE)), minf(at.distance_to(Vector2(0, 1)), at.distance_to(Vector2(1, 0)))))
	if knot < 0.045:
		return Color(2.4, 1.9, 0.9).clamp()
	# Le haut de chaque coussin prend la lumière.
	var puff := smoothstep(0.0, 0.3, seam) * 0.36 + (0.5 - fposmod(at.y * 2.0 + (0.5 if a > b else 0.0), 1.0)) * 0.08
	return Color.WHITE * (floorf((0.56 + puff) * 14.0) / 14.0)


static func _marble(at: Vector2) -> Color:
	var cell := Vector2i(int(at.x * 2.0), int(at.y * 2.0))
	var base := Color(0.3, 0.27, 0.33) if (cell.x + cell.y) % 2 else Color(1, 1, 1)
	var local := Vector2(fposmod(at.x * 2.0, 1.0), fposmod(at.y * 2.0, 1.0))
	var rim := minf(minf(local.x, 1.0 - local.x), minf(local.y, 1.0 - local.y))
	if rim < 0.035:
		return base * 0.72
	var vein := absf(sin(local.x * 5.0 + sin(local.y * 7.0 + cell.x * 2.0) * 1.3 + cell.y * 3.0))
	return base * (1.13 if vein < 0.09 else 1.0)


## Quatre lames par motif, aux bouts décalés, veinées.
static func _planks(x: int, y: int) -> Color:
	var board := y / 16
	var along := (x + board * 23) % 64
	if y % 16 == 15 or along == 0:
		return Color(0.56, 0.5, 0.48)
	var tone: float = [1.0, 0.9, 0.96, 0.85][board]
	var grain := sin(y * 2.3 + sin(along * 0.16 + board * 2.0) * 1.6)
	if along in [2, 61] and y % 16 in [3, 11]:
		return Color(0.5, 0.45, 0.45)
	return Color.WHITE * (tone * (0.93 if grain > 0.72 else 1.0)) + Color(0, 0, 0, 1)


static func _earth(at: Vector2, x: int, y: int) -> Color:
	# Des mottes larges, raccord d'un bord à l'autre du motif.
	var lump := sin(at.x * TAU + sin(at.y * TAU) * 1.3) * cos(at.y * TAU * 2.0 + sin(at.x * TAU) * 1.1)
	var tone := 0.93 + 0.05 * floorf(lump * 2.0)
	var luck := (x / 3 * 31 + y / 2 * 57 + (x / 3) * (y / 2) * 7) % 97
	if luck == 0:
		return Color(1.0, 0.98, 0.94)
	if luck < 4:
		return Color(tone * 0.84, tone * 0.82, tone * 0.82)
	return Color(tone, tone, tone)


## Lourd rideau à plis, tenu par une embrasse dorée ; « p » : milieu du bas.
func _drape(p: Vector3, wide: float, tall: float, color := VELVET) -> void:
	var folds := maxi(3, roundi(wide / 0.2))
	for i in folds:
		var t := (i + 0.5) / folds - 0.5
		var tone := color if i % 2 else color.darkened(0.3)
		var deep := 0.3 if i % 2 else 0.2
		Props.part(self, "drum", p + Vector3(t * wide, tall / 2.0, 0), Vector3(wide / folds * 1.35, tall, deep), tone)
	Props.part(self, "box", p + Vector3(0, tall * 0.36, 0.02), Vector3(wide * 1.08, 0.11, 0.36), GOLD, true)
	Props.part(self, "ball", p + Vector3(0, tall * 0.36 - 0.12, 0.2), Vector3(0.18, 0.3, 0.14), GOLD, true)


## Lustre doré à deux rangs de flammes. Rend les flammes, pour qui veut les faire scintiller.
func _chandelier(p: Vector3, wide := 1.5) -> Array[MeshInstance3D]:
	var flames: Array[MeshInstance3D] = []
	Props.part(self, "drum", p + Vector3.UP * 0.7, Vector3(0.05, 1.1, 0.05), GOLD)
	Props.part(self, "ball", p, Vector3(0.3, 0.42, 0.3), GOLD, true)
	Props.part(self, "ball", p + Vector3.DOWN * 0.3, Vector3(0.16, 0.24, 0.16), Color("ffe9b8"), true)
	for ring in 2:
		var reach := wide / 2.0 * (1.0 - 0.42 * ring)
		var count := 8 - 3 * ring
		for i in count:
			var a := TAU * i / count + ring * 0.4
			var tip := p + Vector3(cos(a) * reach, 0.08 + 0.34 * ring, sin(a) * reach)
			var arm := Props.part(self, "box", (p + tip) / 2.0 + Vector3.UP * 0.1 * ring, Vector3(reach, 0.05, 0.05), GOLD)
			arm.rotation.y = -a
			Props.part(self, "drum", tip + Vector3.UP * 0.05, Vector3(0.13, 0.05, 0.13), GOLD)
			flames.append(Props.part(self, "ball", tip + Vector3.UP * 0.19, Vector3(0.12, 0.24, 0.12), Color("fff2c4"), true))
			Props.part(self, "ball", tip + Vector3.DOWN * 0.1, Vector3(0.07, 0.15, 0.07), Color("ffe9b8"), true)
	return flames


## Fumée de cigare, à peine visible, qui traîne dans la pièce.
func _smoke(p: Vector3, spread: Vector3, count: int, size := 2.2) -> void:
	var haze := CPUParticles3D.new()
	haze.amount = count
	haze.lifetime = 9.0
	haze.preprocess = 9.0
	haze.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	haze.emission_box_extents = spread
	haze.direction = Vector3(1, 0.5, 0)
	haze.gravity = Vector3.ZERO
	haze.initial_velocity_min = 0.08
	haze.initial_velocity_max = 0.22
	haze.angle_max = 360.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.4, Color.WHITE)
	haze.color_ramp = fade
	var puff := GradientTexture2D.new()
	puff.width = 32
	puff.height = 32
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.gradient = Gradient.new()
	puff.gradient.set_color(0, Color.WHITE)
	puff.gradient.set_color(1, Color(1, 1, 1, 0))
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size * 0.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = puff
	mat.albedo_color = Color(0.86, 0.76, 0.95, 0.11)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = mat
	haze.mesh = quad
	haze.position = p
	add_child(haze)


## Une peinture à l'huile (tools/portrait.py) : cadre du modèle, toile à part, nom sur la plaque.
func _portrait(p: Vector3, scale_by := 1.0, of := "don", canvas_size := Vector2(1.5, 2.0), title := "Gérant du Casino") -> Node3D:
	var made := Node3D.new()
	add_child(made)
	made.position = p
	made.scale = Vector3.ONE * scale_by
	var frame: Node3D = load("res://assets/models/portrait_%s.glb" % of).instantiate()
	made.add_child(frame)
	# Le modèle montre son endroit vers -Z.
	frame.rotation.y = PI
	Toon.apply(frame)
	var canvas := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = canvas_size
	canvas.mesh = quad
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/portrait.gdshader")
	paint.set_shader_parameter("art", load("res://assets/models/portrait_%s.png" % of))
	canvas.material_override = paint
	canvas.position.z = 0.045
	made.add_child(canvas)
	var plate := Props.label(made, title, Vector3(0, -canvas_size.y / 2.0 - 0.2, 0.17), 0.066, Color("4a2c12"))
	plate.outline_size = 0
	return made
