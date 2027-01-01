class_name Geyser
extends Node3D
## Un geyser : il fume, il gronde, puis il crache. Le lapin qui passe dessus à ce moment-là monte avec l'eau et flotte au
## sommet, en panique ; quand la colonne retombe, il plane, oreilles écartées (player.gd). Le dernier de Volcano.GEYSERS
## est la Théière, qui dépose sur le nuage (cloud_isle.gd). Celui de Volcano.DEAD dort tant qu'on lui laisse son œuf.
## L'heure de chacun vient de l'horloge du monde : en ligne, il crache chez tous au même moment.

const REST := 7.0
const GRUMBLE := 2.0
const BLOW := 5.0
const CYCLE := REST + GRUMBLE + BLOW
## De combien il faut être près du trou pour être emporté, et hauteur d'une colonne ordinaire.
const REACH := 1.75
const HIGH := 9.5
## Au-delà, on ne le regarde ni ne l'entend.
const FAR := 110.0
const NEAR := 32.0
## Temps qu'il garde au moins celui qui entre dans une colonne déjà haute.
const STAY := 3.0
const DROPS := 130
## Filets d'eau que le sommet lance, et ceux que le lapin envoie en se débattant.
const JETS := 34
const SHAKEN := 22

var world: Node3D
## Hauteur de sa colonne, et son décalage dans le cycle.
var high := HIGH
var offset := 0.0
## Où il dépose ceux qu'il porte ; Vector3.INF : là où ils sautent.
var goal := Vector3.INF
## Celui qui couve un œuf ne crache pas.
var broods := false
var _column: Node3D
var _water: ShaderMaterial
var _rain: ShaderMaterial
var _jets: ShaderMaterial
var _cap: Node3D
var _phase := 0.0
## De combien il a prolongé son jet pour quelqu'un ; rendu pendant qu'il se repose.
## shortcut: chacun prolonge chez soi, en ligne un ami peut le voir flotter sur une eau retombée ; à envoyer si ça gêne.
var _held := 0.0
var _fits := 0.0
var _spat := false
## Ceux qui paniquent là-haut : leur lapin, et ses effets.
var _frights := {}


static func plant(w: Node3D) -> void:
	var all := Volcano.GEYSERS + [Volcano.DEAD]
	var vents: Array[Vector3] = []
	for i in all.size():
		var made := Geyser.new()
		made.name = "Geyser%d" % i
		made.world = w
		made.offset = i * CYCLE * 0.382
		w.add_child(made)
		w._place_on_ground(made, all[i].x, all[i].y)
		vents.append(made.global_position)
		made.broods = all[i] == Volcano.DEAD
		if i == Volcano.GEYSERS.size() - 1:
			var isle := CloudIsle.new()
			isle.plant(w, made.global_position)
			made.high = isle.global_position.y - made.global_position.y + 1.2
			made.goal = isle.global_position + Vector3(0, 0.1, 2.6)
	w.volcano._puffs("Vents", 90, {"period": 3.4, "rise": 3.0, "drift": 0.5, "wind": Vector2(-1.2, -0.5), "sizes": Vector2(0.5, 2.3),
		"young": Color(1, 1, 1, 0.75), "old": Color(0.96, 0.98, 1.0, 0.2)}, func(dice: RandomNumberGenerator) -> Vector3: return vents[dice.randi() % (vents.size() - 1)] + Vector3.UP * 0.3)


