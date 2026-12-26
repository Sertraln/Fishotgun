class_name Antre
extends Cinema
## Le Croque-Magma, d'un bout à l'autre : on entre dans le volcan, on le réveille, on le combat (fight.gd), et le
## volcan explose. Posé dans le monde par crater.gd, il disparaît quand on ressort.

const BOSS := "croque_magma"
## Sa taille dans les scènes, en mètres ; au combat, voir MagmaFight.LONG.
const LONG := 12.0
const THEME := "res://assets/music/boss_volcan.ogg"
const CAVE := "res://assets/music/antre_du_volcan.ogg"
const SFX := "res://assets/sfx/"

var door: Crater
var lair: Lair
var fish: MeshInstance3D
var paint: ShaderMaterial
## Où il est (dans le repère de l'antre), vers où il file à l'écran, sa longueur, et de combien il se tord.
var fish_at := Vector3.ZERO
var fish_way := Vector2.RIGHT
var fish_long := LONG
var fish_twist := 0.0
## Son ombre sous la lave : 0 au fond, 1 juste dessous.
var shade_near := 0.0
var shake := 0.0
## La secousse qui ne s'arrête pas, et la fréquence des rochers qui tombent (secondes, 0 : aucun).
var tremor := 0.0
var rubble := 0.0
## On se bat : les autres joueurs en ligne se voient (pals.gd).
var fighting := false
var _shade: MeshInstance3D
var _shade_at := Vector3.ZERO
var _cast_: Array[Dictionary] = []
var _torch: Torch
var _glow: OmniLight3D
var _bubbling: AudioStreamPlayer
var _loops: Callable
var _next_rock := 0.0
var _skip := false
var _filming := false
var _halt: CutscenePause
var _ui: CanvasLayer
var _lines: ColorRect
var _black: ColorRect
var _white: ColorRect


## « scene » : ce que net.gd annonce. « from » : où commencer, pour la console (« combat » ou « fin »).
func play(at: Crater, brief := false, from := "") -> void:
	name = "Antre"
	door = at
	world = door.world
	world.add_child(self)
	world.travelling = true
	world.player = world.players[0]
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	var opened := [false]
	Transition.play(func():
		# En ligne, on part tous ensemble : chacun attend de voir les autres dans la scène.
		var late := Time.get_ticks_msec() + 3000
		while Net.on() and Net.watchers().size() < Net.team.size() and Time.get_ticks_msec() < late:
			await get_tree().process_frame
		_build()
		opened[0] = true)
	while not opened[0]:
		await get_tree().process_frame
	_filming = true
	if from == "":
		if brief:
			await _wake()
		else:
			await _arrive()
			await _wake()
	Game.bosses[BOSS] = maxi(1, int(Game.bosses.get(BOSS, 0)))
	Game.save_soon()
	var won := from == "fin"
	while not won:
		won = await _battle()
		if won:
			break
		var again := await Dialogue.ask(Kin.title(_cast_[0].i), "Il nous a eus… On y retourne ?", ["Encore une fois !", "On ressort."])
		if again != 0:
			await _leave()
			return
	Game.beat_boss(BOSS)
	await _fall()


# --- Décor -----------------------------------------------------------------------

func _build() -> void:
	lair = Lair.new()
	# Placé avant d'être posé : un sol qu'on déplace catapulte ceux qui sont dessus.
	lair.position = Vector3(Volcano.PEAK.x, Cavern.UP, Volcano.PEAK.y)
	add_child(lair)
	world.cave = lair
	# À l'abri sur la corniche, le temps du film.
	world.player.arrive(lair.to_global(Vector3(0, 0.1, 4)), lair.to_global(Vector3(0, 0, -10)))
	world.player.hide()
	world.hud.hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	cam = Camera3D.new()
	cam.far = 220.0
	add_child(cam)
	cam.make_current()
	_inside(true)
	fish = FishSprite.make(BOSS, LONG)
	paint = fish.material_override
	paint.set_shader_parameter("shine", 0.62)
	add_child(fish)
	fish.hide()
	_shade = MeshInstance3D.new()
	_shade.mesh = PlaneMesh.new()
	var dark := ShaderMaterial.new()
	dark.shader = preload("res://shaders/lava_shadow.gdshader")
	dark.set_shader_parameter("shape", FishSprite._art(BOSS))
	dark.render_priority = 1
	_shade.material_override = dark
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
	_bubbling = Music.play_file(SFX + "lave.ogg", -60.0, 1.0, true)
	_ui = CanvasLayer.new()
	_ui.layer = 6
	add_child(_ui)
	_lines = _sheet(Color.WHITE)
	var streaks := ShaderMaterial.new()
	streaks.shader = preload("res://shaders/speed_lines.gdshader")
	_lines.material = streaks
	_white = _sheet(Color(1.0, 0.96, 0.86, 0.0))
	_black = _sheet(Color(0, 0, 0, 0))
	_cast_crew()
	_halt = CutscenePause.new()
	_halt.skip = _hurry
	add_child(_halt)
	Music.play_cutscene(CAVE)


