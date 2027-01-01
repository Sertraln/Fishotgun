class_name Airs
extends Node3D
## L'atmosphère de chaque zone : la brume colorée qu'on voit de loin (shaders/lointain.gdshader), les couleurs de l'image
## quand on y est (ds_screen.gd), et ce qui flotte autour de chaque joueur. La Ruche est dorée et très colorée, le volcan
## couvert de cendre (cendres.gd), le Désert chaud et venteux, la Mine polluée. Tout s'éclaircit une fois le boss battu.

## Par zone, tant que son boss est là puis une fois battu : la couleur de l'air, son épaisseur (part cachée par mètre), la
## force des couleurs de l'image, et sa teinte.
const MOODS := {
	Pays.VOLCAN: [[Color("55434a"), 0.0062, 0.80, Color(1.03, 0.96, 0.94)], [Color("ffb9a0"), 0.0016, 1.12, Color(1.04, 1.0, 0.97)]],
	Pays.GLACE: [[Color("d6e6f8"), 0.0050, 0.86, Color(0.93, 0.99, 1.07)], [Color("d8fff2"), 0.0022, 1.12, Color(0.96, 1.02, 1.05)]],
	Pays.RUCHE: [[Color("f0a83c"), 0.0024, 1.26, Color(1.05, 1.0, 0.89)], [Color("ffdf7c"), 0.0018, 1.42, Color(1.06, 1.02, 0.90)]],
	Pays.DESERT: [[Color("f2a862"), 0.0042, 1.06, Color(1.06, 0.99, 0.90)], [Color("ffcf9a"), 0.0032, 1.18, Color(1.06, 1.0, 0.91)]],
	Pays.MINE: [[Color("77725a"), 0.0074, 0.64, Color(1.0, 1.0, 0.89)], [Color("dcebe6"), 0.0018, 1.02, Color(1.0, 1.0, 1.02)]],
}
const PLAIN := [Color.BLACK, 0.0, 1.0, Color.WHITE]
## Mètres par pixel de la carte de l'air : c'est aussi la douceur des frontières.
const GRAIN := 20
## Secondes pour passer des couleurs d'une zone à celles d'une autre.
const FADE := 2.5

## Ce qui flotte : couleur, taille, combien, vie, sens, vitesse, dispersion, hauteur au-dessus du lapin ; puis, s'il le faut,
## seulement tant que le boss est là (vrai), ou seulement après (faux).
const KINDS := {
	Pays.GLACE: [[Color("dfe9fb"), Vector3.ONE * 0.07, 320, 9.0, Vector3(0.4, -1, 0.1), 1.5, 14.0, 12.0]],
	Pays.RUCHE: [[Color("ffd75a"), Vector3.ONE * 0.06, 110, 8.0, Vector3(0.3, 0.12, 0.2), 0.35, 80.0, 2.6],
		[Color("ff9ecb"), Vector3(0.15, 0.02, 0.10), 34, 9.0, Vector3(0.7, -0.35, 0.2), 0.8, 40.0, 4.2, false]],
	Pays.DESERT: [[Color("f8d9a4"), Vector3(0.42, 0.014, 0.014), 110, 2.6, Vector3(1, 0.02, 0), 10.0, 4.0, 1.4]],
	Pays.MINE: [[Color("302b2a"), Vector3(0.09, 0.02, 0.07), 150, 9.0, Vector3(0.35, -1, 0.15), 0.8, 26.0, 8.0, true],
		[Color("e8f2ff"), Vector3.ONE * 0.045, 60, 7.0, Vector3(0.1, 0.2, 0.1), 0.2, 180.0, 2.4]]}

## D'où sort la fumée de la Mine : la halte, le chevalement, le carreau (y : au-dessus du sol).
const CHIMNEYS: Array[Vector3] = [Vector3(15.4, 4.0, 162.2), Vector3(61, 9.0, 238), Vector3(62.5, 4.0, 214.5)]

## Les herbes sèches qui roulent au vent du Désert : combien par joueur, leur vitesse, et jusqu'où elles vont.
const WEEDS := 6
const GUST := 5.2
const REACH := 26.0

var world: Node3D
var _clouds: Array[Dictionary] = []
var _haze: ShaderMaterial
var _healed := {}
var _vivid := 1.0
var _tint := Color.WHITE
var _heat := 0.0
var _stacks: Array[MultiMeshInstance3D] = []
var _weeds: MultiMeshInstance3D
var _rolling: Array[Dictionary] = []


