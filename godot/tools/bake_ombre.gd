extends SceneTree
## Photographie le Don pour son ombre à la fenêtre du Bureau (casino_building.gd) : de profil, puis de face.
## À refaire si son modèle change. Demande une fenêtre (pas de --headless) :
## godot --script res://tools/bake_ombre.gd
const SIDE := 96


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await process_frame
	var sheet := Image.create_empty(SIDE * 2, SIDE, false, Image.FORMAT_RGBA8)
	var booth := SubViewport.new()
	booth.size = Vector2i.ONE * SIDE
	booth.own_world_3d = true
	booth.transparent_bg = true
	booth.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(booth)
	# Éclairé de derrière, comme par la lampe du Bureau : un liseré clair sur les bords.
	var lamp := DirectionalLight3D.new()
	lamp.rotation = Vector3(-0.7, PI - 0.7, 0)
	booth.add_child(lamp)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 1.95
	booth.add_child(eye)
	eye.position = Vector3(0, 1.88, 6)
	var don: Node3D = load("res://scripts/don.gd").new()
	booth.add_child(don)
	don._smoke.hide()
	for i in 2:
		# Il regarde vers -Z : de profil vers la droite, puis vers la rue.
		don.rotation.y = [-PI / 2.0, PI][i]
		for k in 12:
			await process_frame
		var shot := booth.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(shot, Rect2i(0, 0, SIDE, SIDE), Vector2i(SIDE * i, 0))
	sheet.save_png("res://assets/textures/ombre_don.png")
	quit()
