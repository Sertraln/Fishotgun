class_name Laque
extends MagmaFight
## Le Saumon Laqué. À lui : le nappage. Il tire une traînée de miel d'un bord à l'autre, on s'y englue, et il glisse dessus à
## toute vitesse. À la dernière, il reste collé : c'est le moment.

const PASS := 2.5
var _strips: Array[Dictionary] = []


func _init() -> void:
	lesson = [["bond", "propre", "morsure", "pluie"], ["propre", "vague", "morsure", "deluge"]]
	every = [["bond", "propre", "pluie", "morsure"], ["deluge", "propre", "vague", "morsure"]]


## Une grosse goutte de miel.
func _boulder(parent: Node3D, at: Vector3, big: float) -> Node3D:
	var drop := Node3D.new()
	parent.add_child(drop)
	drop.position = at
	for one: Array in [[Vector3.ZERO, 1.0], [Vector3(0, 0.55, 0), 0.6], [Vector3(0.1, 0.95, 0), 0.3]]:
		Props.part(drop, "ball", one[0] * big, Vector3.ONE * one[1] * big, Color.WHITE, true).material_override = Surge.drop_paint()
	return drop


func _plan_own(dice: RandomNumberGenerator) -> void:
	var lanes := [1.2, 3.2, 5.2]
	_move.passes = []
	for i in 2 + phase:
		_move.passes.append([lanes.pop_at(dice.randi() % lanes.size()), dice.randi() % 2 * 2 - 1])
	_move.stuck = 0.2 + PASS * _move.passes.size() - 0.55
	_move.halt = dice.randf_range(-3.5, 3.5)
	_move.time = _move.stuck + 3.9


func _do_own(t: float) -> void:
	var last: int = _move.passes.size() - 1
	for i in last + 1:
		var lane: float = _move.passes[i][0]
		var way: float = _move.passes[i][1]
		var start := 0.2 + PASS * i
		var u := t - start
		if _at(start):
			_spread(lane, way)
			Music.play_file(Antre.SFX + "crache.ogg", -6.0, 0.7)
		if u > 0.0 and u < 1.35:
			antre.fish.hide()
			antre.swim(Vector3(-way * (12.0 + 2.0 * u), 0, -3.5), Vector3(way, 0, 0), u)
		if _at(start + 1.35):
			lair.splash(Vector3(-way * 11.0, 0, 0.0), 1.6)
			Music.play_file(Antre.SFX + "boss_cri.ogg", -9.0, 1.5)
		if u >= 1.35 and u < 1.95:
			antre.shade_near = 0.0
			var to: float = _move.halt if i == last else way * 16.0
			var x := lerpf(-way * 15.0, to, 1.0 - pow(1.0 - (u - 1.35) / 0.6, 1.6))
			_show_fish(Vector3(x, 1.0, lane), Vector2(way, 0.0), 0.04 * sin(t * 50.0))
			antre.fish_long = 5.6
			Torch.burst(lair, Vector3(x, 0.2, lane), 3, 5.0, 0.2, -11.0)
			for f in fighters:
				var at := lair.to_local(f.body.global_position)
				if absf(at.x - x) < 2.3 and absf(at.z - lane) < 1.0 and at.y < 1.1:
					_wound(f)
	# Il a trop glissé : planté dans la cire, la queue en l'air.
	var v: float = t - _move.stuck
	if v < 0.0:
		return
	if _at(_move.stuck + 0.02):
		_shout(antre.on_screen(Vector3(_move.halt, 4.6, _move.passes[last][0])), "Collé ! Tire !", Ink.PAPER)
		Music.sfx("crash")
		antre.shake = 0.3
	var free := smoothstep(3.1, 3.7, v)
	var way: float = _move.passes[last][1]
	_show_fish(Vector3(_move.halt - way * 5.0 * free, 1.7 + 4.0 * sin(free * PI) - 5.0 * free, _move.passes[last][0] - 8.0 * free), Vector2(way * 0.45, 0.9 - 1.6 * free), 0.10 * sin(t * 21.0) * (1.0 - free))
	antre.fish_long = 5.6
	var beat: float = PACE[phase].tell * 0.9
	for i in 3:
		if _at(_move.stuck + 0.2 + i * beat * 1.08):
			_aim_at(i, _move.stuck + 0.2 + i * beat * 1.08 + beat, beat)


func _spread(lane: float, way: float) -> void:
	var strip := Node3D.new()
	lair.add_child(strip)
	_honey(strip, "box", Vector3(19.0, 0.06, 1.7))
	# Des coulures : un bord de miel n'est jamais droit.
	for i in 9:
		_honey(strip, "drum", Vector3(1.5, 0.06, 0.9), Vector3(-8.4 + 2.1 * i, 0, 0.8 if i % 2 else -0.8))
	strip.scale.x = 0.02
	strip.position = Vector3(-way * 9.5, 0.04, lane)
	var grow := strip.create_tween().set_parallel()
	grow.tween_property(strip, "scale:x", 1.0, 0.7)
	grow.tween_property(strip, "position:x", 0.0, 0.7)
	_strips.append({"z": lane, "view": strip, "until": INF})


## Du miel : jaune vif, lisse, un bord clair et un reflet. Rien d'autre ici ne lui ressemble.
func _honey(root: Node3D, form: String, size: Vector3, at := Vector3.ZERO) -> void:
	for layer: Array in [[0.24, 0.0, Color("fff1b8")], [0.0, 0.03, Color("ffc21f")]]:
		var bit := Props.part(root, form, at + Vector3.UP * layer[1], size + Vector3(layer[0], 0, layer[0]), layer[2])
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = layer[2]
		bit.material_override = paint
	if at == Vector3.ZERO:
		var gleam := Props.part(root, form, Vector3(-size.x * 0.18, 0.07, -size.z * 0.22), Vector3(size.x * 0.3, 0.02, 0.16), Color("fffbe6"))
		gleam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ses gouttes ne brûlent pas : elles collent, et longtemps.
func _landed(at: Vector3) -> void:
	var pool := Node3D.new()
	lair.add_child(pool)
	pool.position = at + Vector3.UP * 0.05
	_honey(pool, "drum", Vector3(2.6, 0.06, 2.6))
	for i in 3:
		_honey(pool, "drum", Vector3(0.9, 0.06, 0.8), Vector3.FORWARD.rotated(Vector3.UP, i * 2.1 + at.x) * 1.2)
	_strips.append({"at": at, "view": pool, "until": _now + 6.0})


func _tumble() -> void:
	super()
	for one in _strips.duplicate():
		if _now > one.until:
			one.view.queue_free()
			_strips.erase(one)
	for f in fighters:
		if f.mine:
			var here := lair.to_local(f.body.global_position)
			var glued := here.y < 0.3 and _strips.any(func(one): return absf(here.z - one.z) < 0.85 if one.has("z") else Vector2(here.x - one.at.x, here.z - one.at.z).length() < 1.3)
			f.body.mire = 0.42 if glued else 1.0


func _finish_move() -> void:
	super()
	for one in _strips:
		one.until = minf(one.until, _now + 2.0)


func _sweep() -> void:
	super()
	for one in _strips:
		one.view.queue_free()
	_strips.clear()
	for f in fighters:
		if f.mine and is_instance_valid(f.body):
			f.body.mire = 1.0
