class_name Tandoori
extends MagmaFight
## L'Anguille Tandoori. À elle : le souffle. Elle brûle une moitié du ponton, puis l'autre. Entre les deux, on lui pousse un
## tonneau de piments dans la gueule : elle s'étouffe, et l'on tire.

const FIRST := 2.3
const SECOND := 4.9
const LASTS := 1.5
var _tubs: Array[Dictionary] = []
var _zones: Array[MeshInstance3D] = []
var _fed := 0.0


func _init() -> void:
	lesson = [["bond", "propre", "morsure", "pluie"], ["propre", "vague", "morsure", "deluge"]]
	every = [["bond", "propre", "vague", "morsure"], ["deluge", "propre", "vague", "morsure"]]


## Un tonneau cerclé, plein à ras bord.
static func barrel(root: Node3D, big := 1.0) -> void:
	Props.turned(root, [Vector2(0.0, 0.0), Vector2(0.40, 0.0), Vector2(0.52, 0.32), Vector2(0.55, 0.55), Vector2(0.52, 0.80), Vector2(0.42, 1.08), Vector2(0.34, 1.08), Vector2(0.0, 1.0)].map(func(p): return p * big), Vector3.ZERO, Color("a86f45"), 14)
	for y: float in [0.22, 0.86]:
		Props.part(root, "drum", Vector3(0, y * big, 0), Vector3(1.05, 0.09, 1.05) * big, Color("5b4a4a"))
	for i in 7:
		var a := i * 2.4
		var hot := Props.part(root, "ball", Vector3(cos(a) * 0.05 * i, 1.08 + 0.05 * (i % 3), sin(a) * 0.05 * i) * big, Vector3(0.18, 0.16, 0.36) * big, Color("e5432e") if i % 3 else Color("ff8a3a"))
		hot.rotation = Vector3(0.3, a, 0)


func _boulder(parent: Node3D, at: Vector3, big: float) -> Node3D:
	var tub := Node3D.new()
	parent.add_child(tub)
	tub.position = at
	barrel(tub, big * 0.9)
	return tub


func _plan_own(dice: RandomNumberGenerator) -> void:
	_move.side = dice.randi() % 2 * 2 - 1
	_fed = 0.0
	_move.time = SECOND + LASTS + 0.7
	for x: float in [-3.4, 3.4]:
		var view := Node3D.new()
		lair.add_child(view)
		view.position = Vector3(x, 0, 3.4)
		barrel(view, 1.15)
		# Vers le bord : c'est par là qu'on le pousse.
		var hint := Node3D.new()
		view.add_child(hint)
		for s: float in [-1.0, 1.0]:
			Props.part(hint, "box", Vector3(0.22 * s, 0, 0), Vector3(0.7, 0.2, 0.2), Color("ffe066")).rotation.z = 0.8 * s
		_tubs.append({"view": view, "gone": false, "hint": hint})


func _do_own(t: float) -> void:
	if _fed > 0.0:
		_choke(t - _fed)
		return
	if t < 0.5:
		antre.swim(Vector3(0, 0, -9), Vector3(1, 0, 0), t * 2.0)
	if _at(0.5):
		antre.shade_near = 0.0
		lair.splash(Vector3(0, 0, -8), 1.6)
	var side: float = _move.side
	for i in 2:
		var starts: float = [FIRST, SECOND][i]
		var half: float = side if i == 0 else -side
		if _at(starts - 1.6):
			_threaten(half, starts)
			Music.foley("souffle", 4.0, 0.6)
			_shout(antre.on_screen(Vector3(half * 6.5, 4.4, -7)), "Elle inspire…", Ink.PAPER)
		if _at(starts):
			Music.play_file(Antre.SFX + "torche.ogg", 3.0, 0.7)
			Music.play_file(Antre.SFX + "boss_cri.ogg", -8.0, 1.2)
		if t > starts and t < starts + LASTS:
			antre.shake = maxf(antre.shake, 0.06)
			if Engine.get_process_frames() % 3 == 0:
				_flame(Vector3(half * randf_range(1.0, 8.0), 0.2, randf_range(0.6, 6.4)), 14)
				for k in 4:
					_flame(_jaws().lerp(Vector3(half * 4.0, 0.5, 2.0), (k + randf()) / 4.0), 7)
			for f in fighters:
				if lair.to_local(f.body.global_position).x * half > 0.0:
					_wound(f)
	var up := smoothstep(0.5, 1.0, t) * (1.0 - smoothstep(_move.time - 0.6, _move.time, t))
	var look: float = side if t < FIRST + LASTS else -side
	if t > 0.5:
		_show_fish(Vector3(-look * 1.5, lerpf(-7.0, 3.4, up) + 0.2 * sin(t * 4.0), -6.5), Vector2(look, 0.12), 0.04 * sin(t * 30.0))
	_push()