func _ready() -> void:
	_column = Node3D.new()
	add_child(_column)
	_water = _paint(preload("res://shaders/geyser.gdshader"))
	var water := _show(_sheet(), _water)
	# Le plus haut, la Théière, monte à près de trente mètres.
	var whole := AABB(Vector3(-6, 0, -6), Vector3(12, 36, 12))
	water.custom_aabb = whole
	_rain = _paint(preload("res://shaders/geyser_drops.gdshader"))
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_custom_data = true
	drops.mesh = QuadMesh.new()
	drops.instance_count = DROPS
	for i in DROPS:
		drops.set_instance_transform(i, Transform3D.IDENTITY)
		drops.set_instance_custom_data(i, Color(float(i) / DROPS, 0, 0))
	var rain := MultiMeshInstance3D.new()
	rain.multimesh = drops
	rain.material_override = _rain
	rain.custom_aabb = whole
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.add_child(rain)
	_jets = _paint(preload("res://shaders/jets.gdshader"))
	_column.add_child(streams(JETS, _jets, whole))
	# La brume qui roule sous le champignon, et celle que l'eau soulève en retombant.
	_cap = _mist(Vector3.ZERO, 12, {"period": 1.7, "rise": -2.6, "drift": 2.6, "sizes": Vector2(0.5, 2.0), "young": Color(1, 1, 1, 0.40), "old": Color(0.9, 0.97, 1.0, 0.1)})
	_mist(Vector3.UP * 0.3, 14, {"period": 1.5, "rise": 0.9, "drift": 3.0, "sizes": Vector2(0.5, 1.7), "young": Color(1, 1, 1, 0.8), "old": Color(0.9, 0.97, 1.0, 0.15)})
	var foot := Splash.churn(_column, 1.7)
	foot.position.y = 0.15
	_column.hide()


func _paint(look: Shader) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = look
	return paint


func _show(mesh: Mesh, paint: Material) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = paint
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.add_child(view)
	return view


## La nappe que le shader met en forme : 14 rangs pour la colonne, 16 pour le champignon. La même pour tous.
static func _sheet() -> Mesh:
	if not Props.forms.has("geyser"):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SIDES := 40
		for r in 32:
			for s in SIDES + 1:
				# Le rang 14 finit la colonne, le 15 commence le champignon : aucun triangle ne les relie.
				made.set_uv(Vector2(float(s) / SIDES, r / 14.0 if r < 15 else 1.0001 + 0.9998 * (r - 15) / 16.0))
				made.add_vertex(Vector3.ZERO)
		for r in 31:
			for s in SIDES if r != 14 else 0:
				var i := r * (SIDES + 1) + s
				for k: int in [i, i + 1, i + SIDES + 1, i + 1, i + SIDES + 2, i + SIDES + 1]:
					made.add_index(k)
		Props.forms["geyser"] = made.commit()
	return Props.forms["geyser"]


## Des filets d'eau (shaders/jets.gdshader) : un ruban par filet.
static func streams(count: int, paint: ShaderMaterial, bounds: AABB) -> MultiMeshInstance3D:
	if not Props.forms.has("filet"):
		var strip := PlaneMesh.new()
		strip.size = Vector2.ONE
		strip.subdivide_depth = 11
		Props.forms["filet"] = strip
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = Props.forms["filet"]
	all.instance_count = count
	for i in count:
		all.set_instance_transform(i, Transform3D.IDENTITY)
		all.set_instance_custom_data(i, Color(float(i) / count, 0, 0))
	var view := MultiMeshInstance3D.new()
	view.multimesh = all
	view.material_override = paint
	view.custom_aabb = bounds
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view


func _mist(at: Vector3, count: int, look: Dictionary) -> Node3D:
	var puffs := MultiMesh.new()
	puffs.transform_format = MultiMesh.TRANSFORM_3D
	puffs.use_custom_data = true
	puffs.mesh = QuadMesh.new()
	puffs.instance_count = count
	for i in count:
		puffs.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.8))
		puffs.set_instance_custom_data(i, Color(i * 0.531, 1.0, 0))
	var view := MultiMeshInstance3D.new()
	view.multimesh = puffs
	view.position = at
	view.material_override = _paint(preload("res://shaders/puff.gdshader"))
	for key: String in look:
		view.material_override.set_shader_parameter(key, look[key])
	view.custom_aabb = AABB(Vector3(-6, -5, -6), Vector3(12, 10, 12))
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.add_child(view)
	return view


## Où en est la colonne, de 0 (rien) à 1 (au plus haut).
func power() -> float:
	var t := _phase - REST - GRUMBLE
	if broods or t < 0.0:
		return 0.0
	return smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(BLOW - 0.9, BLOW, t))


## Le sommet, là où l'on flotte.
func crest() -> Vector3:
	return global_position + Vector3.UP * (high * power() + 0.12 * sin(_phase * 5.0))


