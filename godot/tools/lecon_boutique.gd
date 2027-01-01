extends "res://tools/lecon_peche.gd"
## Les photos de la leçon de boutique (FishLesson.SHOP), prises dans le vrai jeu, comme celles de la pêche :
## godot --path . --resolution 1920x1200 --script tools/lecon_boutique.gd puis --import.


func run() -> void:
	create_timer(60.0, true, false, true).timeout.connect(quit)
	game = root.get_node("Game")
	await process_frame
	game.profile = "user://lecon.cfg"
	game.load_profile()
	game.tutorial_done = true
	game.shop_gift = true
	game.fishing_taught = true
	game.arms = {"lance": 2}
	game.weapon = "lance"
	game.scales = 640
	game.bag = [{"id": "sardine", "cm": 34, "mut": 0}, {"id": "crabe", "cm": 52, "mut": 0}, {"id": "bar_commun", "cm": 74, "mut": 0}]
	game.music = 0
	game.effects = 0
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy)
	await current_scene.launch(0)
	var w = current_scene.world
	if w.interior:
		await w.interior.leave()
	w.hud.open_book("shop")
	var book = w.hud.book
	# Chaque vue : son onglet, son nom, où regarder, et la largeur prise ; sur un écran de 900 de large.
	var unit: float = root.get_visible_rect().size.x / 900.0
	for one: Array in [[0, "shop_prix", Vector2(450, 268), 290.0], [0, "shop_vendre", Vector2(653, 405), 275.0],
			[1, "shop_armes", Vector2(450, 285), 690.0], [1, "shop_niveau", Vector2(561, 365), 424.0],
			[2, "shop_appats", Vector2(337, 313), 446.0], [3, "shop_sac", Vector2(450, 315), 430.0]]:
		if book.shop_tab != one[0]:
			book._shop_tab(one[0])
		await create_timer(0.7, true, false, true).timeout
		await shoot(one[1], one[2] * unit, Vector2(one[3], one[3] * 290.0 / 463.0) * unit)
		if "--plein" in OS.get_cmdline_user_args():
			root.get_texture().get_image().save_png("user://boutique_%d.png" % one[0])
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	quit()
