class_name Arenes
## Où l'on se bat contre les autres boss : la banquise, le Grand Sirop, le ponton du désert, la boîte de conserve.
## Même corniche et mêmes murs que l'antre du volcan (lair.gd) : les combats se jouent sur les mêmes distances.


class Rive extends Lair:
	## La lumière du lieu, sa brume du fond, et le ciel derrière.
	var sky := Color("16233f")
	var glow := Color("9fc4ff")
	var high := 7.0
	## La profondeur des joints de la pierre : la glace est lisse, la roche non.
	var grain := 1.0

	func _ready() -> void:
		_dice.seed = 77
		back = Node3D.new()
		add_child(back)
		_ground()
		_water()
		_around()
		lava_light = Props.lamp(self, LAKE + Vector3(0, 8.0, 4.0), glow, 44.0, 3.4)
		lava_light.omni_attenuation = 0.6
		lava_light.light_cull_mask &= ~Toon.CHARACTERS
		var near := Props.lamp(self, Vector3(0, high, 6.0), glow.lerp(Color.WHITE, 0.5), 30.0, 2.6)
		near.omni_attenuation = 0.5
		near.light_cull_mask &= ~Toon.CHARACTERS
		var face := Props.lamp(self, Vector3(0, 1.5, -4.0), glow, 16.0, 1.5)
		face.light_cull_mask = Toon.CHARACTERS
		fill = Props.lamp(self, Vector3(0, 7.0, 13.0), Color("ffe9d6"), 26.0, 0.8)
		fill.omni_attenuation = 0.5
		fill.light_cull_mask = Toon.CHARACTERS
		_bounds()

	func _rock(parent: Node3D, chance: int, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
		var made := super(parent, chance, at, size, color)
		made.material_override = Props.stone(color, grain) if grain > 0.0 else Props.material(color)
		return made

	func daylight(_power: float) -> void:
		pass

	func _ground() -> void:
		pass

	func _around() -> void:
		pass

	func _water() -> void:
		var sheet := PlaneMesh.new()
		sheet.size = LAKE_SIZE * 2.6
		sheet.subdivide_depth = 12
		var surface := MeshInstance3D.new()
		surface.name = "Eau"
		surface.mesh = sheet
		surface.material_override = Surge.dye(Cavern.liquid({"molten": true}, LAKE_SIZE * 1.3))
		surface.position = LAKE + Vector3(0, 0, -4)
		surface.extra_cull_margin = 8.0
		add_child(surface)

	## Un plateau au bord irrégulier, plat dessus, qui plonge dans l'eau.
	func _slab(top: Color, side: Color, jag := 0.5) -> void:
		var rim: Array[Vector3] = []
		for i in 46:
			var a := TAU * i / 46.0
			var wide := WIDE + 2.4 + jag * sin(i * 2.3)
			rim.append(Vector3(cos(a) * wide, 0, 4.6 + sin(a) * (6.6 if sin(a) > 0.0 else 5.0) + jag * 0.6 * sin(i * 4.1)))
		for layer: Array in [[top, true], [side, false]]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			for i in rim.size():
				var one := rim[i]
				var next := rim[(i + 1) % rim.size()]
				var low := one * Vector3(0.93, 0, 0.93) + Vector3(0, -3.2, 0.5)
				var after := next * Vector3(0.93, 0, 0.93) + Vector3(0, -3.2, 0.5)
				for v: Vector3 in [Vector3(0, 0, 4.6), one, next] if layer[1] else [one, low, after, one, after, next]:
					st.add_vertex(v)
			st.generate_normals()
			st.set_material(Props.stone(layer[0], grain) if grain > 0.0 else Props.material(layer[0]))
			var slab := MeshInstance3D.new()
			slab.mesh = st.commit()
			slab.extra_cull_margin = 8.0
			add_child(slab)

	## Ce qui flotte dans l'air : neige, pollen, sable.
	func _motes(tint: Color, wind: Vector3, many := 160, size := 0.09) -> CPUParticles3D:
		var fly := CPUParticles3D.new()
		fly.amount = many
		fly.lifetime = 4.0
		fly.preprocess = 4.0
		fly.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		# Pas plus près : devant la caméra, un flocon cacherait tout.
		fly.emission_box_extents = Vector3(24, 8, 8)
		fly.gravity = Vector3.ZERO
		fly.direction = wind.normalized()
		fly.spread = 12.0
		fly.initial_velocity_min = wind.length() * 0.7
		fly.initial_velocity_max = wind.length() * 1.2
		fly.mesh = Torch.spark_mesh(size)
		fly.color = tint
		add_child(fly)
		fly.position = Vector3(0, 7, -9)
		return fly

	func splash(at: Vector3, force := 1.0, quiet := false) -> void:
		super(at, force, true)
		if not quiet:
			Music.play_file("res://assets/sfx/gerbe_lave.ogg", -9.0 + 6.0 * minf(force, 1.5), randf_range(1.15, 1.35))


class Icebergs extends Rive:
	func _init() -> void:
		stones = [Color("cfe6f2"), Color("a9cfe4"), Color("7fb0d0")]
		sky = Color("182a52")
		glow = Color("a9ccff")
		grain = 0.0

	func _ground() -> void:
		_slab(Color("e9f4fa"), Color("9cc7de"))
		for i in 16:
			var a := PI + PI * i / 15.0
			var big := _dice.randf_range(0.35, 0.8)
			_rock(self, i, Vector3(cos(a) * (WIDE + 2.0), -0.05, 4.4 + sin(a) * 4.6), Vector3(big, big * 0.7, big), stones[i % 3])

	func _around() -> void:
		# Des icebergs, de plus en plus grands vers le fond, et des plaques qui dérivent.
		for i in 15:
			var a := PI * (0.02 + 0.96 * i / 14.0) + PI
			var far := _dice.randf_range(23.0, 31.0)
			var tall := _dice.randf_range(5.0, 13.0)
			for k in 3:
				_rock(self, i * 3 + k, LAKE + Vector3(cos(a) * far + 2.2 * (k - 1), tall * (0.32 - 0.12 * absf(k - 1)), sin(a) * far * 0.8 + 1.2 * k), Vector3(3.6 - 0.6 * k, tall * (1.0 - 0.28 * absf(k - 1)), 3.2), stones[(i + k) % 3])
		for i in 10:
			var a := TAU * i / 10.0
			_rock(self, i, LAKE + Vector3(cos(a) * 17.0, 0.0, sin(a) * 13.0 - 4.0), Vector3(1.9, 0.3, 1.5) * _dice.randf_range(0.7, 1.4), Color("e9f4fa"))
		for i in 46:
			var a := PI + PI * _dice.randf()
			Props.part(self, "box", LAKE + Vector3(cos(a) * 52.0, _dice.randf_range(12.0, 40.0), sin(a) * 46.0), Vector3.ONE * _dice.randf_range(0.14, 0.34), Color("e8f2ff"), true)
		_motes(Color("ffffff"), Vector3(-1.6, -1.8, 0.8), 220)


class Sirop extends Rive:
	func _init() -> void:
		stones = [Color("f3d78c"), Color("e0b45c"), Color("b98338")]
		sky = Color("3a2214")
		glow = Color("fff0c4")
		grain = 0.0

	func _hex(at: Vector3, wide: float, tall: float, tint: Color) -> void:
		var wax := MeshInstance3D.new()
		var form := CylinderMesh.new()
		form.radial_segments = 6
		form.rings = 1
		form.top_radius = wide
		form.bottom_radius = wide
		form.height = tall
		wax.mesh = form
		wax.material_override = Props.material(tint)
		wax.position = at + Vector3.UP * tall / 2.0
		wax.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wax.extra_cull_margin = 8.0
		add_child(wax)

	func _ground() -> void:
		# Une île de cire à six côtés, dans ce qu'il reste de miel.
		_slab(Color("c98f3c"), Color("8a5216"), 0.2)
		for x in range(-6, 7):
			for z in range(-2, 5):
				var at := Vector3(x * 1.74, -0.6, 4.4 + z * 2.0 + (1.0 if posmod(x, 2) else 0.0))
				if Vector2(at.x / 11.0, (at.z - 4.6) / (6.4 if at.z > 4.6 else 4.9)).length() < 0.97:
					_hex(at, 0.98, 0.612 + 0.006 * posmod(x * 3 + z, 3), stones[posmod(x * 2 + z * 5, 7) % 2].lightened(0.12 * posmod(x + z, 2)))

	func _around() -> void:
		for row in 3:
			for i in 23:
				var a := PI + PI * (i + 0.5 * (row % 2)) / 22.0
				_hex(LAKE + Vector3(cos(a) * (25.0 + 2.6 * row), -1.5, sin(a) * (21.0 + 2.6 * row)), 2.1, 7.0 + 6.0 * row + _dice.randf_range(0.0, 5.0), Color("7a5030").lerp(Color("4a2d20"), 0.35 * row + 0.12 * (i % 3)))
		for fall: Array in [[-15.0, -31.0, 3.0], [4.0, -36.0, 4.2], [18.0, -28.0, 2.4]]:
			var pour := MeshInstance3D.new()
			var ribbon := QuadMesh.new()
			ribbon.size = Vector2(fall[2], 15.0)
			ribbon.subdivide_depth = 4
			pour.mesh = ribbon
			pour.material_override = Surge.dye(Cavern.liquid({"molten": true, "flow": Vector2(0, -5)}, Vector2(fall[2], 15.0)))
			pour.position = Vector3(fall[0], LAVA + 7.3, fall[1])
			add_child(pour)
		_motes(Color("fff0a8"), Vector3(0.4, 0.5, 0.2), 90)


class Ponton extends Rive:
	func _init() -> void:
		stones = [Color("c98a4c"), Color("b0713c"), Color("8f5633")]
		sky = Color("dfa35e")
		glow = Color("ffdcae")
		grain = 0.0

	func _ground() -> void:
		var boards := [Color("a86f45"), Color("966039"), Color("b57d50")]
		for i in 27:
			var x := -11.7 + 0.9 * i
			var board := Props.part(self, "box", Vector3(x, -0.09, 4.4 + 0.12 * sin(i * 2.7)), Vector3(0.84, 0.18, 9.6), boards[i % 3])
			board.material_override = Props.wood(boards[i % 3])
			board.rotation.y = 0.012 * sin(i * 5.1)
		for x: float in [-11.0, -5.5, 0.0, 5.5, 11.0]:
			for z: float in [-0.3, 9.0]:
				Props.part(self, "drum", Vector3(x, -1.4, z), Vector3(0.5, 3.4, 0.5), Color("6d452b"))
		for z: float in [0.2, 8.6]:
			Props.part(self, "box", Vector3(0, -0.34, z), Vector3(24.0, 0.3, 0.3), Color("7d5233"))

	func _around() -> void:
		for i in 13:
			var a := PI + PI * i / 12.0
			var wide := _dice.randf_range(7.0, 12.0)
			Props.part(self, "ball", LAKE + Vector3(cos(a) * 34.0, -1.4, sin(a) * 27.0), Vector3(wide * 1.5, _dice.randf_range(5.0, 12.0), wide), stones[i % 3])
		# Des tonneaux de piments ont glissé à l'eau.
		for i in 6:
			var a := TAU * i / 6.0 + 0.5
			var tub := Node3D.new()
			add_child(tub)
			tub.position = LAKE + Vector3(cos(a) * 15.0, 0.15, sin(a) * 9.0 - 5.0)
			tub.rotation = Vector3(1.2, a, 0.3)
			Tandoori.barrel(tub)
		_motes(Color("fff0cf"), Vector3(9.0, 0.3, 0.4), 320, 0.10)


## Sous la fontaine du village : dix-huit ans de pièces, et la lumière qui tombe du bassin.
class Voeux extends Rive:
	const GOLD := Color("f2b63c")

	func _init() -> void:
		stones = [Color("8f8796"), Color("756d80"), Color("5d566b")]
		sky = Color("0d2a33")
		glow = Color("ffe7a6")
		grain = 0.0

	func _coin(at: Vector3, big: float, tilt: Vector3, tint := GOLD) -> void:
		var coin := Props.part(self, "drum", at, Vector3(big, 0.16 * big, big), tint)
		coin.rotation = tilt
		coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _ground() -> void:
		_slab(Color("a49bab"), Color("5d566b"), 0.25)
		# Des pièces perdues, à plat sur la dalle.
		for i in 26:
			var a := TAU * _dice.randf()
			var r := _dice.randf_range(0.3, 0.95)
			_coin(Vector3(cos(a) * r * 11.0, 0.03, 4.6 + sin(a) * r * 5.0), _dice.randf_range(0.4, 0.7), Vector3(0, a, 0), [GOLD, Color("d99a2e"), Color("ffd35e")][i % 3])

	func _around() -> void:
		# Des montagnes d'or tout autour, et des colonnes qui portent la fontaine.
		for i in 11:
			var a := PI + PI * i / 10.0
			var at := LAKE + Vector3(cos(a) * 27.0, -2.0, sin(a) * 22.0)
			var tall := _dice.randf_range(5.0, 10.0)
			Props.part(self, "ball", at, Vector3(11.0, tall * 1.5, 9.0), Color("b97a22"))
			for k in 26:
				var b := TAU * _dice.randf()
				var up := _dice.randf()
				var side := sqrt(maxf(0.0, 1.0 - up * up))
				_coin(at + Vector3(cos(b) * 5.6 * side, tall * 0.76 * up, absf(sin(b)) * 4.7 * side), _dice.randf_range(1.0, 2.0), Vector3(_dice.randf_range(0.2, 1.3), b, _dice.randf_range(-0.5, 0.5)), [GOLD, Color("ffd35e"), Color("e09a2c")][k % 3])
		for x: float in [-19.0, -8.0, 8.0, 19.0]:
			Props.turned(self, [Vector2(1.7, -2.0), Vector2(1.7, 0.6), Vector2(1.1, 1.4), Vector2(1.0, 15.0), Vector2(1.9, 17.0), Vector2(1.9, 19.0)], Vector3(x, 0, -27.0 + 0.2 * absf(x)), stones[0], 12)
		for i in 5:
			var ray := Props.part(self, "box", Vector3(-12.0 + 6.0 * i, 9.0, -20.0), Vector3(1.6 + 0.5 * (i % 2), 30.0, 0.05), Color(1.0, 0.93, 0.66, 0.13), true)
			ray.rotation.z = 0.18
		_motes(Color("ffe9a0"), Vector3(0.1, 0.9, 0.0), 120, 0.10)


## La salle du Terminus, sous l'eau de l'aquarium : on se tient sur la plus grande des tables, et les clients regardent.
class Salle extends Rive:
	func _init() -> void:
		stones = [Color("6b3348"), Color("532638"), Color("3f1c2c")]
		sky = Color("1f0f1a")
		glow = Color("ffd49a")
		grain = 0.0

	func _ground() -> void:
		_slab(Color("f3e6d0"), Color("c9ad92"), 0.15)
		# La broderie de la nappe, et la vaisselle qui a glissé.
		for i in 40:
			var a := TAU * i / 40.0
			Props.part(self, "box", Vector3(cos(a) * 11.6, 0.02, 4.6 + sin(a) * (5.6 if sin(a) > 0.0 else 4.2)), Vector3(0.5, 0.03, 0.5), Color("c0392b") if i % 2 else Color("e8b43c")).rotation.y = -a
		for i in 9:
			var at := Vector3(_dice.randf_range(-10, 10), 0.03, 9.2 + _dice.randf_range(-0.5, 0.5))
			Props.part(self, "drum", at, Vector3(1.0, 0.07, 1.0), Color("dfe6ee"))

	func _around() -> void:
		for i in 23:
			var a := PI * 0.95 + PI * 1.10 * i / 22.0
			var at := LAKE + Vector3(cos(a) * 27.0, 8.0, sin(a) * 23.0)
			var wall := Props.part(self, "box", at, Vector3(4.4, 24.0, 0.8), stones[i % 2])
			wall.rotation.y = -a + PI / 2.0
			if i % 3 == 1:
				var pane := Props.part(self, "box", at.lerp(Vector3(0, 9.0, 0), 0.04), Vector3(2.4, 6.4, 0.2), Color("ffcf7a"), true)
				pane.rotation.y = wall.rotation.y
		# Le balcon, et les clients, en ombres.
		for i in 17:
			var a := PI * 1.02 + PI * 0.96 * i / 16.0
			var at := LAKE + Vector3(cos(a) * 23.6, 3.6, sin(a) * 20.0)
			Props.part(self, "box", at, Vector3(4.8, 0.7, 1.2), Color("e8b43c") if i % 2 else Color("8a5a34")).rotation.y = -a + PI / 2.0
			var who := Sprite3D.new()
			who.texture = load(FishDB.image_path(_dice.randi() % FishDB.count()))
			who.pixel_size = 3.0 / who.texture.get_width()
			who.modulate = Color("2a0f1e")
			who.shaded = false
			who.flip_h = i > 8
			who.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			who.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			add_child(who)
			who.position = at + Vector3(0, 1.7, 0.2)
		# Les autres tables flottent, avec leur cloche.
		for i in 7:
			var a := PI + PI * (i + 0.5) / 7.0
			var at := LAKE + Vector3(cos(a) * 15.0, 0.1, sin(a) * 10.0 - 4.0)
			Props.turned(self, [Vector2(1.9, -0.9), Vector2(1.7, 0.1), Vector2(1.75, 0.16), Vector2(0, 0.16)], at, Color("f3e6d0"), 16)
			var lid := Node3D.new()
			add_child(lid)
			lid.position = at + Vector3.UP * 0.2
			Brochet.bell(lid, 0.8)
		for x: float in [-13.0, 0.0, 13.0]:
			Props.part(self, "box", Vector3(x, 17.0, -17.0), Vector3(0.12, 9.0, 0.12), Color("e8b43c"))
			for k in 9:
				var b := TAU * k / 9.0
				Props.part(self, "ball", Vector3(x + cos(b) * 2.3, 12.4, -17.0 + sin(b) * 2.3), Vector3(0.4, 0.7, 0.4), Color("fff2c0"), true)
		_motes(Color("bfe0f0"), Vector3(0.1, 1.2, 0.0), 110, 0.10)


class Boite extends Rive:
	func _init() -> void:
		stones = [Color("9aa6b8"), Color("7c8799"), Color("5b6475")]
		sky = Color("10131c")
		glow = Color("dbe6ff")

	func _ground() -> void:
		_slab(Color("8c98ab"), Color("565f70"), 0.12)
		# Les cannelures du fond, et des rivets.
		for r: float in [2.6, 4.6, 6.6, 8.6]:
			var ring := MeshInstance3D.new()
			var hoop := TorusMesh.new()
			hoop.inner_radius = r - 0.10
			hoop.outer_radius = r + 0.10
			hoop.ring_segments = 6
			ring.mesh = hoop
			ring.material_override = Props.material(Color("b9c4d6"))
			ring.position = Vector3(0, 0.0, 4.6)
			ring.scale = Vector3(1.1, 0.3, 0.55)
			add_child(ring)

	func _around() -> void:
		# La paroi, cannelée, haute comme une maison.
		for i in 41:
			var a := PI * 0.94 + PI * 1.12 * i / 40.0
			var plate := Props.part(self, "box", LAKE + Vector3(cos(a) * 25.0, 8.0, sin(a) * 23.0), Vector3(2.5, 24.0, 0.7), stones[i % 2])
			plate.rotation.y = -a + PI / 2.0
		for y: float in [1.5, 6.0, 10.5, 15.0]:
			for i in 41:
				var a := PI * 0.94 + PI * 1.12 * i / 40.0
				var bead := Props.part(self, "box", LAKE + Vector3(cos(a) * 24.4, y, sin(a) * 22.4), Vector3(2.4, 0.5, 0.5), Color("c3cddd"))
				bead.rotation.y = -a + PI / 2.0
		# Le couvercle, enroulé là-haut.
		var roll := Props.part(self, "drum", Vector3(0, 15.5, -20.0), Vector3(4.4, 34.0, 4.4), Color("aeb9cb"))
		roll.rotation.z = PI / 2.0
		for i in 5:
			var hang := Props.part(self, "ball", Vector3(-14.0 + 7.0 * i, 12.0, -14.0), Vector3.ONE * 0.7, Color("fff2c0"), true)
			Props.part(self, "box", hang.position + Vector3.UP * 3.0, Vector3(0.08, 6.0, 0.08), Color("3a4050"))
