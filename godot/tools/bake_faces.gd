extends SceneTree
## Les expressions de la famille (scripts/face.gd). Pour chaque lapin, une bande dans assets/textures/faces/ :
## les regards (EYES) l'un sous l'autre, puis les bouches (MOUTHS). Peintes sur leur propre visage, elles se
## collent au même endroit de leur texture. À relancer après tools/famille.py.
## godot --headless --script res://tools/bake_faces.gd

const DARK := Color("3b3134")
const WHITE := Color("ffffff")
const TONGUE := Color("b5555a")
## Milieu des yeux et de la bouche, comme dans famille.py.
const LEFT := 329.0
const RIGHT := 436.0
const MID := 381.0
## Ce que chacun a de plus autour des yeux et de la bouche.
const FOLK := {
	"pruneau": {}, "civet": {"teeth": true, "brow": "5e3826"}, "terrine": {"lashes": true}, "moutarde": {"grin": true},
	"mamie_clapier": {"closed": true, "brow": "a89a98"}, "cannelle": {"lashes": true}, "papa": {}, "papy": {}, "maman": {"lashes": true}, "romarin": {"grin": true}, "gibelotte": {"lashes": true, "grin": true}}

var img: Image


func _initialize() -> void:
	for who: String in FOLK:
		_strip(who, FOLK[who])
	quit()


func _strip(who: String, look: Dictionary) -> void:
	var own := Image.load_from_file("res://assets/models/%s_head.png" % who)
	own.convert(Image.FORMAT_RGB8)
	var strip := Image.create(Face.EYE_BOX.size.x, Face.EYE_BOX.size.y * Face.EYES.size() + Face.MOUTH_BOX.size.y * Face.MOUTHS.size(), false, Image.FORMAT_RGB8)
	for i in Face.EYES.size():
		img = own.duplicate()
		_gaze(Face.EYES[i], look)
		strip.blit_rect(img, Face.EYE_BOX, Vector2i(0, i * Face.EYE_BOX.size.y))
	for i in Face.MOUTHS.size():
		img = own.duplicate()
		_mouth(Face.MOUTHS[i], look)
		strip.blit_rect(img, Face.MOUTH_BOX, Vector2i(0, Face.EYES.size() * Face.EYE_BOX.size.y + i * Face.MOUTH_BOX.size.y))
	strip.save_png("res://assets/textures/faces/%s.png" % who)


## Le poil à la place du dessin : chaque pixel prend la couleur du bord le plus proche.
func _wipe(box: Rect2i) -> void:
	var plain: Image = img.duplicate()
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var up := y - box.position.y + 1
			var down := box.end.y - y
			var left := x - box.position.x + 1
			var right := box.end.x - x
			var near := mini(mini(up, down), mini(left, right))
			var from := Vector2i(x, box.position.y - 1) if near == up else Vector2i(x, box.end.y) if near == down else Vector2i(box.position.x - 1, y) if near == left else Vector2i(box.end.x, y)
			img.set_pixel(x, y, plain.get_pixelv(from))


func _gaze(mood: String, look: Dictionary) -> void:
	if mood == "open" and not look.has("closed"):
		return
	var tall: bool = mood in ["wide", "sad"]
	for x: float in [LEFT, RIGHT]:
		var side := -1.0 if x == LEFT else 1.0
		var top := 213 if tall else 228 if look.has("lashes") else 241
		# Le blanc de l'œil descend plus bas que les cils, mais les taches de rousseur sont juste à côté.
		for y in range(290, 305):
			for px in range(int(x) - 30, int(x) + 30):
				img.set_pixel(px, y, img.get_pixel(px, 305))
		_wipe(Rect2i(int(x) - 37, top, 74, 297 - top))
		match mood:
			"shut":
				_line([Vector2(x - 25, 281), Vector2(x - 12, 288), Vector2(x + 12, 288), Vector2(x + 25, 281)], 7.0)
			"happy":
				_line(_arch(x, 286.0, 25.0, 22.0), 7.0)
			"wide":
				_oval(Vector2(x, 270), Vector2(28, 31), DARK)
				_oval(Vector2(x, 270), Vector2(22, 25), WHITE)
				_oval(Vector2(x - 2.0 * side, 272), Vector2(9, 10), DARK)
				_line([Vector2(x - 17, 228 + 3 * side), Vector2(x + 17, 228 - 3 * side)], 7.0, Color(look.get("brow", DARK)))
			_:
				var shift: Vector2 = {"left": Vector2(-8, 1), "right": Vector2(8, 1), "down": Vector2(0, 9), "sad": Vector2(-2.0 * side, 6)}.get(mood, Vector2.ZERO)
				_eye(x, shift)
				if mood == "half":
					_lid(x, 281.0, 0.0, 5.0)
				if mood in ["down", "sad"]:
					# La paupière tombe ; triste, elle penche vers l'extérieur.
					var tilt := 9.0 * side if mood == "sad" else 0.0
					_lid(x, 264.0, tilt, 2.0 if mood == "sad" else 9.0)
				if mood == "sad":
					_line([Vector2(x - 15 * side, 227), Vector2(x + 17 * side, 238)], 7.0, Color(look.get("brow", DARK)))
		if look.has("lashes") and mood != "wide":
			for d: Vector2 in [Vector2(26, -20), Vector2(31, -6)]:
				if mood in ["shut", "happy"]:
					_line([Vector2(x + 22 * side, 281), Vector2(x + (d.x + 7) * side, 277 - d.y * 0.5)], 5.0)
				else:
					_line([Vector2(x + 19 * side, 262 + d.y * 0.4), Vector2(x + d.x * side, 254 + d.y)], 6.0)