## Elle porte encore ; ensuite, elle retombe.
func holds_up() -> bool:
	return not broods and _phase > REST + GRUMBLE and _phase < CYCLE - 0.9


## Il se réveille d'un coup (l'œuf qu'il couvait vient de partir).
func burst_now() -> void:
	broods = false
	offset += REST + GRUMBLE - 0.7 - _phase


## Quelqu'un entre dans une colonne qui va retomber : elle repart de la même hauteur, le temps de le porter jusqu'en haut.
func _again() -> void:
	var t := _phase - REST - GRUMBLE
	var left := BLOW - 0.9 - t
	if left >= STAY:
		return
	# En retombant, elle passe par les mêmes hauteurs qu'en montant : 0,9 s contre 0,5 s.
	var from := t - (STAY - left) if left > 0.0 else 0.5 * (1.0 + left / 0.9)
	_held += t - from
	_phase += from - t


func _physics_process(_delta: float) -> void:
	if world.player == null:
		return
	if broods and Game.eggs.has("geyser") and not world.travelling:
		burst_now()
	_phase = fposmod(Time.get_unix_time_from_system() + offset - _held, CYCLE)
	if _held > 0.0 and _phase < 1.0:
		# Rendu pendant son repos : il gronde toujours avant de repartir.
		_held = maxf(0.0, _held - 5.0)
	if power() <= 0.0 or world.preview or world.travelling:
		return
	for one: CharacterBody3D in world.players:
		var gap: Vector3 = one.global_position - global_position
		if one.spout == null and one.left_spout != self and one.visible and not one.occupied() and not one.seated and not one.flying and Vector2(gap.x, gap.z).length() < REACH and gap.y > -2.0 and gap.y < high * power() + 0.6:
			_again()
			one.soar(self)


func _process(delta: float) -> void:
	if world.player == null:
		return
	var near := INF
	for one in world.players:
		near = minf(near, one.global_position.distance_to(global_position))
	var up := power()
	var seen := near < FAR and up > 0.0
	_column.visible = seen
	if near > FAR or world.preview:
		# Un ami en ligne peut être resté au sommet.
		if not _frights.is_empty():
			_scare()
		return
	if up > 0.0:
		var top := crest().y - global_position.y
		for paint: ShaderMaterial in [_water, _rain, _jets]:
			paint.set_shader_parameter("tall", top)
			paint.set_shader_parameter("force", up)
		_cap.position.y = top - 0.5
		if not _spat:
			_spat = true
			Splash.burst(self, Vector3.UP * 0.3, 1.8)
			if near < NEAR:
				Music.sfx("splash", self, 2.0)
				Music.sfx("water", self, 1.0)
	else:
		_spat = false
		if _phase > REST and not broods:
			# Il gronde : de petites gerbes, de plus en plus serrées.
			if _fits <= 0.0:
				_fits = 0.42 - 0.12 * (_phase - REST)
				Splash.burst(self, Vector3(randf_range(-0.4, 0.4), 0.25, randf_range(-0.4, 0.4)), 0.45)
				if near < NEAR:
					Music.sfx("knock", self, 0.5)
			_fits -= delta
	_scare()


## Tous ceux que l'on voit au sommet, amis en ligne compris, ont leurs effets de panique.
func _scare() -> void:
	var top := crest()
	for one: Node3D in world.company():
		var gap := one.global_position - top
		var there := power() > 0.45 and Vector2(gap.x, gap.z).length() < 1.3 and absf(gap.y) < 1.6
		if there and not _frights.has(one):
			_frights[one] = Fright.new(one)
			one.add_child(_frights[one])
		elif not there and _frights.has(one):
			_frights[one].fade()
			_frights.erase(one)
	for one in _frights.keys():
		if not is_instance_valid(one):
			_frights.erase(one)