func _exit_tree() -> void:
	if is_instance_valid(_bubbling):
		_bubbling.queue_free()


func _sheet(color: Color) -> ColorRect:
	var made := ColorRect.new()
	made.color = color
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(made)
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return made


## Dans le volcan : ni soleil, ni ciel, ni brume. Dehors, tout revient.
func _inside(on: bool) -> void:
	lair.visible = on
	world.get_node("Sun").visible = not on
	world.day_night.environment.fog_enabled = not on
	if not on:
		cam.environment = null
		return
	var env: Environment = world.get_node("WorldEnvironment").environment.duplicate()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b0508")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7a6684")
	env.ambient_light_energy = 0.55
	env.fog_enabled = false
	cam.environment = env


## Les lapins de la partie, P1 devant : à un, au milieu ; à plusieurs, deux par deux.
func _cast_crew() -> void:
	var seats := Net.watchers()
	for i in Party.cast():
		var who := _cast(Kin.LIST[i].model, lair)
		who.scale = Vector3.ONE * Kin.LIST[i].size
		var k := _cast_.size()
		var gun := who.find_child("Shotgun", true, false) as MeshInstance3D
		var arm: String = Game.kits[k].weapon if seats.is_empty() else Net.loads.get(seats[k].peer, {}).get("gun", "") if seats[k].peer != multiplayer.get_unique_id() else Game.weapon
		if gun:
			gun.visible = arm != ""
			if arm:
				Weapons.dress(gun, arm)
		var shadow := Toon.blob_shadow(0.9)
		who.add_child(shadow)
		shadow.position.y = 0.05
		_act(who, "reste")
		_cast_.append({"i": i, "who": who, "alive": Alive.give(who, Kin.LIST[i].id, [Den.KIDS[i][0]])})
		who.set_meta("alive", _cast_[-1].alive)


## La place du k-ième dans le groupe : de côté, et en retrait.
func _rank(k: int) -> Vector2:
	if _cast_.size() == 1:
		return Vector2(0, 0)
	return [Vector2(0.75, 0.0), Vector2(-0.75, 0.35), Vector2(1.75, 1.4), Vector2(-1.75, 1.6)][k]


func _line_up(z: float) -> void:
	for k in _cast_.size():
		var off := _rank(k)
		_cast_[k].who.position = Lair.way(z + off.y, off.x)
		_cast_[k].who.rotation = Vector3.ZERO


## Côte à côte au bord de la corniche : personne ne cache le lac.
func _row(z: float) -> void:
	_line_up(z)
	for k in _cast_.size():
		_cast_[k].who.position = Vector3(1.5 * (k - (_cast_.size() - 1) * 0.5), 0, z)


## Tous avancent jusqu'à z, en suivant le couloir.
func _march(z: float, speed: float) -> void:
	for k in _cast_.size():
		var off := _rank(k)
		var who: Node3D = _cast_[k].who
		var from := who.position.z
		var goal := z + off.y
		var by := []
		for i in 5:
			by.append(Lair.way(lerpf(from, goal, (i + 1) / 5.0), off.x))
		_trot(who, by, speed)


func _mood(eyes: String, mouth := "own") -> void:
	for one in _cast_:
		one.alive.eyes = eyes
		one.alive.mouth = mouth


# --- Boucle ---------------------------------------------------------------------

## « Passer la scène » : les plans défilent d'un coup, jusqu'au combat ou jusqu'au poisson dans les bras.
func _hurry() -> void:
	_skip = true
	Dialogue.hush()


## Attend, sauf si l'on passe la scène.
func _wait(time: float) -> void:
	var end := _clock + time
	while _clock < end and not _skip:
		await get_tree().process_frame


func _noise(file: String, db := 0.0, pitch := 1.0) -> void:
	if not _skip:
		Music.play_file(SFX + file + ".ogg", db, pitch)


func on_screen(at: Vector3) -> Vector2:
	var spot := lair.to_global(at)
	return cam.unproject_position(spot - Vector3.UP * CurveFollow.drop(cam, spot))


