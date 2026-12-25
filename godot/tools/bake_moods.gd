extends SceneTree
## Dessine ce qui rend les personnages vivants : la bulle à trois points (assets/ui/bulle.png) et
## les visages du marchand (assets/textures/faces/) ; et le cœur ailé de la pêche (assets/ui/peche/coeur_aile.png).
## godot --headless --script res://tools/bake_moods.gd

const INK := Color("1d1622")
const PAPER := Color("fff8e4")
const WARM := Color("cc5430")
const FACES := "res://assets/textures/faces/"
## Le petit cœur ailé. Chaque lettre est un ton de TONES.
const TONES := {"r": "e0707a", "d": "b8475f", "w": "ffd3cf"}
const HEART := [
	"..rrr...rrr..",
	".rrrrr.rrrrr.",
	"rrwwrrrrrrrrr",
	"rwwrrrrrrrrrd",
	"rwrrrrrrrrrrd",
	"rrrrrrrrrrrrd",
	".rrrrrrrrrrd.",
	"..rrrrrrrrd..",
	"...rrrrrrd...",
	"....rrrrd....",
	".....rrd.....",
	"......d......"]
const RIM := Color("43213a")


func _initialize() -> void:
	_bubble()
	_winged()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FACES))
	for look: String in ["blink", "talk", "panic", "sad", "sadtalk", "icon"]:
		_face(look)
	quit()


## Huit images : chaque point saute à son tour, puis tout se repose un instant.
func _bubble() -> void:
	var old := (load("res://assets/ui/bulle.png") as Texture2D).get_image()
	old.convert(Image.FORMAT_RGBA8)
	var blank := old.get_region(Rect2i(0, 0, 24, 22))
	blank.fill_rect(Rect2i(5, 3, 15, 8), blank.get_pixel(12, 2))
	var strip := Image.create(24 * 8, 22, false, Image.FORMAT_RGBA8)
	for f in 8:
		var frame: Image = blank.duplicate()
		for i in 3:
			var up: int = [2, 3, 1, 0, 0, 0, 0, 0][posmod(f - i * 2, 8)]
			frame.fill_rect(Rect2i(6 + i * 5, 7 - up, 3, 3), WARM if up > 1 else INK)
		strip.blit_rect(frame, Rect2i(0, 0, 24, 22), Vector2i(24 * f, 0))
	strip.save_png("res://assets/ui/bulle.png")


## Trois images : ailes levées, à plat, baissées. Chaque aile a trois plumes rondes.
func _winged() -> void:
	var size := Vector2i(45, 30)
	var strip := Image.create(size.x * 3, size.y, false, Image.FORMAT_RGBA8)
	for f in 3:
		var one := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		for side: float in [-1.0, 1.0]:
			for i: int in [2, 1, 0]:
				var way := Vector2.from_angle(float([-0.75, -0.2, 0.3][f]) + i * 0.42)
				var long := 8.0 - i * 1.6
				var mid := Vector2(22.0 + side * 4.5, 13.0 + i) + Vector2(way.x * side, way.y) * long
				for y in size.y:
					for x in size.x:
						var d := Vector2((x - mid.x) * side, y - mid.y)
						var q := Vector2(d.dot(way) / long, d.dot(way.orthogonal()) / 2.7)
						if q.length() < 1.0:
							# Le bas de chaque plume est dans l'ombre.
							one.set_pixel(x, y, Color("fff8e8") if q.y > -0.3 else Color("b9d3e6"))
		for y in 12:
			for x in 13:
				if HEART[y][x] != ".":
					one.set_pixel(16 + x, 9 + y, Color(TONES[HEART[y][x]]))
		var inked: Image = one.duplicate()
		for y in range(1, size.y - 1):
			for x in range(1, size.x - 1):
				if one.get_pixel(x, y).a == 0.0 and [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return one.get_pixel(x + d.x, y + d.y).a > 0.0):
					inked.set_pixel(x, y, RIM)
		# Le cœur garde son trait par-dessus les ailes.
		for y in range(-1, 13):
			for x in range(-1, 14):
				if _heart(x, y) == "." and [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return _heart(x + d.x, y + d.y) != "."):
					inked.set_pixel(16 + x, 9 + y, RIM)
		strip.blit_rect(inked, Rect2i(Vector2i.ZERO, size), Vector2i(f * size.x, 0))
	strip.save_png("res://assets/ui/peche/coeur_aile.png")


