@tool
extends EditorScenePostImport
## À l'import des objets de l'histoire et des armes (assets/models/objets, armes) : les deux tons du jeu, le contour, et les matières à effet
## (assets/objets/matieres). Fait ici, l'objet est déjà le bon dans l'éditeur.

## Pièce -> matière ; « fichier/pièce » passe devant.
const PAINT := {"Noyau": "noyau", "Croute": "croute", "Verre": "verre", "Venin": "venin", "Botte": "miel", "cle_phare/Verre": "verre_phare"}
## Ce qui flotte, et de combien de mètres (shaders/flutter.gdshaderinc).
const LOOSE := {"Plume": 0.012, "Cuir": 0.060, "Echarpe": 0.075, "Foulard": 0.055}
## Ce qui éclaire tout seul : la part de lumière qui reste à l'ombre.
const WARM := {"Plume": 0.62, "VoileG": 0.75, "VoileD": 0.75, "Braise": 0.85, "Ecran": 1.0, "Lueur": 1.0, "Voile": 0.8, "CordeH": 0.9, "CordeB": 0.9}


func _post_import(scene: Node) -> Object:
	Toon.apply(scene)
	var file := get_source_file().get_file().get_basename()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var paint: String = PAINT.get(file + "/" + mi.name, PAINT.get(String(mi.name), ""))
		if paint:
			mi.set_surface_override_material(0, load("res://assets/objets/matieres/%s.tres" % paint))
			if paint != "croute":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Toon.outline(scene, 3.0 if "/armes/" in get_source_file() else 4.0)
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count() if LOOSE.has(String(mi.name)) else 0:
			# Sa propre matière : toute une arme partage la même.
			var m := mi.get_active_material(s).duplicate() as ShaderMaterial
			m.next_pass = m.next_pass.duplicate()
			m.set_shader_parameter("flutter", LOOSE[String(mi.name)])
			m.next_pass.set_shader_parameter("flutter", LOOSE[String(mi.name)])
			mi.set_surface_override_material(s, m)
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if WARM.has(String(mi.name)):
			# Chacun sa matière : les autres pièces du modèle gardent la leur.
			var m := mi.get_active_material(0).duplicate() as ShaderMaterial
			m.set_shader_parameter("shade", WARM[String(mi.name)])
			if mi.name == "Lueur":
				m.set_shader_parameter("lit", 0.45)
			mi.set_surface_override_material(0, m)
	return scene
