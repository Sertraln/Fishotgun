extends SceneTree
## Dessine la souris du jeu : une petite carotte un peu de travers, la pointe en haut à gauche.
## - assets/ui/souris.png : la souris ; - assets/ui/souris_clic.png : au-dessus d'un bouton.
## À relancer si le dessin change, puis réimporter :
## godot --headless --path godot --script res://tools/souris.gd

const SIDE := 21
## Chaque pixel du dessin en fait deux à l'écran.
const BIG := 2
const LINE := Color("3a231c")
const PEEL := [Color("ffb45c"), Color("f58a34"), Color("d9661f")]
const TOPS := [Color("a5dd74"), Color("63b04f"), Color("3f8a45")]


func _initialize() -> void:
	for click in [false, true]:
		var art := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		# Les fanes d'abord : trois brins qui partent du talon.
		for way: Vector2 in [Vector2(6.6, 1.4), Vector2(5.4, 5.6), Vector2(1.2, 6.4)]:
			for i in 14:
				var t := i / 13.0
				_dab(art, Vector2(12.2, 12.4) + way * t + Vector2(way.y, -way.x) * 0.10 * sin(t * PI), 1.25 * (1.0 - 0.45 * t), TOPS)
		for i in 44:
			var t := i / 43.0
			# L'axe se courbe un peu : elle a été taillée à la main.
			var at := Vector2(1.6, 1.6).lerp(Vector2(11.8, 11.8), t) + Vector2(0.7, -0.7) * sin(t * PI)
			_dab(art, at, 0.45 + 3.1 * pow(t, 0.8) * (1.0 if t < 0.9 else 0.9), PEEL)
		# Deux rides, et le reflet.
		for one: Array in [[7, 9, 2], [8, 9, 2], [10, 7, 2], [9, 12, 2], [10, 12, 2], [6, 5, 0], [7, 6, 0]]:
			art.set_pixel(one[0], one[1], PEEL[one[2]])
		var out := art.duplicate() as Image
		for y in SIDE:
			for x in SIDE:
				if art.get_pixel(x, y).a > 0.0:
					continue
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var p := Vector2i(x, y) + d
					if Rect2i(0, 0, SIDE, SIDE).has_point(p) and art.get_pixelv(p).a > 0.0:
						out.set_pixel(x, y, LINE)
		if click:
			# Trois petits traits autour de la pointe : « ça se clique ».
			for one: Vector2i in [Vector2i(8, 0), Vector2i(9, 0), Vector2i(0, 8), Vector2i(0, 9), Vector2i(7, 1), Vector2i(1, 7)]:
				out.set_pixelv(one, Color("fff4d8"))
		out.resize(SIDE * BIG, SIDE * BIG, Image.INTERPOLATE_NEAREST)
		out.save_png("res://assets/ui/souris%s.png" % ("_clic" if click else ""))
	quit()


## Une touche ronde, éclairée d'en haut à droite.
func _dab(art: Image, at: Vector2, r: float, tones: Array) -> void:
	for y in SIDE:
		for x in SIDE:
			var far := Vector2(x, y) - at
			if far.length() <= r:
				var side := (far.x - far.y) / maxf(r, 1.0)
				art.set_pixel(x, y, tones[0] if side > 0.62 else tones[2] if side < -0.55 else tones[1])
