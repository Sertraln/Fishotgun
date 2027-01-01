@tool
class_name Toon
extends RefCounted
## Convertit les matériaux importés (.glb) vers le matériau "toon" du jeu
## (ombrage doux et monde en rouleau). Un même matériau d'origine n'est converti qu'une fois.
## « @tool » : les vues de tools/apercu.gd s'en servent dans l'éditeur.

## Contour général : noir, à peine réchauffé.
const INK := Color("0d0a0c")

## Couche de rendu des personnages, pour que le feu de camp les éclaire à part.
const CHARACTERS := 1 << 1

static var _cache := {}
static var _melted := {}
static var _shader: Shader = preload("res://shaders/toon_object.gdshader")
## Les matières vivantes, reconnues à leur nom dans le modèle : tools/byzzance.py et tools/scarabourg.py les posent.
const ALIVE := {"miel": preload("res://shaders/miel_vif.gdshader"), "lave": preload("res://shaders/lave_vive.gdshader")}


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
	if src is ShaderMaterial and (src as ShaderMaterial).shader in [_shader, preload("res://shaders/glass.gdshader")] + ALIVE.values():
		return src
	if _cache.has(src):
		return _cache[src]
	var m := ShaderMaterial.new()
	if ALIVE.has(src.resource_name):
		m.shader = ALIVE[src.resource_name]
		_cache[src] = m
		return m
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


## Un modèle de dix couleurs unies est affiché en dix morceaux, vingt avec le contour, trente avec les ombres. On fond ces
## morceaux en un seul, où chaque sommet garde sa couleur. À appeler entre apply et outline.
static func melt(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var count := mi.mesh.get_surface_count() if mi.mesh and not mi.skin else 0
		if count < 2 or not range(count).all(func(s: int) -> bool: return _plain(mi.get_active_material(s))):
			continue
		if not _melted.has(mi.mesh):
			var pieces := range(count).map(func(s: int) -> Array:
				return [mi.mesh, Transform3D.IDENTITY, mi.get_active_material(s).get_shader_parameter("albedo_col"), s])
			var coat := ShaderMaterial.new()
			coat.shader = _shader
			coat.set_shader_parameter("use_vertex_color", true)
			_melted[mi.mesh] = [Props.light([Props.melted(pieces)]), coat]
		var made: Array = _melted[mi.mesh]
		mi.mesh = made[0]
		mi.set_surface_override_material(0, made[1])


## Ce qui éclaire dans un modèle (« Lueur » : fenêtres, lave, feu) garde sa couleur la nuit. Entre apply et outline.
## « cold » : la lave l'alimente, il faiblit quand le volcan est malade (cendres.gd).
static func glow(root: Node, cold := false) -> void:
	for mi: MeshInstance3D in root.find_children("Lueur*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, lit(mi.get_active_material(s), cold))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func lit(paint: ShaderMaterial, cold := false) -> ShaderMaterial:
	if not _cache.has(paint):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/prop_neon_opaque.gdshader")
		m.set_shader_parameter("albedo_tex", paint.get_shader_parameter("albedo_tex"))
		m.set_shader_parameter("cold", 1.0 if cold else 0.0)
		_cache[paint] = m
	return _cache[paint]


## Une couleur unie, sans rien d'autre.
static func _plain(paint: Material) -> bool:
	return paint is ShaderMaterial and paint.shader == _shader and not paint.get_shader_parameter("use_tex") \
		and not paint.get_shader_parameter("use_vertex_color") and not paint.get_shader_parameter("alpha_cut")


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
