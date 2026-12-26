extends SceneTree
## godot --headless --path . --script res://tools/demarrage.gd, puis --import.
## La toute première image du jeu : le logo déjà à sa place de l'accueil (main_menu.gd), pour qu'il ne bouge plus jusqu'à
## ce que l'iris s'ouvre (autoload/transition.gd).

func _initialize() -> void:
	var logo: Image = (load("res://assets/textures/logo_color.png") as Texture2D).get_image()
	logo.convert(Image.FORMAT_RGBA8)
	logo.resize(logo.get_width() * 4, logo.get_height() * 4, Image.INTERPOLATE_NEAREST)
	var all := Image.create_empty(1280, 720, false, Image.FORMAT_RGBA8)
	all.fill(Color.BLACK)
	all.blend_rect(logo, Rect2i(Vector2i.ZERO, logo.get_size()), Vector2i((1280 - logo.get_width()) / 2, 36))
	all.save_png("res://assets/ui/demarrage.png")
	quit()