func _heart(x: int, y: int) -> String:
	return HEART[y][x] if y in range(12) and x in range(13) else "."


# --- Marchand ---------------------------------------------------------------------

var img: Image
var dark: Color
var pale: Color


## Repeint les yeux et la bouche sur la texture d'origine.
func _face(look: String) -> void:
	img = (load("res://assets/models/Shopkeeper_shopkeeper.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	dark = img.get_pixel(300, 210)
	pale = img.get_pixel(380, 345)
	for eye: Vector2 in [Vector2(325, 269), Vector2(438, 271)]:
		var inner := 1.0 if eye.x < 380.0 else -1.0
		match look:
			"blink":
				_disc(eye, Vector2(31, 28), dark)
				_arc(eye + Vector2(0, -12), 25.0, 0.45, PI - 0.45)
			"sad", "sadtalk":
				# Le regard tombe, et la paupière descend vers l'extérieur.
				_disc(eye, Vector2(23, 21), pale)
				_disc(eye + Vector2(3.0 * inner, 9), Vector2(12, 11), dark)
				_disc(eye + Vector2(7.0 * inner, 5), Vector2(3, 3), pale)
				for i in 60:
					var lid := Vector2(lerpf(-27, 27, i / 59.0) * inner, lerpf(3, -13, i / 59.0))
					for up in range(0, 30):
						if (lid - Vector2(0, up)).length() < 31.0:
							_disc(eye + lid - Vector2(0, up), Vector2(1, 1), dark)
					_disc(eye + lid, Vector2(3, 3), pale)
			"icon":
				# Vu de loin, sur une fiche de quête : de grands yeux ronds, sans les cils qui les brouillent.
				_disc(eye + Vector2(0, 3), Vector2(42, 48), dark)
				_disc(eye, Vector2(33, 34), pale)
				_disc(eye + Vector2(5.0 * inner, 1), Vector2(21, 24), dark)
				_disc(eye + Vector2(-3, -10), Vector2(8, 8), pale)
				_disc(eye + Vector2(9, 10), Vector2(4, 4), pale)
			"panic":
				_disc(eye, Vector2(23, 21), pale)
				_disc(eye + Vector2(2.0 * inner, 1), Vector2(6, 6), dark)
				for i in 30:
					_disc(eye + Vector2(lerpf(-24, 16, i / 29.0) * inner, lerpf(-31, -44, i / 29.0)), Vector2(3, 3), pale)
	if look != "blink":
		for y in range(311, 338):
			for x in range(350, 411):
				if y > 318 or absi(x - 380) > 10:
					img.set_pixel(x, y, pale)
	match look:
		"sad":
			_arc(Vector2(380, 340), 17.0, PI + 0.5, TAU - 0.5, dark)
		"icon":
			_disc(Vector2(380, 309), Vector2(10, 7), dark)
			_arc(Vector2(380, 316), 21.0, 0.25, PI - 0.25, dark)
		"talk", "sadtalk":
			_disc(Vector2(380, 328), Vector2(11, 8), dark)
			_disc(Vector2(380, 333), Vector2(6, 3), Color("d9606a"))
		"panic":
			_disc(Vector2(380, 332), Vector2(13, 11), dark)
			_disc(Vector2(380, 339), Vector2(7, 4), Color("d9606a"))
	img.save_png(FACES + "marchand_%s.png" % look)


func _disc(at: Vector2, r: Vector2, tint: Color) -> void:
	for y in range(int(at.y - r.y), int(at.y + r.y) + 1):
		for x in range(int(at.x - r.x), int(at.x + r.x) + 1):
			if ((Vector2(x, y) - at) / r).length() <= 1.0:
				img.set_pixel(x, y, tint)


func _arc(at: Vector2, r: float, from: float, to: float, tint := pale) -> void:
	for i in 60:
		_disc(at + Vector2.from_angle(lerpf(from, to, i / 59.0)) * r, Vector2(3.4, 3.4), tint)
