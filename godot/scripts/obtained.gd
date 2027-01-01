class_name Obtained
extends Node3D
## « Tu obtiens… » : le lapin lève les bras et les yeux vers l'objet, qui tourne au-dessus de lui.
## Utilisation : await Obtained.show_off(world, "objet.pioche", func(root): ...)
## (un [objet.…] de quetes.txt, ou [nom, texte] ; la fonction construit l'objet sous « root », ramené à la bonne taille).
## L'objet et sa lumière partent de tout petits, et repartent de même quand le joueur dit OK.

const GROW := 0.6
const SHRINK := 0.42
const RAYS := 5.4
const SIZE := 1.7
const ABOVE := 3.5
## La caméra s'approche le temps de la scène.
const CLOSE := 8.5
const NEARBY := 10.0

var _spin: Node3D
var _eye: Camera3D
var _clock := 0.0
var _tune := 0
## Taille de l'objet, de presque rien à 1. Un nœud à zéro perdrait son sens.
var _swell := 0.01
var _rays: MeshInstance3D
var _stars: CPUParticles3D
## Il a quitté le dessus de la tête : il file vers sa place.
var _flying := false


## La même fête pendant une cinématique : au-dessus de « feet », devant « eye ».
## « land » : au lieu de disparaître, l'objet file s'y poser ; « leaving » est appelée au départ.
static func present(host: Node3D, eye: Camera3D, feet: Vector3, item: Variant, build: Callable, words := {}, size := 1.0, land: Node3D = null, leaving := Callable()) -> void:
	var made := Obtained.new()
	made.name = "Obtained"
	host.add_child(made)
	await made._admire(eye, feet, _words(item, words, "texte"), build, size, land, leaving)
	made.queue_free()


static func show_off(world: Node3D, item: Variant, build: Callable, words := {}, note := "texte") -> void:
	# Jamais pendant un voyage, un dialogue, un fondu ou la pêche d'un autre : l'objet attend son tour.
	while world.travelling or world.fishing or not world.hushed and world.busy_mate(world.player) or Transition.busy or Dialogue.active or world.get_tree().paused:
		await world.get_tree().process_frame
	var made := Obtained.new()
	made.name = "Obtained"
	world.add_child(made)
	await made._play(world, _words(item, words, note), build)
	made.queue_free()


static func _words(item: Variant, words: Dictionary, note: String) -> Array:
	return item if item is Array else [Textes.field(item, "nom", words), Textes.field(item, note, words)]


func _play(world: Node3D, words: Array, build: Callable) -> void:
	var player: CharacterBody3D = world.player
	world.travelling = true
	player.set_controls_enabled(false)
	player.stop_momentum()
	world.hud.set_overlay_visible(false)
	var zoom: float = player._zoom
	player.create_tween().tween_property(player, "_zoom", minf(zoom, CLOSE), 0.5).set_trans(Tween.TRANS_SINE)
	# Ceux qui sont à côté fêtent ça avec lui.
	var crowd: Array = world.players.filter(func(one): return not one.fishing and one.global_position.distance_to(player.global_position) < NEARBY)
	for one in crowd:
		one.cheer(true)
	await _admire(player.camera, player.global_position, words, build)
	for one in crowd:
		one.cheer(false)
	player.create_tween().tween_property(player, "_zoom", zoom, 0.5).set_trans(Tween.TRANS_SINE)
	world.hud.set_overlay_visible(true)
	world.travelling = false
	player.set_controls_enabled(true)


## L'objet jaillit, le joueur regarde tant qu'il veut, et tout repart.
func _admire(eye: Camera3D, feet: Vector3, words: Array, build: Callable, size := 1.0, land: Node3D = null, leaving := Callable()) -> void:
	var banner := _raise(eye, feet, words[0], words[1], build, size)
	# Il a fini de grandir avant qu'un appui resté enfoncé puisse le ranger.
	await get_tree().create_timer(GROW).timeout
	await Dialogue.linger("%s : %s" % words)
	if leaving.is_valid():
		leaving.call()
	await _pocket(banner, land)