func plant(w: Node3D) -> void:
	name = "Airs"
	world = w
	w.add_child(self)
	var sheet := MeshInstance3D.new()
	sheet.name = "Lointain"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	sheet.mesh = quad
	sheet.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haze = ShaderMaterial.new()
	_haze.shader = preload("res://shaders/lointain.gdshader")
	# Après la fumée et l'eau.
	_haze.render_priority = 100
	_haze.set_shader_parameter("land", Vector4(Pays.FROM.x, Pays.FROM.y, Pays.TO.x - Pays.FROM.x, Pays.TO.y - Pays.FROM.y))
	sheet.material_override = _haze
	add_child(sheet)
	_plumes()


func _exit_tree() -> void:
	DSScreen.grade(1.0, Color.WHITE, 0.0)


static func healed(zone: int) -> bool:
	return SkyDome.PLACES.has(zone) and int(Game.bosses.get(SkyDome.PLACES[zone][0], 0)) >= 2


static func mood(zone: int) -> Array:
	return MOODS[zone][1 if healed(zone) else 0] if MOODS.has(zone) else PLAIN


## La carte de l'air de tout le pays, à refaire quand une zone guérit.
static func chart() -> Image:
	var plan := Pays.PLAN.get_image()
	var map := Image.create(plan.get_width() / GRAIN, plan.get_height() / GRAIN, false, Image.FORMAT_RGBAH)
	for x in map.get_width():
		for z in map.get_height():
			var sum := Color(0, 0, 0, 0)
			for i in 5:
				for j in 5:
					var one := mood(roundi(plan.get_pixel(x * GRAIN + i * 4 + 2, z * GRAIN + j * 4 + 2).r * 255.0 / 40.0))
					sum += Color(one[0].r, one[0].g, one[0].b, 1.0) * one[1] / 25.0
			map.set_pixel(x, z, sum)
	return map


func _process(delta: float) -> void:
	if world.preview:
		return
	var now := {}
	for zone: int in MOODS:
		now[zone] = healed(zone)
	if now != _healed:
		_healed = now
		for one in _stacks:
			one.visible = not now[Pays.MINE]
		_haze.set_shader_parameter("air", ImageTexture.create_from_image(chart()))
	while _clouds.size() < world.players.size():
		_clouds.append({})
	var outside: bool = world.interior == null and world.cave == null
	_haze.set_shader_parameter("shown", 1.0 if outside else 0.0)
	get_node("Lointain").visible = outside
	for i in _clouds.size():
		var where := -1
		var at := Vector3.ZERO
		if i < world.players.size():
			at = world.players[i].global_position
			where = Pays.zone(at.x, at.z) if outside else -1
		if KINDS.has(where) and not _clouds[i].has(where):
			_clouds[i][where] = KINDS[where].map(_cloud)
		for zone: int in _clouds[i]:
			for k in _clouds[i][zone].size():
				var kind: Array = KINDS[zone][k]
				var cloud: CPUParticles3D = _clouds[i][zone][k]
				cloud.emitting = zone == where and (kind.size() < 9 or kind[8] != healed(zone))
				if zone == where:
					cloud.global_position = at + Vector3(-4 if zone == Pays.GLACE else 0, kind[7], -3)
	_grade(delta, outside)
	_roll(delta, outside)


## shortcut: les couleurs de tout l'écran sont celles de la zone de P1, comme le ciel (day_night.gd).
func _grade(delta: float, outside: bool) -> void:
	if world.players.is_empty() or world.travelling and outside:
		return
	var at: Vector3 = world.players[0].global_position
	# Dedans, et pendant qu'on pêche, les couleurs restent les vraies.
	var here := Pays.zone(at.x, at.z) if outside and not world.hunts.has(world.players[0]) else Pays.CENTRE
	var goal := mood(here)
	var step := 1.0 - exp(-delta * 3.0 / FADE) if outside else 1.0
	_vivid = lerpf(_vivid, goal[2], step)
	_tint = _tint.lerp(goal[3], step)
	_heat = lerpf(_heat, (1.0 - world.day_night.night) if here == Pays.DESERT and Game.motion else 0.0, step)
	DSScreen.grade(_vivid, _tint, _heat)


