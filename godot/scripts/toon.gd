class_name Toon
extends RefCounted
## Convertit les matériaux importés (.glb) vers le matériau "toon" du jeu
## (ombrage doux et monde en rouleau). Un même matériau d'origine n'est converti qu'une fois.

## Contour général : noir, à peine réchauffé.
const INK := Color("0d0a0c")

## Couche de rendu des personnages, pour que le feu de camp les éclaire à part.
const CHARACTERS := 1 << 1

static var _cache := {}
static var _shader: Shader = preload("res://shaders/toon_object.gdshader")


static func apply(root: Node) -> void:
	# find_children ne renvoie que les descendants : la racine peut elle-même être un maillage.
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for child in meshes:
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		# Les morceaux d'un modèle se font de l'ombre entre eux (le sol, lui, n'en reçoit pas).
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# La courbure déplace les sommets : on élargit la zone de visibilité pour éviter les disparitions.
		mi.extra_cull_margin = 4.0
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			mi.set_surface_override_material(s, to_toon(src))


static func to_toon(src: Material) -> Material:
	if src is ShaderMaterial and (src as ShaderMaterial).shader in [_shader, preload("res://shaders/glass.gdshader")]:
		return src
	if _cache.has(src):
		return _cache[src]
	var m := ShaderMaterial.new()
	# Couleur transparente : du vrai verre (la découpe nette du toon l'effacerait).
	if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_color.a < 0.99:
		m.shader = preload("res://shaders/glass.gdshader")
		m.set_shader_parameter("tint", (src as BaseMaterial3D).albedo_color)
		_cache[src] = m
		return m
	m.shader = _shader
	if src is BaseMaterial3D:
		var b := src as BaseMaterial3D
		m.set_shader_parameter("albedo_col", b.albedo_color)
		if b.albedo_texture:
			m.set_shader_parameter("albedo_tex", b.albedo_texture)
			m.set_shader_parameter("use_tex", true)
		m.set_shader_parameter("use_vertex_color", b.vertex_color_use_as_albedo)
		m.set_shader_parameter("uv_scale", b.uv1_scale)
		m.set_shader_parameter("uv_offset", b.uv1_offset)
		if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			m.set_shader_parameter("alpha_cut", maxf(b.alpha_scissor_threshold, 0.5))
	_cache[src] = m
	return m


## Contour de dessin animé, comme celui du Fishobus : pour les personnages et ce qu'on peut toucher.
static func outline(root: Node, width := 4.0) -> void:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		for s in mi.mesh.get_surface_count() if mi.mesh else 0:
			var m := mi.get_active_material(s) as ShaderMaterial
			if m and m.shader == _shader and m.next_pass == null:
				m.next_pass = line(width)


static func line(width := 4.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/line.gdshader")
	m.set_shader_parameter("ink", Vector3(INK.r, INK.g, INK.b))
	m.set_shader_parameter("width", width)
	m.set_shader_parameter("sink", 0.12)
	return m


## Ombre ronde posée sous un objet (diamètre en mètres).
static func blob_shadow(diameter: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(diameter, diameter)
	mi.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/blob_shadow.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	# De plus loin, elle ne fait même plus un gros pixel.
	mi.visibility_range_end = 60.0
	return mi


## Rien ne fait d'ombre sur ce modèle : son visage reste lisible sous un toit.
static func uncover(root: Node) -> void:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		for s in mi.mesh.get_surface_count() if mi.mesh else 0:
			var m := mi.get_active_material(s) as ShaderMaterial
			if m and m.shader == _shader:
				m.set_shader_parameter("covered", false)


## Personnages : ils passent sur leur propre couche de lumière.
static func as_character(root: Node) -> void:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).layers = CHARACTERS