## L'œil de tous les jours : une arche, du blanc, une grosse pupille qui se déplace dedans.
func _eye(x: float, shift: Vector2) -> void:
	for y in range(246, 300):
		for px in range(int(x) - 24, int(x) + 25):
			var inside := y > 270 or pow((px - x) / 25.0, 2) + pow((y - 270) / 24.0, 2) < 1.0
			if inside:
				var pupil := pow((px - x - shift.x) / 18.0, 2) + pow((y - 269 - shift.y) / 23.0, 2) < 1.0
				img.set_pixel(px, y, DARK if pupil else WHITE)
	var arch := _arch(x, 270.0, 25.0, 23.0)
	_line([Vector2(x - 25, 292)] + arch + [Vector2(x + 25, 292)], 6.0)


func _lid(x: float, y: float, tilt: float, bend: float) -> void:
	for px in range(int(x) - 28, int(x) + 29):
		var low := y + tilt * (px - x) / 25.0 - bend * (1.0 - pow((px - x) / 28.0, 2))
		var fur := img.get_pixel(px, 241)
		for py in range(241, int(low)):
			img.set_pixel(px, py, fur)
	_line(range(-2, 3).map(func(i): return Vector2(x + 13 * i, y + tilt * i / 2.0 - bend * (1.0 - i * i / 4.0))), 7.0)


func _mouth(mood: String, look: Dictionary) -> void:
	if mood == "own":
		return
	# D'un côté à l'autre : au-dessus il y a le nez, en dessous des dents.
	for y in range(314, 364):
		for x in range(345, 419):
			img.set_pixel(x, y, img.get_pixel(344, y))
	match mood:
		"talk":
			if look.has("grin"):
				_line(_arch(MID, 319.0, 26.0, -13.0), 6.0)
				return
			_oval(Vector2(MID, 329), Vector2(17, 13), DARK)
			_oval(Vector2(MID, 335), Vector2(9, 5), TONGUE)
			if look.has("teeth"):
				for x: float in [374.0, 388.0]:
					_oval(Vector2(x, 322), Vector2(6, 7), WHITE)
		"o":
			_oval(Vector2(MID, 331), Vector2(11, 12), DARK)
			_oval(Vector2(MID, 336), Vector2(6, 4), TONGUE)
		"frown":
			_line(_arch(MID, 336.0, 24.0, 12.0), 6.0)
		"wavy":
			_line([Vector2(358, 330), Vector2(367, 324), Vector2(376, 331), Vector2(386, 324), Vector2(395, 331), Vector2(404, 325)], 6.0)
		"big":
			for y in range(318, 352):
				for x in range(346, 417):
					for one: Array in [[1.0, DARK], [0.76, TONGUE]]:
						if pow((x - MID) / (33.0 * one[0]), 2) + pow((y - 318) / (32.0 * one[0]), 2) <= 1.0 and y >= 318 + (0 if one[0] == 1.0 else 6):
							img.set_pixel(x, y, one[1])


func _arch(x: float, y: float, wide: float, high: float) -> Array:
	return range(13).map(func(i): return Vector2(x - wide * cos(PI * i / 12.0), y - high * sin(PI * i / 12.0)))


func _oval(at: Vector2, r: Vector2, tint: Color) -> void:
	for y in range(int(at.y - r.y), int(at.y + r.y) + 1):
		for x in range(int(at.x - r.x), int(at.x + r.x) + 1):
			if ((Vector2(x, y) - at) / r).length() <= 1.0:
				img.set_pixel(x, y, tint)


func _line(points: Array, wide: float, tint := DARK) -> void:
	for i in points.size() - 1:
		var steps := ceili(points[i].distance_to(points[i + 1])) + 1
		for k in steps + 1:
			_oval(points[i].lerp(points[i + 1], float(k) / steps), Vector2.ONE * wide / 2.0, tint)