func _cloud(kind: Array) -> CPUParticles3D:
	var flakes := Garenne.snowfall(self, Vector3.ZERO, Vector3(20, 2, 16), kind[2])
	flakes.lifetime = kind[3]
	flakes.preprocess = 0.0
	flakes.direction = kind[4]
	flakes.initial_velocity_min = kind[5] * 0.8
	flakes.initial_velocity_max = kind[5] * 1.25
	flakes.spread = kind[6]
	(flakes.mesh as BoxMesh).size = kind[1]
	(flakes.mesh as BoxMesh).material = Props.material(kind[0], true)
	return flakes


# --- Le Désert : les herbes qui roulent -------------------------------------------------------------------------------

func _roll(delta: float, outside: bool) -> void:
	var crowd: Array = world.players.filter(func(one): return outside and Pays.zone(one.global_position.x, one.global_position.z) == Pays.DESERT)
	if _weeds == null:
		if crowd.is_empty():
			return
		_weeds = MultiMeshInstance3D.new()
		_weeds.name = "Virevoltants"
		_weeds.multimesh = MultiMesh.new()
		_weeds.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_weeds.multimesh.mesh = Bourgs.mesh("virevoltant")
		_weeds.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
		Bourgs.dress(_weeds, _weeds.multimesh.mesh, true)
		add_child(_weeds)
	_weeds.visible = not crowd.is_empty()
	if crowd.is_empty() or not Game.motion:
		return
	if _rolling.size() != WEEDS * crowd.size():
		_rolling.clear()
		_weeds.multimesh.instance_count = WEEDS * crowd.size()
		for i in WEEDS * crowd.size():
			_rolling.append({"at": Vector3.INF, "size": randf_range(0.55, 1.0), "turn": Basis.IDENTITY, "seed": randf() * TAU})
	for i in _rolling.size():
		var one := _rolling[i]
		var who: Vector3 = crowd[i % crowd.size()].global_position
		# Trop loin sous le vent, elle repart d'en face.
		if one.at == Vector3.INF or one.at.x > who.x + REACH or absf(one.at.z - who.z) > REACH or one.at.x < who.x - REACH - 8.0:
			one.at = who + Vector3(-REACH if one.at != Vector3.INF else randf_range(-REACH, REACH), 0, randf_range(-REACH, REACH) * 0.7)
			one.y = 0.0
			one.up = 0.0
		# Par bourrasques.
		var clock := Time.get_ticks_msec() / 1000.0
		var pace: float = GUST * (0.65 + 0.35 * sin(clock * 0.7 + one.at.x * 0.05)) * (1.3 - 0.4 * one.size)
		var way := Vector3(1, 0, 0.32 * sin(clock * 0.4 + one.seed))
		one.at += way * pace * delta
		var ground: Variant = world.ground_height(one.at.x, one.at.z)
		if ground == null or Pays.zone(one.at.x, one.at.z) != Pays.DESERT or ground < world.water_level(one.at.x, one.at.z) + 0.05:
			one.at.x = INF
			_weeds.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			one.at = Vector3(who.x + REACH + 1.0, 0, who.z)
			continue
		one.up -= 9.0 * delta
		one.y = maxf(0.0, one.y + one.up * delta)
		if one.y == 0.0:
			one.up = randf_range(0.6, 2.6)
		var radius: float = 0.52 * one.size
		one.turn = (Basis(way.cross(Vector3.DOWN).normalized(), pace * delta / radius) * one.turn).orthonormalized()
		# Elle arrive et s'en va en grandissant : rien n'apparaît d'un coup.
		var near: float = clampf((REACH - absf(one.at.x - who.x)) / 3.0, 0.02, 1.0)
		_weeds.multimesh.set_instance_transform(i, Transform3D(one.turn * Basis.from_scale(Vector3.ONE * one.size * near), Vector3(one.at.x, ground + radius + one.y, one.at.z)))


# --- La Mine : les fumées qu'on voit de loin --------------------------------------------------------------------------

## Les cheminées de la Mine crachent tant que la Blindée tire sur le filon.
func _plumes() -> void:
	for at: Vector3 in CHIMNEYS:
		var one := Don.puffs(self, 24, Color(0.17, 0.16, 0.13, 0.92), {"period": 11.0, "rise": 26.0, "drift": 1.6, "wind": Vector2(13.0, -5.0), "sizes": Vector2(1.4, 7.5), "old": Color(0.42, 0.40, 0.31, 0.5)})
		one.position = Vector3(at.x, world.ground_height(at.x, at.z) + at.y, at.z)
		one.custom_aabb = AABB(Vector3(-12, -4, -24), Vector3(44, 44, 40))
		_stacks.append(one)
