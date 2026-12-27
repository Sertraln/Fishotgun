extends Node2D
## Ce qui part de l'arme : la lance file et plonge, le pistolet crache des bulles, le harpon tend sa
## corde, le fusil arrose, l'arc décoche, l'huître mitraille. Purement visuel : la touche est déjà comptée au clic.
var kind := "fusil"
var from := Vector2.ZERO
var to := Vector2.ZERO
var wide := 30.0
var glow := Color.WHITE
var age := 0.0
var seeds: Array[Vector3] = []

const LIFE := {"lance": 0.42, "pistolet": 0.30, "arc": 0.40, "harpon": 0.55, "huitre": 0.42, "fusil": 0.36}
const INK := Color("0d0a0c")


func _ready() -> void:
	for i in 11:
		seeds.append(Vector3(randf() * TAU, sqrt(randf()), randf()))


func _process(delta: float) -> void:
	age += delta
	if age > LIFE[kind]:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t: float = age / LIFE[kind]
	var way := (to - from).normalized()
	var side := way.orthogonal()
	match kind:
		"lance":
			var fly := minf(age / 0.09, 1.0)
			var tip := from.lerp(to, fly)
			var sink := clampf((t - 0.45) / 0.55, 0.0, 1.0)
			var long := 150.0 * (1.0 - sink)
			var fade := Color(1, 1, 1, 1.0 - sink)
			if fly < 1.0:
				draw_line(from, tip, Color(1, 1, 1, 0.35), 14.0)
			_stick(tip - way * long, tip - way * long * 0.42, 7.0, Color("a86f45") * fade)
			var root := tip - way * long * 0.45
			var carrot := PackedVector2Array([root - side * 13 * (1.0 - sink), tip, root + side * 13 * (1.0 - sink)])
			if long > 12.0:
				draw_colored_polygon(carrot, Color("f0812e") * fade)
				draw_polyline(PackedVector2Array([carrot[0], carrot[1], carrot[2], carrot[0]]), Color(INK, 1.0 - sink), 4.0)
				for i in 3:
					_stick(root, root - way * 26 + side * (i - 1) * 17, 5.0, Color("5fbf4a") * fade)
		"pistolet":
			for i in 4:
				var p := clampf(age / 0.10 - i * 0.22, 0.0, 1.0)
				var at := from.lerp(to, p) + side * (seeds[i].z - 0.5) * 22.0 * sin(p * PI)
				var r := (5.0 + 4.0 * seeds[i].y) * (1.0 if p < 1.0 else 1.0 + 3.0 * t)
				draw_circle(at, r, Color(glow, 0.35 * (1.0 - t)))
				draw_arc(at, r, 0, TAU, 18, Color(1, 1, 1, 0.95 * (1.0 - t)), 2.5)
		"arc":
			# La flèche file en laissant un trait d'arc-en-ciel, puis vibre là où elle s'est plantée.
			var fly := minf(age / 0.07, 1.0)
			var tip := from.lerp(to, fly)
			var hues := [Color("ff5a5a"), Color("ff9a3d"), Color("ffd84d"), Color("6fd66a"), Color("4fc3e8"), Color("b06fe0")]
			for i in hues.size():
				draw_line(from.lerp(tip, 0.15) + side * (i - 2.5) * 3.0, tip - way * 60.0 + side * (i - 2.5) * 3.0, Color(hues[i], 0.8 * (1.0 - t)), 3.0)
			var lean := way.rotated(0.12 * sin(age * 90.0) * (1.0 - t) if fly >= 1.0 else 0.0)
			var fade := Color(1, 1, 1, 1.0 - maxf(0.0, t * 2.0 - 1.0))
			_stick(tip - lean * 92.0, tip - lean * 12.0, 5.0, Color("a86f45") * fade)
			for flank: float in [-1.0, 1.0]:
				_stick(tip - lean * 84.0, tip - lean * 104.0 + lean.orthogonal() * flank * 11.0, 4.0, Color("e8506e") * fade)
			draw_colored_polygon(PackedVector2Array([tip + lean * 10.0, tip - lean * 16.0 + lean.orthogonal() * 10.0, tip - lean * 10.0, tip - lean * 16.0 - lean.orthogonal() * 10.0]), Color("fbf3dc") * fade)
		"huitre":
			# Trois perles l'une derrière l'autre, qui éclatent en ronds nacrés.
			for i in 3:
				var p := clampf((age - i * 0.035) / 0.08, 0.0, 1.0)
				if p <= 0.0:
					continue
				var hit := to + Vector2.from_angle(seeds[i].x) * 12.0 * i
				var at := from.lerp(hit, p)
				if p < 1.0:
					draw_line(at - way * 34.0, at, Color(1, 1, 1, 0.5), 7.0)
					draw_circle(at, 10.0, INK)
					draw_circle(at, 7.0, Color("fff6ee"))
					draw_circle(at - Vector2(2, 2), 2.5, Color("ffc9dd"))
				else:
					var burst := clampf((age - 0.08 - i * 0.035) / 0.26, 0.0, 1.0)
					draw_arc(hit, 6.0 + 24.0 * burst, 0, TAU, 18, Color([Color("ffc9dd"), Color("c9f2ff"), Color("e6d0ff")][i], 1.0 - burst), 4.0)
			if age < 0.06:
				draw_circle(from, 26.0, Color(1, 0.92, 0.97, 0.8))
		"harpon":
			var out := minf(age / 0.08, 1.0) if t < 0.55 else 1.0 - (t - 0.55) / 0.45
			var tip := from.lerp(to, out)
			var rope := PackedVector2Array()
			for i in 17:
				var u := i / 16.0
				rope.append(from.lerp(tip, u) + side * sin(u * PI * 3.0) * 16.0 * maxf(0.0, 1.0 - t * 2.2))
			draw_polyline(rope, INK, 8.0)
			draw_polyline(rope, Color("e6bf62"), 4.0)
			_stick(tip - way * 46, tip - way * 12, 6.0, Color("cdd6dc"))
			draw_colored_polygon(PackedVector2Array([tip + way * 8, tip - way * 24 + side * 14, tip - way * 14, tip - way * 24 - side * 14]), Color("cdd6dc"))
		"fusil":
			if age < 0.09:
				for i in 7:
					var a := way.rotated((i - 3) * 0.26)
					draw_colored_polygon(PackedVector2Array([from + a.orthogonal() * 9, from + a * (66 if i % 2 else 40), from - a.orthogonal() * 9]), Color("ffd45c") if i % 2 else Color("ff8a3c"))
			for s in seeds:
				var hit := to + Vector2.from_angle(s.x) * s.y * wide
				if age < 0.07:
					draw_line(from.lerp(hit, age / 0.07 * 0.7), from.lerp(hit, age / 0.07), Color(1, 0.95, 0.75, 0.9), 3.0)
				else:
					var r := 3.0 + 13.0 * t * (0.6 + 0.6 * s.z)
					draw_arc(hit, r, 0, TAU, 14, Color(1, 1, 1, 0.9 * (1.0 - t)), 3.0)


func _stick(a: Vector2, b: Vector2, thick: float, tint: Color) -> void:
	draw_line(a, b, Color(INK, tint.a), thick + 5.0)
	draw_line(a, b, tint, thick)