## La panique, comme dans Tomodachi Life, mais en retenue : quelques traits pâles derrière lui, un petit cri qui
## s'écrit au-dessus de ses oreilles, l'eau que ses oreilles et ses bras envoient en tournant, et le visage qui va avec.
class Fright extends Node3D:
	const CRY := "AAAAH !"
	## La hauteur des lettres.
	const BIG := 0.40
	const TINTS := [Color("fff6e4"), Color("ffe39a")]
	const SPRAY := {"tall": 1.45, "spread_y": 1.3, "ring": 0.42, "away": Vector2(1.3, 3.4), "up": Vector2(0.6, 3.6), "spin": 2.6, "weight": 8.5,
		"period": 0.75, "trail": 0.15, "widths": Vector2(0.014, 0.040), "force": 1.0}
	var _who: Node3D
	var _letters: Array[Label3D] = []
	var _rays: ShaderMaterial
	var _spray: ShaderMaterial
	var _clock := 0.0
	var _yell := 0.0
	var _gone := false

	func _init(one: Node3D) -> void:
		_who = one

	func _ready() -> void:
		var back := MeshInstance3D.new()
		var disc := QuadMesh.new()
		disc.size = Vector2.ONE * 6.4
		back.mesh = disc
		_rays = ShaderMaterial.new()
		_rays.shader = preload("res://shaders/panic.gdshader")
		_rays.render_priority = -1
		_rays.set_shader_parameter("beat", 5.0 if Game.motion else 0.0)
		_rays.set_shader_parameter("shown", 0.0)
		back.material_override = _rays
		add_child(back)
		back.position.y = 1.25
		for i in CRY.length():
			var l := Props.label(self, CRY[i], Vector3.ZERO, BIG, TINTS[i % TINTS.size()])
			l.outline_size = 14
			l.outline_modulate = Ink.DARK
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			# Elles bougent à chaque image : ce suivi les ramènerait à leur point de départ.
			l.get_node("CurveFollow").queue_free()
			_letters.append(l)
		# Trempé, il tourne : l'eau part en vrille de ses oreilles et de ses bras, comme d'un chien qui s'ébroue.
		_spray = ShaderMaterial.new()
		_spray.shader = preload("res://shaders/jets.gdshader")
		for key: String in SPRAY:
			_spray.set_shader_parameter(key, SPRAY[key])
		var spray := Geyser.streams(Geyser.SHAKEN, _spray, AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0))
		spray.name = "Ebrouement"
		add_child(spray)
		_wear("wide", "big")
		create_tween().tween_property(_rays, "shader_parameter/shown", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _wear(eyes: String, mouth: String) -> void:
		var life := _who.find_child("Alive", true, false) as Alive
		if life:
			life.eyes = eyes
			life.mouth = mouth

	func _process(delta: float) -> void:
		_clock += delta
		# Le cri : une voix qui grimpe et qui tremble.
		_yell -= delta
		if _yell <= 0.0 and _clock < 1.7 and not _gone:
			_yell = 0.085
			Music.cue(620 + 45 * int(_clock * 9.0) + (70 if int(_clock * 23.0) % 2 else 0), 1.12)
		for i in _letters.size():
			var t := (i - (_letters.size() - 1) / 2.0)
			var pop := smoothstep(0.0, 1.0, clampf(_clock * 5.0 - i * 0.35, 0.0, 1.0)) * (1.0 + 0.5 * maxf(0.0, 1.0 - absf(_clock * 5.0 - i * 0.35 - 1.0)))
			var shake := Vector3(sin(_clock * 31.0 + i * 2.0), sin(_clock * 37.0 + i * 3.1), 0) * (0.02 if Game.motion else 0.0)
			var size := maxf(0.01, pop * (1.0 + 0.04 * sin(_clock * 9.0 + i)))
			_letters[i].position = Vector3.UP * 3.0
			_letters[i].pixel_size = BIG / 64.0 * size
			# Décalées à plat sur l'image : chaque vue les lit dans l'ordre.
			_letters[i].offset = Vector2(t * BIG * 0.84 + shake.x, shake.y - 0.022 * t * t) / _letters[i].pixel_size

	func fade() -> void:
		_gone = true
		_wear("open", "own")
		var out := create_tween().set_parallel()
		out.tween_property(_rays, "shader_parameter/shown", 0.0, 0.2)
		out.tween_property(_spray, "shader_parameter/force", 0.0, 0.2)
		for l in _letters:
			out.tween_property(l, "modulate:a", 0.0, 0.2)
			out.tween_property(l, "outline_modulate:a", 0.0, 0.2)
		out.chain().tween_callback(queue_free)