## L'ombre nage à cet endroit, tournée vers « way ».
func swim(at: Vector3, way: Vector3, near := 1.0) -> void:
	_shade_at = Vector3(at.x, Lair.LAVA + 0.10, at.z)
	shade_near = clampf(near, 0.0, 1.0)
	if way.length() > 0.05:
		_shade.rotation.y = lerp_angle(_shade.rotation.y, atan2(-way.z, way.x), 0.2)


func lines(strength: float, star: bool, time: float) -> void:
	var mat: ShaderMaterial = _lines.material
	mat.set_shader_parameter("burst", star)
	mat.set_shader_parameter("strength", 0.0)
	var fade := create_tween()
	fade.tween_property(mat, "shader_parameter/strength", 0.0, time).from(strength if Game.motion else 0.0).set_ease(Tween.EASE_IN)


func _process(delta: float) -> void:
	_clock += delta
	if not cam:
		return
	shake = move_toward(shake, 0.0, delta * 0.45)
	var jolt := maxf(shake, tremor) if Game.motion else 0.0
	cam.h_offset = randf_range(-jolt, jolt)
	cam.v_offset = randf_range(-jolt, jolt)
	if _loops.is_valid():
		_loops.call(_clock)
	if rubble > 0.0 and _clock > _next_rock:
		_next_rock = _clock + rubble * randf_range(0.5, 1.5)
		lair.drop(Vector3(randf_range(-15, 15), Lair.LAVA, randf_range(-26, -5)), randf_range(0.7, 1.8))
	_shade.visible = shade_near > 0.0
	_shade.global_position = lair.to_global(_shade_at)
	(_shade.mesh as PlaneMesh).size = Vector2.ONE * fish_long * 1.15
	_shade.material_override.set_shader_parameter("near", shade_near)
	if fish.visible:
		BaitHunt.face(cam, fish, lair.to_global(fish_at), fish_way, fish_long, fish_twist)


# --- L'entrée --------------------------------------------------------------------

## De l'intérieur : le jour, les lapins qui entrent, la torche, le couloir, et la lave au bout.
func _arrive() -> void:
	# 1. L'ouverture, tout au bout du noir : des silhouettes entrent.
	_line_up(Lair.END + 4.5)
	_cut(_shot(lair, Lair.way(34.5, 0.5) + Vector3(0, 0.7, 0), Lair.way(46.0) + Vector3(0, 1.75, 0)), 38.0)
	_glide(_shot(lair, Lair.way(33.5, 0.5) + Vector3(0, 0.9, 0), Lair.way(45.0) + Vector3(0, 1.5, 0)), 5.0)
	_march(38.5, 2.3)
	await _wait(5.2)
	# 2. Trop sombre pour continuer : l'un d'eux allume sa torche.
	var holder: Node3D = _cast_[0].who
	_line_up(29.5)
	for one in _cast_:
		_act(one.who, "reste")
	_torch = Torch.new()
	holder.add_child(_torch)
	_torch.position = Vector3(0.52, 1.24, -0.52)
	_torch.rotation = Vector3(-0.14, 0, -0.16)
	var paw := Node3D.new()
	_torch.add_child(paw)
	paw.position = Vector3(0, -0.30, 0)
	Grip.give(holder, null, paw)
	var spot := holder.position
	_cut(_shot(lair, spot + Vector3(0.9, 1.25, -3.3), spot + Vector3(0.18, 1.22, 0)), 38.0)
	_glide(_shot(lair, spot + Vector3(0.6, 1.3, -2.8), spot + Vector3(0.16, 1.28, 0)), 4.2)
	await _wait(1.1)
	_mood("shut")
	_torch.ignite(_skip)
	lines(0.0, false, 0.1)
	shake = 0.03
	await _wait(0.35)
	_mood("open", "own")
	for one in _cast_:
		one.alive.sights = [_torch]
	await _wait(2.1)
	# 3. Le couloir : la caméra recule devant eux, ils regardent partout.
	_line_up(30.0)
	for one in _cast_:
		one.alive.sights = range(7).map(func(n): return lair.to_global(Lair.way(26.0 - 2.5 * n, 2.6 * (1 if n % 2 else -1)) + Vector3(0, 0.6 + 0.7 * (n % 5), 0)))
	_march(17.0, 2.0)
	_loops = func(_t):
		var z := holder.position.z
		cam.global_transform = _shot(lair, Lair.way(z - 5.0, -0.5) + Vector3(0, 1.35, 0), Lair.way(z + 1.0) + Vector3(0, 1.25, 0))
	_cut(cam.global_transform, 46.0)
	await _wait(5.4)
	# … puis on passe derrière : quelque chose rougeoie au bout, et ça bouillonne.
	_line_up(20.0)
	_march(13.5, 1.9)
	create_tween().tween_property(_bubbling, "volume_db", -11.0, 3.4)
	_loops = func(_t):
		var z := holder.position.z
		cam.global_transform = _shot(lair, Lair.way(z + (5.0 if _cast_.size() < 3 else 6.8), 0.6) + Vector3(0, 2.9, 0), Lair.way(z - 6.0) + Vector3(0, 0.6, 0))
	await _wait(3.5)
	_loops = Callable()
	# 4. Les visages, que la lave éclaire peu à peu.
	_line_up(12.2)
	for one in _cast_:
		_act(one.who, "reste")
		one.alive.sights = []
		one.alive.stare = lair.to_global(Vector3(0, 0.6, -6))
	_glow = Props.lamp(lair, Lair.way(8.6) + Vector3(0, 0.4, 0), Color("ff7a2a"), 9.0, 0.0)
	_glow.light_cull_mask = Toon.CHARACTERS
	var bask := create_tween()
	bask.tween_property(_glow, "light_energy", 3.0, 2.2).set_trans(Tween.TRANS_SINE)
	if _torch:
		create_tween().tween_property(_torch, "reach", 0.45, 2.2)
	var far := 3.3 if _cast_.size() == 1 else 4.1
	_cut(_shot(lair, Lair.way(12.4 - far) + Vector3(0, 1.15, 0), Lair.way(12.6) + Vector3(0, 1.22, 0)), 40.0)
	_glide(_shot(lair, Lair.way(12.8 - far) + Vector3(0, 1.15, 0), Lair.way(12.6) + Vector3(0, 1.22, 0)), 3.4)
	await _wait(1.5)
	_mood("wide", "o")
	for one in _cast_:
		one.alive.flick(randi() % 2)
	await _wait(1.7)


