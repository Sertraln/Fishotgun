class_name FishModel
extends RefCounted
## La prise que porte le lapin : le dessin du poisson tel quel, et ses éclats s'il est mutant.
## Le lapin mesure 1,60 m avec les oreilles, soit 3,2 unités.

const UNITS_PER_CM := 0.02


## La prise à sa vraie taille, centrée, avec sa mutation.
static func build(fish: Dictionary) -> Node3D:
	var root := Node3D.new()
	var body := FishSprite.make(fish.id, float(fish.cm) * UNITS_PER_CM, fish.mut, 0.15)
	root.add_child(body)
	if fish.mut > 0:
		root.add_child(_glints(fish.mut, bulk(fish)))
	return root


## Encombrement du poisson (longueur, hauteur), en unités du monde.
static func bulk(fish: Dictionary) -> Vector3:
	return FishSprite.mesh(fish.id).get_aabb().size * float(fish.cm) * UNITS_PER_CM


## Où le porter, devant un lapin de cette taille : posé contre ses pattes, juste devant le museau, et jamais dans le sol.
static func hold(fish: Dictionary, tall := 1.0) -> Vector3:
	return Vector3(0.0, maxf(0.8 * tall, bulk(fish).y * 0.5 + 0.12), -0.6 * tall)


## Éclats qui s'allument et s'éteignent autour d'une prise mutante.
static func _glints(mut: int, size: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 5 + 3 * mut
	p.lifetime = 0.9
	p.preprocess = 0.9
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = size * 0.55 + Vector3(0.1, 0.1, 0.15)
	p.gravity = Vector3(0, 0.25, 0)
	var swell := Curve.new()
	swell.add_point(Vector2(0, 0))
	swell.add_point(Vector2(0.4, 1))
	swell.add_point(Vector2(1, 0))
	p.scale_amount_curve = swell
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.5
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/glint.gdshader")
	paint.set_shader_parameter("tint", FishDB.MUTATIONS[mut].color)
	paint.set_shader_parameter("thin", 1.0 if mut == 1 else 0.0)
	quad.material = paint
	p.mesh = quad
	return p
