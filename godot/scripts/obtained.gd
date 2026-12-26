class_name Obtained
extends Node3D
## « Tu obtiens… » : le lapin lève les bras et les yeux vers l'objet, qui tourne au-dessus de lui.
## Utilisation : await Obtained.show_off(world, "Pioche volcanique", "Elle brise la roche.", func(root): ...)
## (la fonction construit l'objet sous « root » ; il est ramené à la bonne taille).

const TIME := 3.6
## On peut passer après ce délai.
const LINGER := 1.0
const SIZE := 1.7
const ABOVE := 3.5
## La caméra s'approche le temps de la scène.
const CLOSE := 8.5
const NEARBY := 10.0

var _spin: Node3D
var _eye: Camera3D
var _clock := 0.0
var _tune := 0


## La même fête pendant une cinématique : au-dessus de « feet », devant « eye », et tant que le joueur regarde.
static func present(host: Node3D, eye: Camera3D, feet: Vector3, title: String, note: String, build: Callable, size := 1.0) -> void:
	var made := Obtained.new()
	host.add_child(made)
	var banner := made._raise(eye, feet, title, note, build, size)
	await Dialogue.linger("%s : %s" % [title, note])
	await made._pocket(feet, banner)
	made.queue_free()


static func show_off(world: Node3D, title: String, note: String, build: Callable) -> void:
	# Jamais pendant un voyage, un dialogue, un fondu ou la pêche d'un autre : l'objet attend son tour.
	while world.travelling or world.fishing or not world.hushed and world.busy_mate(world.player) or Transition.busy or Dialogue.active or world.get_tree().paused:
		await world.get_tree().process_frame
	var made := Obtained.new()
	world.add_child(made)
	await made._play(world, title, note, build)
	made.queue_free()


func _play(world: Node3D, title: String, note: String, build: Callable) -> void:
	var player: CharacterBody3D = world.player
	world.travelling = true
	player.set_controls_enabled(false)
	player.stop_momentum()
	world.hud.set_overlay_visible(false)
	var banner := _raise(player.camera, player.global_position, title, note, build)
	var zoom: float = player._zoom
	player.create_tween().tween_property(player, "_zoom", minf(zoom, CLOSE), 0.5).set_trans(Tween.TRANS_SINE)
	# Ceux qui sont à côté fêtent ça avec lui.
	var crowd: Array = world.players.filter(func(one): return not one.fishing and one.global_position.distance_to(player.global_position) < NEARBY)
	for one in crowd:
		one.cheer(true)
	while _clock < TIME:
		await get_tree().process_frame
		if _clock > LINGER and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept")):
			break
	await _pocket(player.global_position, banner)
	for one in crowd:
		one.cheer(false)
	player.create_tween().tween_property(player, "_zoom", zoom, 0.5).set_trans(Tween.TRANS_SINE)
	world.hud.set_overlay_visible(true)
	world.travelling = false
	player.set_controls_enabled(true)


## L'objet jaillit, avec ses rayons, ses étoiles et son parchemin (rendu).
func _raise(eye: Camera3D, feet: Vector3, title: String, note: String, build: Callable, size := 1.0) -> CanvasLayer:
	_eye = eye
	global_position = feet + Vector3.UP * (ABOVE if size == 1.0 else 2.0 + SIZE * size * 0.6)
	_spin = Node3D.new()
	add_child(_spin)
	build.call(_spin)
	_fit(_spin)
	var rays := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * 5.4
	rays.mesh = disc
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/rays.gdshader")
	paint.render_priority = -1
	rays.material_override = paint
	add_child(rays)
	_sparks()
	Music.sfx("catch")
	var pop := create_tween().set_parallel()
	pop.tween_property(self, "scale", Vector3.ONE * size, 0.5).from(Vector3.ONE * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(self, "global_position", global_position, 0.5).from(feet + Vector3.UP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return _banner(title, note)


func _process(delta: float) -> void:
	if not _spin:
		return
	_clock += delta
	# Redressé face à la caméra, qui regarde de haut.
	_spin.global_basis = _eye.global_basis.orthonormalized().scaled(global_basis.get_scale()) * Basis(Vector3.UP, _clock * 2.6)
	_spin.position.y = 0.09 * sin(_clock * 3.4)
	if _tune < 4 and _clock > 0.25 + _tune * 0.13:
		Music.cue([523, 659, 784, 1047][_tune], 1.3)
		_tune += 1


## L'objet file dans la poche du lapin.
func _pocket(feet: Vector3, banner: CanvasLayer) -> void:
	var away := create_tween().set_parallel()
	away.tween_property(self, "scale", Vector3.ONE * 0.05, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	away.tween_property(self, "global_position", feet + Vector3.UP, 0.28).set_ease(Tween.EASE_IN)
	away.tween_property(banner.get_child(0), "modulate:a", 0.0, 0.25)
	await away.finished


## Centre l'objet et le ramène à SIZE mètres.
func _fit(spin: Node3D) -> void:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in spin.find_children("*", "MeshInstance3D", true, false):
		var b := spin.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	var by := SIZE / maxf(box.size.y, maxf(box.size.x, box.size.z))
	for child: Node3D in spin.get_children():
		child.transform = Transform3D(Basis.from_scale(Vector3.ONE * by), -box.get_center() * by) * child.transform


func _sparks() -> void:
	var stars := CPUParticles3D.new()
	stars.amount = 22
	stars.lifetime = 1.1
	stars.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	stars.emission_sphere_radius = 1.2
	stars.gravity = Vector3(0, 0.8, 0)
	stars.initial_velocity_min = 0.4
	stars.initial_velocity_max = 1.3
	stars.spread = 180.0
	stars.scale_amount_min = 0.5
	stars.scale_amount_max = 1.0
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.25, 1))
	fade.add_point(Vector2(1, 0))
	stars.scale_amount_curve = fade
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.17
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = preload("res://assets/ui/eclat.png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	quad.material = mat
	stars.mesh = quad
	add_child(stars)


func _banner(title: String, note: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var l := Ink.label(layer, title, 30, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_stylebox_override("normal", Notes.parchment())
	var font := l.get_theme_font("font")
	var wide := 130.0 + maxf(290.0, maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x))
	var seen := get_viewport().get_visible_rect().size
	Ink.place(l, (seen.x - wide) / 2.0, seen.y - 190.0, wide, 118)
	Ink.place(Ink.label(l, note, 18, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), 0, 62, wide, 28)
	Ink.pop(l)
	return layer