## La caméra se retourne d'un coup, le sol tremble, et il sort de la lave.
func _wake() -> void:
	# 5. Le demi-tour, dans les traits de vitesse.
	var eye := Vector3(0, 1.5, 8.3)
	if not _skip:
		if not _glow:
			_line_up(12.2)
			_mood("wide", "o")
			_bubbling.volume_db = -11.0
			_cut(_shot(lair, eye, Vector3(0, 1.2, 12.6)), 40.0)
			await _wait(1.0)
		_cut(_shot(lair, eye, Vector3(0, 1.2, 12.6)), 40.0)
		Music.foley("souffle", 2.0, 1.7)
		lines(1.0, false, 0.6)
		var turn := create_tween()
		turn.tween_method(func(k: float):
			var to := Vector3(sin(k * PI) * 5.0, lerpf(1.2, 0.4, k), eye.z + cos(k * PI) * 5.0)
			cam.global_transform = _shot(lair, eye, to)
			cam.fov = lerpf(40.0, 62.0, k), 0.0, 1.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		await _wait(0.42)
	_bubbling.volume_db = -14.0
	_cut(_shot(lair, eye + Vector3(0, 0.6, -0.5), Vector3(0, 0.2, -12)), 62.0)
	_glide(_shot(lair, eye + Vector3(0, 2.6, -2.0), Vector3(0, 0.4, -14)), 4.4)
	await _wait(0.7)
	# La terre gronde : des boulets de pierre tombent de la voûte.
	_noise("eboulement", 0.0)
	tremor = 0.05
	for i in 9 if not _skip else 0:
		get_tree().create_timer(0.35 * i, false).timeout.connect(func():
			if not _skip:
				lair.drop(Vector3(-11.0 + 5.5 * (i % 5), Lair.LAVA, -20.0 + 4.0 * (i % 4)), 1.0 + 0.35 * (i % 4)))
	await _wait(3.4)
	# Une ombre monte du fond, et tourne sous la surface.
	var began := _clock
	_loops = func(t: float):
		var u := (t - began) / 3.6
		var a := 0.6 + u * 4.4
		var wide := lerpf(12.0, 3.0, u)
		swim(Vector3(cos(a) * wide, 0, -13.0 + sin(a) * wide * 0.55), Vector3(-sin(a), 0, cos(a) * 0.55), minf(u * 1.8, 1.0))
	_cut(_shot(lair, Vector3(-5.5, 5.4, 1.5), Vector3(0.5, Lair.LAVA, -12)), 54.0)
	_glide(_shot(lair, Vector3(-3.0, 4.2, 0.0), Vector3(0.3, Lair.LAVA, -13)), 3.6)
	tremor = 0.03
	await _wait(3.4)
	# Plus un bruit.
	_loops = Callable()
	tremor = 0.0
	Music.cut()
	_bubbling.volume_db = -60.0
	create_tween().tween_property(self, "shade_near", 0.0, 0.5)
	# 6. Derrière les lapins, tout petits devant le lac. Il jaillit.
	_row(4.6)
	for one in _cast_:
		one.alive.stare = lair.to_global(Vector3(0, 6.0, -12))
	if _torch:
		_torch.reach = 0.6
	_cut(_shot(lair, Vector3(0.5, 1.5, 11.0), Vector3(0.2, 4.4, -12)), 56.0)
	await _wait(1.0)
	Music.play_cutscene(THEME, true)
	lair.splash(Vector3(0, 0, -12), 2.6, _skip)
	fish.show()
	shake = 0.4
	lines(1.0, true, 1.0)
	fish_long = LONG
	var from := _clock
	_loops = func(t: float):
		# Il monte d'un trait, plane en hurlant, puis retombe.
		var u := t - from
		var up := 1.0 - pow(1.0 - clampf(u / 0.6, 0.0, 1.0), 3.0)
		var down := pow(clampf((u - 3.3) / 0.75, 0.0, 1.0), 2.0)
		var cry := smoothstep(0.6, 0.8, u) * (1.0 - smoothstep(2.9, 3.2, u))
		fish_at = Vector3(1.6 * down, lerpf(-8.0, 6.4, up) - 14.5 * down + 0.12 * sin(u * 3.0), -12)
		fish_way = Vector2(0.55 + 0.6 * down, lerpf(-1.0, -0.35, cry) + 2.4 * down)
		fish_twist = 0.045 * sin(u * 52.0) * cry
		fish_long = LONG * (1.0 + 0.10 * cry + 0.02 * cry * sin(u * 40.0))
		paint.set_shader_parameter("heat", 0.28 * cry)
	await _wait(0.75)
	_noise("boss_cri", 3.0)
	lines(1.0, true, 2.4)
	tremor = 0.14
	for one in _cast_:
		one.alive.tilt = Vector3(0.22, 0, 0)
		one.alive.flick(0)
		one.alive.flick(1)
	_glide(_shot(lair, Vector3(0.3, 1.2, 9.8), Vector3(0.2, 5.2, -12)), 2.2)
	if not _skip:
		_title()
		for i in 5:
			lair.drop(Vector3(-12.0 + 6.0 * i, Lair.LAVA, -22.0 + 3.0 * (i % 3)), 1.4)
	await _wait(2.45)
	tremor = 0.0
	await _wait(0.75)
	lair.splash(Vector3(1.6, 0, -12), 2.2, _skip)
	shake = 0.25
	await _wait(0.8)
	_loops = Callable()
	fish.hide()


## Son nom, en grand, comme une affiche.
func _title() -> void:
	var card := Ink.label(_ui, FishDB.get_fish(FishDB.index_of(BOSS)).name.to_upper(), 62, Ink.GOLD)
	Ink.stroke(card, 20)
	card.position = Vector2(-700, 540)
	var slide := card.create_tween()
	slide.tween_property(card, "position:x", 56.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_interval(2.3)
	slide.tween_property(card, "position:x", -900.0, 0.25).set_ease(Tween.EASE_IN)
	slide.tween_callback(card.queue_free)


# --- Le combat --------------------------------------------------------------------

func _battle() -> bool:
	_end_shot()
	for one in _cast_:
		one.who.hide()
	lair.back.hide()
	lair.fill.light_energy = 4.5
	fish.hide()
	fish_long = MagmaFight.LONG
	fish_twist = 0.0
	shade_near = 0.0
	_halt.skip = Callable()
	if Music.current_track() != THEME or Music.mode != Music.Mode.NONE:
		Music.play_cutscene(THEME, true)
	_bubbling.volume_db = -20.0
	_cut(_shot(lair, Vector3(0, 8.6, 17.2), Vector3(0, 0.9, -5.0)), 50.0)
	fighting = true
	world.player.show()
	var fight := MagmaFight.new()
	add_child(fight)
	fight.begin(self)
	world.player.set_controls_enabled(true)
	var won: bool = await fight.settled
	fighting = false
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	# Le dernier coup reste un instant à l'écran.
	if won:
		Music.cut()
		Music.sfx("crit")
		Music.perfect(3)
		flash(0.9, 0.5)
		shake = 0.5
	await _wait(0.9 if won else 0.6)
	await _shut(1.0, 0.35)
	fight.queue_free()
	world.player.hide()
	lair.back.show()
	lair.fill.light_energy = 0.8
	for one in _cast_:
		one.who.show()
		_act(one.who, "reste")
		one.alive.tilt = Vector3.ZERO
	_row(4.6)
	fish.hide()
	shade_near = 0.0
	_halt.skip = _hurry
	if not won:
		_mood("sad")
		for one in _cast_:
			one.alive.stare = null
		_cut(_shot(lair, Vector3(1.2, 1.5, 1.2), Vector3(0, 1.0, 5.4)), 42.0)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	await _shut(0.0, 0.35)
	return won


## Fin d'un plan passé ou non : plus rien ne bouge tout seul.
func _end_shot() -> void:
	_skip = false
	_loops = Callable()
	tremor = 0.0
	rubble = 0.0
	paint.set_shader_parameter("heat", 0.0)
	if _torch:
		_torch.queue_free()
		_torch = null
	if _glow:
		_glow.queue_free()
		_glow = null


func _shut(to: float, time: float) -> void:
	await create_tween().tween_property(_black, "color:a", to, time).finished


func flash(strength: float, time: float) -> void:
	create_tween().tween_property(_white, "color:a", 0.0, time).from(strength if Game.motion else strength * 0.3)


## Battus, on ressort par la porte.
func _leave() -> void:
	await Transition.play(func(): _back_to_village())


# --- La fin -----------------------------------------------------------------------

func _fall() -> void:
	# 7. Il flotte au-dessus du lac, et s'illumine de l'intérieur. Le plan tourne tant qu'on lit.
	_end_shot()
	_row(4.6)
	Music.play_file(SFX + "eboulement.ogg", -4.0)
	_mood("wide", "o")
	var began := _clock
	fish.show()
	fish_long = LONG
	tremor = 0.06
	rubble = 0.45
	_bubbling.volume_db = -9.0
	var halo := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * 26.0
	halo.mesh = disc
	var beams := ShaderMaterial.new()
	beams.shader = preload("res://shaders/rays.gdshader")
	beams.set_shader_parameter("tint", Color(1.0, 0.62, 0.22))
	beams.set_shader_parameter("reach", 0.0)
	beams.render_priority = -1
	halo.material_override = beams
	halo.extra_cull_margin = 8.0
	add_child(halo)
	for one in _cast_:
		one.alive.stare = fish
	_loops = func(t: float):
		var u := t - began
		var heat := smoothstep(0.0, 4.0, u) * 0.62
		fish_at = Vector3(0, 5.0 + 1.6 * smoothstep(0.0, 4.0, u) + 0.2 * sin(u * 1.7), -12)
		fish_way = Vector2(1.0, -0.25 + 0.05 * sin(u * 2.1))
		fish_twist = 0.03 * sin(u * 31.0) * heat
		paint.set_shader_parameter("heat", heat + 0.22 * maxf(0.0, sin(u * 5.0)) * heat)
		halo.global_position = lair.to_global(fish_at + Vector3(0, 0, -0.5))
		beams.set_shader_parameter("shown", heat * 1.2)
	_cut(_shot(lair, Vector3(0.9, 1.5, 11.0), Vector3(0.2, 4.2, -12)), 56.0)
	_glide(_shot(lair, Vector3(0.3, 1.2, 9.4), Vector3(0.1, 5.0, -12)), 4.0)
	await _wait(3.6)
	# Volte-face : l'un d'eux a compris.
	var brave: Dictionary = _cast_[mini(1, _cast_.size() - 1)]
	brave.alive.stare = cam
	_cut(_shot(lair, brave.who.position + Vector3(0.6, 1.25, -3.0), brave.who.position + Vector3(0, 1.3, 0)), 38.0)
	lines(0.8, true, 0.9)
	shake = 0.2
	if not _skip:
		await Dialogue.say(Kin.title(brave.i), ["VITE ! COUREZ !"], 1.15)
	halo.queue_free()
	await _run_away()
	await _erupt()


## 8. Le couloir, dans l'autre sens et trois fois plus vite. Tout s'écroule derrière eux.
func _run_away() -> void:
	Music.play_cutscene(THEME, true)
	fish.hide()
	rubble = 0.0
	tremor = 0.10
	_noise("eboulement", 2.0)
	_mood("wide", "big")
	var lead: Node3D = _cast_[0].who
	for k in _cast_.size():
		var off := _rank(k)
		_cast_[k].alive.stare = null
		_cast_[k].who.position = Lair.way(12.0 - off.y, off.x)
		_cast_[k].who.rotation.y = PI
		var by := []
		for i in 7:
			by.append(Lair.way(lerpf(12.0 - off.y, Lair.END + 3.0 - off.y, (i + 1) / 7.0), off.x))
		_trot(_cast_[k].who, by, 7.0)
	var chase := Props.lamp(lair, Vector3.ZERO, Color("ff6a20"), 15.0, 13.0)
	var ahead := Props.lamp(lair, Vector3.ZERO, Color("ffc48a"), 9.0, 1.6)
	ahead.light_cull_mask = Toon.CHARACTERS
	var fallen := [14.0]
	_loops = func(_t):
		var z := lead.position.z
		cam.global_transform = _shot(lair, Lair.way(z + 5.4, -0.7) + Vector3(0, 1.1, 0), Lair.way(z - 3.0) + Vector3(0, 1.5, 0))
		chase.position = Lair.way(z - 3.2) + Vector3(0, 2.2, 0)
		ahead.position = Lair.way(z + 3.0) + Vector3(0, 2.0, 0)
		while fallen[0] < z - 2.6:
			fallen[0] += 0.8
			lair.drop(Lair.way(fallen[0], randf_range(-1.7, 1.7)), randf_range(0.8, 1.7), 4.2)
	_cut(cam.global_transform, 54.0)
	await _wait(5.0)
	_loops = Callable()
	chase.queue_free()
	ahead.queue_free()


## 9. Dehors : l'entrée se bouche, le volcan gonfle, et il explose.
func _erupt() -> void:
	flash(1.0, 0.5)
	_inside(false)
	_bubbling.volume_db = -60.0
	tremor = 0.05
	var out := func(p: Vector3) -> Vector3: return door.to_global(p)
	for k in _cast_.size():
		var one := _cast_[k]
		var who: Node3D = one.who
		who.reparent(door)
		var off := _rank(k)
		who.position = Vector3(off.x * 0.8, 0.02, -1.2 - off.y)
		who.rotation = Vector3(0, PI, 0)
		# Dehors, côte à côte : on les voit tous.
		_trot(who, [Vector3(off.x, 0.02, 1.4), Vector3(1.35 * ((_cast_.size() - 1) * 0.5 - k), 0.02, 3.0)], 6.0)
	cam.global_transform = Transform3D(Basis.IDENTITY, out.call(Vector3(3.0, 1.5, 8.0))).looking_at(out.call(Vector3(0, 1.7, 0)))
	_cut(cam.global_transform, 50.0)
	await _wait(1.0)
	_noise("eboulement", 3.0)
	shake = 0.3
	door.collapse(not _skip)
	await _wait(1.5)
	for one in _cast_:
		var turn: Tween = one.who.create_tween()
		turn.tween_property(one.who, "rotation:y", 0.0, 0.25)
		one.alive.stare = Vector3(Volcano.PEAK.x, 40.0, Volcano.PEAK.y)
	_mood("wide", "o")
	await _wait(1.1)
	# De loin : la montagne entière tremble et se tasse.
	Music.cut()
	var rock: ShaderMaterial = world.volcano.get_node("Ground").material_override
	rock.set_shader_parameter("throb_at", Volcano.PEAK)
	var began := _clock
	var peak := Vector3(Volcano.PEAK.x, Volcano.HEIGHT + Volcano.CONE, Volcano.PEAK.y)
	_loops = func(t: float):
		var u := t - began
		rock.set_shader_parameter("throb", Vector2(smoothstep(0.0, 2.6, u), u))
	Music.play_file(SFX + "eboulement.ogg", 1.0, 0.7) if not _skip else null
	var from := peak + Vector3(-58, -12, 34)
	cam.global_transform = Transform3D(Basis.IDENTITY, from).looking_at(peak + Vector3(0, -7, 0))
	_cut(cam.global_transform, 46.0)
	_glide(Transform3D(Basis.IDENTITY, from + Vector3(7, 1, -4)).looking_at(peak + Vector3(0, -5, 0)), 3.4)
	tremor = 0.10
	await _wait(3.1)
	# Boum.
	flash(1.0, 0.7)
	_noise("eruption", 5.0)
	shake = 0.7
	lines(1.0, true, 1.2)
	_loops = func(t: float):
		var u := t - began - 3.1
		rock.set_shader_parameter("throb", Vector2(maxf(0.0, 1.0 - u * 0.7) * cos(u * 9.0), t))
	var blast := Blast.new()
	world.add_child(blast)
	blast.global_position = peak - Vector3.UP * 3.0
	blast.start()
	await _wait(2.4)
	# Tout en haut, il sort de l'explosion en tournoyant.
	rock.set_shader_parameter("throb", Vector2.ZERO)
	fish.show()
	fish_long = 7.0
	var launch := _clock
	var base := lair.to_local(peak)
	_loops = func(t: float):
		var u := t - launch
		fish_at = base + Vector3(-6.0 * u, 3.0 + 15.0 * u - 3.1 * u * u, 3.0 * u)
		fish_way = Vector2.from_angle(-1.2 + u * 5.5)
		paint.set_shader_parameter("heat", maxf(0.0, 0.7 - 0.22 * u))
		cam.look_at(lair.to_global(fish_at))
	cam.global_transform = Transform3D(Basis.IDENTITY, peak + Vector3(-15, 1.0, 20)).looking_at(peak + Vector3(0, 6, 0))
	_cut(cam.global_transform, 52.0)
	_noise("boss_cri", -4.0, 1.5)
	await _wait(2.7)
	await _receive()
	blast.queue_free()
	rock.set_shader_parameter("throb", Vector2.ZERO)
	await Transition.play(func(): _back_to_village())
	world.hud.toast("L'entrée du volcan est bouchée pour de bon.")


## 10. Il retombe droit dans leurs bras.
func _receive() -> void:
	tremor = 0.02
	_mood("wide", "o")
	var hold: Array[Node3D] = []
	for one in _cast_:
		var arms := preload("res://scripts/player.gd").ArmsOut.new()
		arms.skyward = true
		arms.wanted = 1.0
		one.who.find_children("*", "Skeleton3D", true, false)[0].add_child(arms)
		one.who.rotation.y = PI
		one.alive.stare = null
		one.alive.tilt = Vector3(0.4, 0, 0)
		hold.append(one.who)
	var middle := Vector3.ZERO
	for who in hold:
		middle += who.global_position / hold.size()
	var ahead := door.global_basis.z.normalized()
	var side := door.global_basis.x.normalized()
	cam.global_transform = Transform3D(Basis.IDENTITY, middle + ahead * 6.6 + side * 1.0 + Vector3.UP * 1.3).looking_at(middle + Vector3.UP * 2.2)
	_cut(cam.global_transform, 48.0)
	# Le ciel l'a refroidi, et bien rapetissé.
	fish_long = 3.4
	var top := lair.to_local(middle + Vector3.UP * 3.15)
	var began := _clock
	var landed := [false]
	_loops = func(t: float):
		var u := clampf((t - began) / 1.15, 0.0, 1.0)
		var after := maxf(0.0, t - began - 1.15)
		fish_at = top + Vector3.UP * (24.0 * (1.0 - u * u) - 0.55 * exp(-after * 5.0) * sin(after * 16.0) * float(u >= 1.0))
		fish_way = Vector2(1.0, 0.0) if u >= 1.0 else Vector2.from_angle(u * 13.0)
		fish_twist = 0.04 * sin(after * 9.0) * exp(-after)
		paint.set_shader_parameter("heat", 0.25 * (1.0 - u))
		if u >= 1.0 and not landed[0]:
			landed[0] = true
			shake = 0.35
			Music.sfx("crash")
			dust = Color(0.62, 0.55, 0.52, 0.85)
			_dust(self, to_local(middle), 12, 1.4, 1.2)
			for who in hold:
				# Lourd : ils s'enfoncent, puis tiennent bon.
				var squash := who.create_tween()
				var tall := who.scale.y
				squash.tween_property(who, "scale:y", tall * 0.72, 0.07)
				squash.tween_property(who, "scale:y", tall, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait(2.4)
	_mood("happy", "big")
	tremor = 0.0
	_loops = Callable()
	fish.hide()
	Music.play_cutscene(Music.MAIN_THEME, true)
	var info := FishDB.get_fish(FishDB.index_of(BOSS))
	await Obtained.present(self, cam, middle, info.name, "Le boss du volcan entre dans ton Fishodex !", func(root: Node3D):
		var body := FishSprite.make(BOSS, 1.0)
		body.material_override.set_shader_parameter("shine", 0.35)
		root.add_child(body), 1.5)


## Rend la main devant la porte, comme si de rien n'était (ou presque).
func _back_to_village() -> void:
	_inside(false)
	for one in _cast_:
		one.who.queue_free()
	_cast_.clear()
	door.settle()
	world.cave = null
	var spot := door.to_global(Vector3(0, 0.1, 3.0))
	world.player.show()
	# Face à la porte : la caméra n'est pas dans la montagne, et l'on voit si elle est bouchée.
	world.player.arrive(spot, door.global_position)
	world.player.camera.make_current()
	world.player.set_view(Vector3(world.player.PITCH, world.player.pivot.rotation_degrees.y, 0))
	world.hud.show()
	world.travelling = false
	world.player.set_controls_enabled(true)
	Music.resume_game()
	Net.part()
	queue_free()
