extends Node2D
## Ce qui part de l'arme : la lance file et plonge, le pistolet crache des bulles, le harpon tend sa
## corde, le fusil arrose, l'arc décoche, l'huître mitraille. Purement visuel : la touche est déjà comptée au clic.
var kind := "fusil"
var from := Vector2.ZERO
var to := Vector2.ZERO
var wide := 30.0
## Perles de ce tir : une à la fois à la pêche, toute la rafale face aux boss.
var pearls := 1
var glow := Color.WHITE
## Trempée dans la lave, l'arme laisse une traînée de feu ; au niveau 7, ce qui part est à ses couleurs.
var hot := false
var top := false
var age := 0.0
var seeds: Array[Vector3] = []

const LIFE := {"lance": 0.42, "pistolet": 0.30, "arc": 0.40, "harpon": 0.55, "huitre": 0.42, "fusil": 0.36}
const INK := Color("0d0a0c")


func _ready() -> void:
	for i in 11:
		seeds.append(Vector3(randf() * TAU, sqrt(randf()), randf()))


func _process(delta: float) -> void:
	age += delta
	if age > LIFE[kind] + (pearls - 1) * 0.035:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t: float = age / LIFE[kind]
	var way := (to - from).normalized()
	var side := way.orthogonal()
	var trail := Color(glow if hot else Color.WHITE, 0.4)
	match kind:
		"lance":
			var fly := minf(age / 0.09, 1.0)
			var tip := from.lerp(to, fly)
			var sink := clampf((t - 0.45) / 0.55, 0.0, 1.0)
			var long := 150.0 * (1.0 - sink)
			var fade := Color(1, 1, 1, 1.0 - sink)
			if fly < 1.0:
				draw_line(from, tip, trail, 14.0)
			_stick(tip - way * long, tip - way * long * 0.42, 7.0, (Color("7d4e38") if top else Color("a86f45")) * fade)
			var root := tip - way * long * 0.45
			var carrot := PackedVector2Array([root - side * 13 * (1.0 - sink), tip, root + side * 13 * (1.0 - sink)])
			if long > 12.0:
				draw_colored_polygon(carrot, (Color("fff5e2") if top else Color("f0812e")) * fade)
				if top:
					# La pointe dorée.
					draw_colored_polygon(PackedVector2Array([carrot[0].lerp(tip, 0.65), tip, carrot[2].lerp(tip, 0.65)]), Color("f6c653") * fade)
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
			# La flèche de l'arc, la même : elle file, puis vibre là où elle s'est plantée.
			var fly := minf(age / 0.07, 1.0)
			var tip := from.lerp(to, fly)
			if fly < 1.0:
				draw_line(from.lerp(tip, 0.3), tip - way * 60.0, trail, 6.0)
			var lean := way.rotated(0.12 * sin(age * 90.0) * (1.0 - t) if fly >= 1.0 else 0.0)
			var fade := Color(1, 1, 1, 1.0 - maxf(0.0, t * 2.0 - 1.0))
			_stick(tip - lean * 92.0, tip - lean * 12.0, 6.0, (Color("d8e2f4") if top else Color("c08a56")) * fade)
			var out := lean.orthogonal()
			for flank: float in [-1.0, 1.0]:
				_patch([tip - lean * 66.0, tip - lean * 84.0 + out * flank * 15.0, tip - lean * 106.0 + out * flank * 15.0, tip - lean * 92.0], (Color("7a5ae0") if top else Color("d8483e")) * fade)
			_patch([tip + lean * 8.0, tip - lean * 14.0 + out * 13.0, tip - lean * 22.0 + out * 11.0, tip - lean * 14.0, tip - lean * 22.0 - out * 11.0, tip - lean * 14.0 - out * 13.0], (Color("7ff0c0") if top else Color("bcc8d4")) * fade)
		"huitre":
			# Des perles blanches, l'une derrière l'autre, qui éclatent en ronds nacrés.
			for i in pearls:
				var p := clampf((age - i * 0.035) / 0.08, 0.0, 1.0)
				if p <= 0.0:
					continue
				var hit := to + Vector2.from_angle(seeds[i % 11].x) * (minf(i, 3.0) * 12.0)
				var at := from.lerp(hit, p)
				if p < 1.0:
					draw_line(at - way * 34.0, at, trail, 7.0)
					draw_circle(at, 10.0, INK)
					draw_circle(at, 7.0, Color("f6c654") if top and i % 2 else Color("fff6ee"))
					draw_circle(at - Vector2(2, 2), 2.5, Color("ffc9dd"))
				else:
					var burst := clampf((age - 0.08 - i * 0.035) / 0.26, 0.0, 1.0)
					draw_arc(hit, 6.0 + 24.0 * burst, 0, TAU, 18, Color([Color("ffc9dd"), Color("c9f2ff"), Color("e6d0ff")][i % 3], 1.0 - burst), 4.0)
			if age < 0.06:
				draw_circle(from, 26.0 if pearls > 1 else 15.0, Color(1, 0.92, 0.97, 0.8))
		"harpon":
			var out := minf(age / 0.08, 1.0) if t < 0.55 else 1.0 - (t - 0.55) / 0.45
			var tip := from.lerp(to, out)
			var rope := PackedVector2Array()
			for i in 17:
				var u := i / 16.0
				rope.append(from.lerp(tip, u) + side * sin(u * PI * 3.0) * 16.0 * maxf(0.0, 1.0 - t * 2.2))
			draw_polyline(rope, INK, 8.0)
			draw_polyline(rope, Color("2f8f8a") if top else Color("e6cf9c"), 4.0)
			# Les torons de la corde, ou les maillons de la chaîne.
			for i in rope.size() - 1:
				var along := (rope[i + 1] - rope[i])
				for k in 2 if along.length() > 14.0 else 1:
					var at := rope[i] + along * (k * 0.5 + 0.25)
					var lean := along.normalized()
					if top:
						draw_arc(at, 5.5, 0, TAU, 8, Color("9ff0e0"), 2.5)
					else:
						draw_line(at - lean * 3.0 - lean.orthogonal() * 2.5, at + lean * 3.0 + lean.orthogonal() * 2.5, Color("a98a58"), 2.0)
			_stick(tip - way * 70, tip - way * 12, 7.0, Color("3f7f86") if top else Color("c99a62"))
			if top:
				# Le trident : deux dents de plus.
				for flank: float in [-1.0, 1.0]:
					_stick(tip - way * 30, tip - way * 22 + side * flank * 17, 4.0, Color("8affd8"))
					_stick(tip - way * 22 + side * flank * 17, tip + way * 2 + side * flank * 17, 4.0, Color("8affd8"))
			_patch([tip + way * 12, tip - way * 20 + side * 18, tip - way * 30 + side * 15, tip - way * 18, tip - way * 30 - side * 15, tip - way * 20 - side * 18], Color("8affd8") if top else Color("bcc8d4"))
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


## Un aplat cerné de noir.
func _patch(points: Array, tint: Color) -> void:
	var line := PackedVector2Array(points)
	draw_colored_polygon(line, tint)
	line.append(line[0])
	draw_polyline(line, Color(INK, tint.a), 4.0)


func _stick(a: Vector2, b: Vector2, thick: float, tint: Color) -> void:
	draw_line(a, b, Color(INK, tint.a), thick + 5.0)
	draw_line(a, b, tint, thick)