## Du vrai feu, lui : pas aux couleurs du lac.
func _flame(at: Vector3, many: int) -> void:
	var kept := Surge.tones
	Surge.tones = []
	Torch.burst(lair, at, many, 6.0, 0.38, 3.0, 0.6)
	Surge.tones = kept


## La moitié du ponton qui va brûler.
func _threaten(half: float, when: float) -> void:
	var zone := MeshInstance3D.new()
	var flat := PlaneMesh.new()
	flat.size = Vector2(9.0, 7.4)
	zone.mesh = flat
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.albedo_color = Color(1.0, 0.25, 0.12, 0.42)
	zone.material_override = red
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lair.add_child(zone)
	zone.position = Vector3(half * 4.6, 0.05, 3.5)
	_zones.append(zone)
	var blink := zone.create_tween().set_loops(int((when - (_now - _move.t0)) / 0.3) + 5)
	blink.tween_property(red, "albedo_color:a", 0.16, 0.15)
	blink.tween_property(red, "albedo_color:a", 0.46, 0.15)
	blink.finished.connect(zone.queue_free)


## Un lapin marche contre un tonneau : il roule vers le bord, et saute.
func _push() -> void:
	for i in _tubs.size():
		var tub: Dictionary = _tubs[i]
		if tub.gone:
			continue
		for f in fighters:
			if f.down:
				continue
			var off: Vector3 = tub.view.position - lair.to_local(f.body.global_position)
			if Vector2(off.x, off.z).length() < 1.35 and off.z < 0.35:
				tub.view.position.z -= 3.4 * (_now - _before)
				tub.view.rotation.x -= 5.0 * (_now - _before)
		# Il grelotte et une flèche le montre, tant que personne n'est venu.
		var there := fighters.any(func(f): return not f.down and lair.to_local(f.body.global_position).distance_to(tub.view.position) < 1.6)
		tub.view.rotation.z = 0.0 if there else 0.07 * sin(_now * 34.0) * maxf(0.0, sin(_now * 5.0))
		tub.hint.visible = not there
		tub.hint.position.y = 2.2 + 0.2 * absf(sin(_now * 5.0))
		if tub.view.position.z < 0.9 and f_mine_near(tub.view.position):
			if Net.on():
				Net.fight.rpc("propre", [i])
			_own_news(i)


## Seul celui qui pousse annonce que le tonneau est parti.
func f_mine_near(at: Vector3) -> bool:
	return fighters.any(func(f): return f.mine and not f.down and lair.to_local(f.body.global_position).distance_to(at) < 2.4)


func _own_news(what: int) -> void:
	if _move.get("kind") != "propre" or what >= _tubs.size() or _tubs[what].gone or _fed > 0.0:
		return
	var tub: Dictionary = _tubs[what]
	tub.gone = true
	tub.hint.hide()
	var from: Vector3 = tub.view.position
	var fly: Tween = tub.view.create_tween()
	fly.tween_method(func(k: float):
		tub.view.position = from.lerp(_jaws(), k) + Vector3.UP * 3.0 * sin(k * PI)
		tub.view.rotation.x = -9.0 * k, 0.0, 1.0, 0.45)
	fly.tween_callback(tub.view.hide)
	fly.tween_callback(func():
		if _move.get("kind") == "propre" and _fed <= 0.0:
			_fed = _now - _move.t0
			_move.time = _fed + 4.2)


## Trop piquant.
func _choke(u: float) -> void:
	if _at(_fed + 0.02):
		_shout(antre.on_screen(antre.fish_at + Vector3.UP * 3.0), "Trop piquant !", Ink.GOLD)
		Music.play_file(Antre.SFX + "morsure.ogg", 0.0)
		antre.flash(0.3, 0.3)
		for one in _zones:
			if is_instance_valid(one):
				one.queue_free()
		_zones.clear()
		if Net.leading():
			_lose(full * 0.07)
	_heat = 0.55 * (1.0 - smoothstep(2.8, 3.6, u))
	var down := smoothstep(3.3, 4.1, u)
	_show_fish(Vector3(1.6 * sin(u * 3.0), 3.4 - 11.0 * down, -6.5), Vector2(0.8, -0.5 + 1.4 * down), 0.14 * sin(u * 26.0))
	if int(u * 5.0) != int((u - (_now - _before)) * 5.0):
		_flame(_jaws(), 14)
	var beat: float = PACE[phase].tell * 0.95
	for i in 3:
		if _at(_fed + 0.3 + i * beat * 1.1):
			_aim_at(i, _fed + 0.3 + i * beat * 1.1 + beat, beat)


func _finish_move() -> void:
	super()
	_clear()


func _sweep() -> void:
	super()
	_clear()


func _clear() -> void:
	for one in _tubs:
		one.view.queue_free()
	_tubs.clear()
	for one in _zones:
		if is_instance_valid(one):
			one.queue_free()
	_zones.clear()
	_fed = 0.0