## L'objet, avec ses rayons, ses étoiles et son parchemin (rendu).
func _raise(eye: Camera3D, feet: Vector3, title: String, note: String, build: Callable, size := 1.0) -> CanvasLayer:
	_eye = eye
	scale = Vector3.ONE * size
	global_position = feet + Vector3.UP * (ABOVE if size == 1.0 else 2.0 + SIZE * size * 0.6)
	_spin = Node3D.new()
	add_child(_spin)
	build.call(_spin)
	_fit(_spin)
	_rays = MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * RAYS / size
	_rays.mesh = disc
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/rays.gdshader")
	paint.render_priority = -1
	_rays.material_override = paint
	add_child(_rays)
	_stars = _sparks()
	Music.sfx("catch")
	var pop := create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	pop.tween_property(self, "_swell", 1.0, GROW).set_trans(Tween.TRANS_BACK)
	pop.tween_property(self, "global_position", global_position, GROW).from(feet + Vector3.UP * 1.6).set_trans(Tween.TRANS_BACK)
	pop.tween_property(_rays, "scale", Vector3.ONE, GROW * 1.2).from(Vector3.ONE * 0.01).set_trans(Tween.TRANS_CUBIC)
	pop.tween_property(_stars, "scale", Vector3.ONE, GROW).from(Vector3.ONE * 0.01).set_trans(Tween.TRANS_CUBIC)
	_process(0.0)
	return _banner(title, note)


func _process(delta: float) -> void:
	if not _spin or _flying:
		return
	_clock += delta
	# Redressé face à la caméra, qui regarde de haut.
	_spin.global_basis = _eye.global_basis.orthonormalized().scaled(global_basis.get_scale() * _swell) * Basis(Vector3.UP, _clock * 2.6)
	_spin.position.y = 0.09 * sin(_clock * 3.4)
	if _tune < 4 and _clock > 0.25 + _tune * 0.13:
		Music.cue([523, 659, 784, 1047][_tune], 1.3)
		_tune += 1


## L'objet et sa lumière rapetissent, sauf si l'objet a une place où aller.
func _pocket(banner: CanvasLayer, land: Node3D) -> void:
	_stars.emitting = false
	var away := create_tween().set_parallel().set_ease(Tween.EASE_IN)
	away.tween_property(_rays, "scale", Vector3.ONE * 0.01, SHRINK).set_trans(Tween.TRANS_CUBIC)
	away.tween_property(_stars, "scale", Vector3.ONE * 0.01, SHRINK).set_trans(Tween.TRANS_CUBIC)
	away.tween_property(banner.get_child(0), "modulate:a", 0.0, SHRINK * 0.7)
	if not land:
		away.tween_property(self, "_swell", 0.01, SHRINK).set_trans(Tween.TRANS_BACK)
		await away.finished
		return
	_flying = true
	var from := _spin.global_transform
	# L'objet arrive exactement à la taille et dans le sens de celui qui l'attend là-bas.
	var to: Transform3D = land.global_transform * (_spin.get_child(0) as Node3D).transform.affine_inverse()
	Music.foley("etoffe", -4.0)
	await create_tween().tween_method(func(t: float):
		_spin.global_transform = from.interpolate_with(to, t)
		_spin.global_position.y += 1.3 * sin(t * PI), 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished


## Centre l'objet et le ramène à SIZE mètres.
func _fit(spin: Node3D) -> void:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in spin.find_children("*", "MeshInstance3D", true, false):
		# Une lueur, une flamme : elles débordent, sans compter dans sa taille.
		if mi.is_in_group("effet"):
			continue
		var b := spin.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	var by := SIZE / maxf(box.size.y, maxf(box.size.x, box.size.z))
	for child: Node3D in spin.get_children():
		child.transform = Transform3D(Basis.from_scale(Vector3.ONE * by), -box.get_center() * by) * child.transform


func _sparks() -> CPUParticles3D:
	var stars := CPUParticles3D.new()
	# Attachées au nœud : elles grandissent et rapetissent avec lui.
	stars.local_coords = true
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
	return stars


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
