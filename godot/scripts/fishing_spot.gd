class_name FishingSpot
extends Interactable
## Point de pêche. Un rond qui flotte sur l'eau le rend visible
## (dans la version Ursina, les points étaient invisibles).

func _ready() -> void:
	prompt = "Appuyez sur E pour pêcher"
	radius = 7.0
	super._ready()
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.4
	torus.outer_radius = 1.8
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 1, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	ring.name = "Ring"
	add_child(ring)
	var tw := create_tween().set_loops()
	tw.tween_property(ring, "scale", Vector3(1.25, 1, 1.25), 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(ring, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_SINE)
