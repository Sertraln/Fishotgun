class_name Antre
extends Cinema
## Le Croque-Magma, d'un bout à l'autre : on entre dans le volcan, on le réveille, on le combat (fight.gd), et le
## volcan explose. Posé dans le monde par crater.gd, il disparaît quand on ressort.

const BOSS := "croque_magma"
## Ses deux autres dessins : tout en armure au premier temps du combat, et après le gros caillou.
const ARMOR := "croque_magma_armure"
const DEAD := "croque_magma_mort"
## Sa taille dans les scènes, en mètres ; au combat, voir MagmaFight.LONG.
const LONG := 12.0
const THEME := "res://assets/music/boss_volcan.ogg"
const CAVE := "res://assets/music/antre_du_volcan.ogg"
const SFX := "res://assets/sfx/"
## La caméra du combat, et ce qu'elle regarde.
const AMBIENT := 0.55
## Où ils s'arrêtent de courir, depuis le panneau de l'arrêt.
const REST_SPOT := Vector3(-1.6, 0, -2.8)
const EYE := Vector3(0, 8.6, 17.2)
const EYE_ON := Vector3(0, 0.9, -5.0)

## Le même film pour les autres boss (duel.gd), chacun avec ses dessins.
var boss := BOSS
var armor := ARMOR
var dead := DEAD
var theme := THEME
## Où est sa gueule sur son dessin, en parts de sa longueur.
var jaws := Vector3(0.23, -0.07, 0)
var door: Crater
var lair: Lair
var fish: MeshInstance3D
var paint: ShaderMaterial
## Où il est (dans le repère de l'antre), vers où il file à l'écran, sa longueur, et de combien il se tord.
var fish_at := Vector3.ZERO
var fish_way := Vector2.RIGHT
var fish_long := LONG
var fish_twist := 0.0
## Écrasé par un choc : 1, il a sa hauteur.
var fish_flat := 1.0
## Ses rayons, quand il s'illumine.
var halo_power := 0.0
## Son ombre sous la lave : 0 au fond, 1 juste dessous.
var shade_near := 0.0
var shake := 0.0
## La secousse qui ne s'arrête pas, et la fréquence des rochers qui tombent (secondes, 0 : aucun).
var tremor := 0.0
var rubble := 0.0
## On se bat : les autres joueurs en ligne se voient (pals.gd).
var fighting := false
var _halo: MeshInstance3D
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


## « scene » : ce que net.gd annonce. « from » : où commencer, pour la console (« combat », « mue » ou « fin »).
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
		won = await _battle(from == "mue")
		if won:
			break
		var again := await Dialogue.ask(Kin.title(_cast_[0].i), Textes.question("boss.perdu"), Textes.answers("boss.perdu"))
		if again != 0:
			await _leave()
			return
	# Le boss compte comme une prise : les armes trempées refroidissent.
	for one in world.players:
		Game.as_player(one.seat, Game.cool_down)
	Game.beat_boss(BOSS)
	await _fall()


# --- Décor -----------------------------------------------------------------------

func _build() -> void:
	lair = _place()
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
	fish = FishSprite.make(armor, LONG)
	paint = fish.material_override
	paint.set_shader_parameter("shine", 0.62)
	add_child(fish)
	fish.hide()
	_shade = MeshInstance3D.new()
	_shade.mesh = PlaneMesh.new()
	var dark := ShaderMaterial.new()
	dark.shader = preload("res://shaders/lava_shadow.gdshader")
	Surge.dye(dark)
	dark.set_shader_parameter("shape", FishSprite._art(boss))
	dark.render_priority = 1
	_shade.material_override = dark
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
	_halo = MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * 26.0
	_halo.mesh = disc
	var beams := ShaderMaterial.new()
	beams.shader = preload("res://shaders/rays.gdshader")
	beams.set_shader_parameter("tint", Color(1.0, 0.62, 0.22))
	beams.set_shader_parameter("reach", 0.0)
	beams.set_shader_parameter("shown", 0.0)
	beams.render_priority = -1
	_halo.material_override = beams
	_halo.extra_cull_margin = 8.0
	add_child(_halo)
	dress(armor)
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


func _place() -> Lair:
	return Lair.new()


func _rival() -> MagmaFight:
	return MagmaFight.new()


## Change son dessin, et son ombre avec.
func dress(id: String) -> void:
	fish.mesh = FishSprite.mesh(id)
	paint.set_shader_parameter("art", FishSprite._art(id))
	_shade.material_override.set_shader_parameter("shape", FishSprite._art(id))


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
	env.ambient_light_energy = AMBIENT
	env.fog_enabled = false
	cam.environment = env


func _ambient(energy: float) -> void:
	if cam.environment:
		cam.environment.ambient_light_energy = energy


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
		Tresors.wear(who)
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
		if fish_flat != 1.0:
			fish.global_basis *= Basis.from_scale(Vector3(1.0 + 0.45 * (1.0 - fish_flat), fish_flat, 1.0))
	_halo.visible = halo_power > 0.0 and fish.visible
	_halo.global_position = fish.global_position + Vector3(0, 0, -0.5)
	_halo.material_override.set_shader_parameter("shown", halo_power)


# --- L'entrée --------------------------------------------------------------------

## De l'intérieur : les lapins qui entrent, le noir complet, la torche, le couloir, et la lave au bout.
func _arrive() -> void:
	var many := _cast_.size()
	# 1. Tout près d'eux, au ras du sol : ils quittent le jour, qui s'éteint dans leur dos.
	lair.fill.light_energy = 0.0
	_ambient(0.30)
	_line_up(Lair.END - 0.5)
	_march(39.5, 1.9)
	var holder: Node3D = _cast_[0].who
	var far := 2.5 if many == 1 else 3.5
	_loops = func(_t):
		var z := holder.position.z
		cam.global_transform = _shot(lair, Lair.way(z - far, 0.7) + Vector3(0, 0.75, 0), Lair.way(z + 0.6) + Vector3(0, 1.15, 0))
	_cut(cam.global_transform, 42.0)
	create_tween().tween_method(func(k: float):
		lair.daylight(1.0 - k)
		_ambient(0.30 * (1.0 - k)), 0.0, 1.0, 3.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _wait(4.1)
	# 2. Le noir. On n'entend que la lave, au loin, et un silex qui rate.
	_loops = Callable()
	lair.daylight(0.0)
	_ambient(0.0)
	_line_up(29.5)
	for one in _cast_:
		_act(one.who, "reste")
	create_tween().tween_property(_bubbling, "volume_db", -26.0, 1.2)
	_torch = Torch.new()
	holder.add_child(_torch)
	_torch.position = Vector3(0.52, 1.24, -0.52)
	_torch.rotation = Vector3(-0.14, 0, -0.16)
	var paw := Node3D.new()
	_torch.add_child(paw)
	paw.position = Vector3(0, -0.30, 0)
	Grip.give(holder, null, paw)
	var spot := holder.position
	var near := 2.35 if many == 1 else 3.1
	_cut(_shot(lair, spot + Vector3(0.62, 1.32, -near), spot + Vector3(0.16, 1.46, 0)), 40.0)
	_glide(_shot(lair, spot + Vector3(0.42, 1.36, -near + 0.35), spot + Vector3(0.14, 1.46, 0)), 5.0)
	await _wait(0.9)
	for i in 2:
		if not _skip:
			_torch.strike()
		await _wait(0.75)
	_mood("shut")
	_torch.ignite(_skip)
	shake = 0.03
	create_tween().tween_method(_ambient, 0.0, 0.16, 0.5)
	await _wait(0.4)
	_mood("open", "own")
	for one in _cast_:
		one.alive.sights = [_torch]
	await _wait(1.9)
	# 3. Le couloir : la caméra recule tout près devant eux, ils regardent partout.
	_line_up(30.0)
	for one in _cast_:
		one.alive.sights = range(7).map(func(n): return lair.to_global(Lair.way(26.0 - 2.5 * n, 2.6 * (1 if n % 2 else -1)) + Vector3(0, 0.6 + 0.7 * (n % 5), 0)))
	_march(17.0, 2.0)
	_loops = func(_t):
		var z := holder.position.z
		cam.global_transform = _shot(lair, Lair.way(z - (2.7 if many == 1 else 3.7), -0.55 if many < 4 else 0.0) + Vector3(0, 1.2, 0), Lair.way(z + 1.0) + Vector3(0, 1.3, 0))
	_cut(cam.global_transform, 44.0)
	await _wait(5.4)
	# … puis on passe derrière : quelque chose rougeoie au bout, et ça bouillonne.
	_line_up(20.0)
	_march(13.5, 1.9)
	create_tween().tween_property(_bubbling, "volume_db", -11.0, 3.4)
	_loops = func(_t):
		var z := holder.position.z
		cam.global_transform = _shot(lair, Lair.way(z + (3.1 if many < 3 else 4.9), 0.8) + Vector3(0, 2.1, 0), Lair.way(z - 6.0) + Vector3(0, 0.9, 0))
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
	create_tween().tween_method(_ambient, 0.16, AMBIENT, 2.2)
	create_tween().tween_property(lair.fill, "light_energy", 0.8, 2.2)
	far = 2.5 if many == 1 else 3.7
	_cut(_shot(lair, Lair.way(12.4 - far) + Vector3(0, 1.15, 0), Lair.way(12.6) + Vector3(0, 1.22, 0)), 40.0)
	_glide(_shot(lair, Lair.way(12.8 - far) + Vector3(0, 1.15, 0), Lair.way(12.6) + Vector3(0, 1.22, 0)), 3.4)
	await _wait(1.5)
	_mood("wide", "o")
	for one in _cast_:
		one.alive.flick(randi() % 2)
	await _wait(1.7)


## La caméra se retourne d'un coup, le sol tremble, et il sort de la lave.
func _wake() -> void:
	_ambient(AMBIENT)
	lair.fill.light_energy = 0.8
	lair.daylight(1.0)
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
	await _circle()
	await _leap()


## Une ombre monte du fond, et tourne sous la surface.
func _circle() -> void:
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


## 6. Derrière les lapins, tout petits devant le lac. Il jaillit.
func _leap() -> void:
	_row(4.6)
	for one in _cast_:
		one.alive.stare = lair.to_global(Vector3(0, 6.0, -12))
	if _torch:
		_torch.reach = 0.6
	_cut(_shot(lair, Vector3(0.5, 1.5, 11.0), Vector3(0.2, 4.4, -12)), 56.0)
	await _wait(1.0)
	Music.play_cutscene(theme, true)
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
	var card := Ink.label(_ui, FishDB.get_fish(FishDB.index_of(boss)).name.to_upper(), 62, Ink.GOLD)
	Ink.stroke(card, 20)
	card.position = Vector2(-700, 540)
	var slide := card.create_tween()
	slide.tween_property(card, "position:x", 56.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_interval(2.3)
	slide.tween_property(card, "position:x", -900.0, 0.25).set_ease(Tween.EASE_IN)
	slide.tween_callback(card.queue_free)


# --- Le combat --------------------------------------------------------------------

func _battle(bare := false) -> bool:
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
	if Music.current_track() != theme or Music.mode != Music.Mode.NONE:
		Music.play_cutscene(theme, true)
	_bubbling.volume_db = -20.0
	_cut(_shot(lair, EYE, EYE_ON), 50.0)
	fighting = true
	world.player.show()
	var fight := _rival()
	add_child(fight)
	fight.begin(self)
	if bare:
		fight._lose(INF)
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
	fight._sweep()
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
	halo_power = 0.0
	fish_flat = 1.0
	lair.daylight(1.0)
	_ambient(AMBIENT)
	lair.fill.light_energy = 0.8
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
	await Transition.play(func(): _back_to_village(door.to_global(Vector3(0, 0.1, 3.0)), door.global_position))


# --- La fin -----------------------------------------------------------------------

## 7. Il se jette sur eux, gueule ouverte… et la voûte a son mot à dire.
func _fall() -> void:
	_end_shot()
	dress(BOSS)
	_row(4.6)
	var brave: Dictionary = _cast_[mini(1, _cast_.size() - 1)]
	_bubbling.volume_db = -9.0
	_mood("wide", "o")
	for one in _cast_:
		one.alive.stare = fish
	fish.show()
	fish_long = LONG
	lair.splash(Vector3(0, 0, -13), 2.6, _skip)
	_noise("boss_cri", 1.0, 0.95)
	lines(1.0, true, 1.3)
	shake = 0.35
	var began := _clock
	_loops = func(t: float):
		# D'un trait, puis de plus en plus lent : le temps retient son souffle.
		var k := 1.0 - pow(1.0 - clampf((t - began) / 1.7, 0.0, 1.0), 2.6)
		fish_at = Vector3(1.2, lerpf(-5.0, 5.0, k), lerpf(-14.0, -3.0, k))
		fish_way = Vector2(0.75, lerpf(-1.0, 0.42, k))
	_cut(_shot(lair, Vector3(-1.9, 1.3, 9.8), Vector3(1.0, 3.2, -5)), 60.0)
	_glide(_shot(lair, Vector3(-1.7, 1.1, 8.9), Vector3(1.0, 3.5, -5)), 1.6)
	await _wait(1.6)
	# Dans son ombre, ils ferment les yeux.
	_mood("shut", "big")
	for one in _cast_:
		one.alive.tilt = Vector3(-0.1, 0, 0)
	lair.fill.light_energy = 0.25
	var close := 2.3 if _cast_.size() == 1 else 4.6
	_cut(_shot(lair, Vector3(0.5, 1.0, 4.6 - close), Vector3(0, 1.3, 4.6)), 38.0)
	tremor = 0.02
	await _wait(1.0)
	await _bonk()
	# Penchés au bord : plus rien. Une bulle, et encore une.
	_row(0.9)
	_mood("wide", "own")
	for one in _cast_:
		one.alive.tilt = Vector3(-0.25, 0, 0)
		one.alive.stare = lair.to_global(Vector3(0, Lair.LAVA, -4.5))
	fish.hide()
	_cut(_shot(lair, Vector3(0.7, 0.2, -2.0 if _cast_.size() == 1 else -3.6), Vector3(0, 1.2, 0.9)), 42.0)
	await _wait(1.0)
	for one in _cast_:
		one.alive.flick(randi() % 2)
	await _wait(0.8)
	# La montagne n'a pas aimé : l'un d'eux a compris.
	_noise("eboulement", 1.0)
	tremor = 0.08
	rubble = 0.3
	shake = 0.25
	_mood("wide", "o")
	for one in _cast_:
		one.alive.tilt = Vector3.ZERO
		one.alive.stare = null
	brave.alive.stare = cam
	var face: Vector3 = brave.who.position
	_cut(_shot(lair, face + Vector3(0.45, 1.2, -2.3), face + Vector3(0, 1.3, 0)), 38.0)
	lines(0.8, true, 0.9)
	if not _skip:
		await Dialogue.say(Kin.title(brave.i), Textes.lines("boss.fuite"), 1.15)
	await _run_away()
	await _erupt()


## 8. De côté : il va refermer la gueule, et un énorme caillou lui tombe sur la tête.
func _bonk() -> void:
	var began := _clock
	var rock := lair._rock(lair, 2, Vector3(0, 30, 0), Vector3(2.9, 2.3, 2.9), Lair.ROCK[0].lightened(0.1))
	fish_long = 9.5
	_loops = func(t: float):
		# Presque arrêté, mais pas tout à fait.
		fish_at = Vector3(0, 3.6, lerpf(-4.4, -2.2, clampf((t - began) / 1.25, 0.0, 1.0)))
		fish_way = Vector2(-1.0, 0.30)
		fish_twist = 0.02 * sin(t * 34.0)
	_cut(_shot(lair, Vector3(9.6, 1.7, 3.6), Vector3(-1.0, 3.6, 0.6)), 56.0)
	_glide(_shot(lair, Vector3(9.0, 1.6, 3.2), Vector3(-1.0, 3.5, 0.7)), 1.2)
	await _wait(0.95)
	var hit := Vector3(0, 6.9, -1.4)
	var drop := rock.create_tween()
	drop.tween_property(rock, "position", hit, 0.3).from(hit + Vector3.UP * 12.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _wait(0.3)
	# BONK.
	dress(DEAD)
	_noise("bonk", 4.0)
	flash(0.7, 0.25)
	shake = 0.5
	tremor = 0.0
	lines(0.9, true, 0.5)
	dust = Color(0.6, 0.52, 0.48, 0.9)
	_dust(lair, hit + Vector3.DOWN * 0.8, 12, 1.6, 0.9)
	fish_twist = 0.0
	var squash := create_tween()
	squash.tween_property(self, "fish_flat", 0.42, 0.05)
	squash.tween_property(self, "fish_flat", 1.0, 0.75).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var stars := _stars()
	var knock := _clock
	_loops = func(t: float):
		var u := t - knock
		# Assommé, il pend un instant dans le vide, puis coule à pic, la pierre sur la tête.
		var fall := maxf(0.0, u - 1.15)
		var low := 13.0 * fall * fall
		fish_at = Vector3(0, 3.1 - low, -2.2 - 3.4 * minf(1.0, fall * 1.4))
		fish_way = Vector2(-1.0, 0.30 - 1.2 * minf(1.0, fall * 1.3))
		rock.position = fish_at + Vector3(0, lerpf(3.2, 3.9, smoothstep(0.0, 0.3, u)) + 0.7 * absf(sin(u * 9.0)) * exp(-u * 4.0), 0.7 - 0.6 * fall)
		stars.position = fish_at + Vector3(0, 3.5, 2.9)
		rock.rotation.z = 0.15 * sin(u * 8.0) * exp(-u * 2.0)
		stars.rotation.y = u * 4.0
	for one in _cast_:
		one.alive.tilt = Vector3(0.15, 0, 0)
	await _wait(0.55)
	_mood("wide", "o")
	await _wait(0.45)
	_noise("sifflet_chute", 0.0)
	await _wait(1.05)
	lair.splash(Vector3(0, 0, -5.6), 2.4, _skip)
	shake = 0.2
	lair.fill.light_energy = 0.8
	_loops = Callable()
	fish.hide()
	stars.queue_free()
	rock.queue_free()
	await _wait(0.7)


## Cinq étoiles qui tournent au-dessus de sa tête.
func _stars() -> Node3D:
	var ring := Node3D.new()
	lair.add_child(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		st.add_vertex(Vector3.ZERO)
		for k in [i + 1, i]:
			var a: float = PI / 2.0 + TAU * k / 10.0
			st.add_vertex(Vector3(cos(a), sin(a), 0) * (0.5 if k % 2 == 0 else 0.22))
	st.generate_normals()
	st.set_material(Props.material(Color("ffd45d"), true))
	var form := st.commit()
	for i in 5:
		var star := MeshInstance3D.new()
		star.mesh = form
		var a := TAU * i / 5.0
		star.position = Vector3(cos(a) * 1.7, 0.25 * (i % 2), sin(a) * 1.7)
		star.rotation.y = PI / 2.0 - a
		ring.add_child(star)
	return ring


## 9. Le couloir, dans l'autre sens et trois fois plus vite : la voûte tombe, et la lave leur court après.
func _run_away() -> void:
	Music.play_cutscene(THEME, true)
	fish.hide()
	rubble = 0.0
	tremor = 0.13
	_noise("eboulement", 3.0)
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
	var ahead := Props.lamp(lair, Vector3.ZERO, Color("ffc48a"), 9.0, 1.6)
	ahead.light_cull_mask = Toon.CHARACTERS
	# La lave remplit tout le couloir derrière eux, la poussière court devant elle.
	var flood := Surge.make(lair, 7.6, 3.3)
	var chase := Props.lamp(flood, Vector3(0, 2.4, 2.0), Color("ff6a20"), 17.0, 12.0)
	chase.light_cull_mask &= ~Toon.CHARACTERS
	var cloud := Don.puffs(flood, 16, Color(0.52, 0.38, 0.34, 0.85), {"period": 0.8, "rise": 3.2, "drift": 2.0, "sizes": Vector2(0.9, 2.6), "ember": 0.9}, Vector3(1.8, 0, 0.6))
	cloud.position.z = 1.4
	var began := _clock
	var fallen := [13.0]
	var cuts := [0]
	_loops = func(t: float):
		var z := lead.position.z
		var u := t - began
		# Trois points de vue : devant eux, dans leur dos, puis la lave sur leurs talons.
		var view := 0 if u < 2.3 else 1 if u < 3.7 else 2
		if view != cuts[0]:
			cuts[0] = view
			shake = 0.3
			cam.fov = [54.0, 64.0, 50.0][view]
			# Vu de dos, la caméra passerait dans les blocs déjà tombés.
			for block: Node3D in get_tree().get_nodes_in_group("eboulis"):
				block.visible = view != 1 or block.position.z > z + 1.0
		match view:
			0: cam.global_transform = _shot(lair, Lair.way(z + 4.6, -0.8) + Vector3(0, 0.8, 0), Lair.way(z - 3.0) + Vector3(0, 1.7, 0))
			1: cam.global_transform = _shot(lair, Lair.way(z - (2.9 if _cast_.size() < 3 else 4.4), 0.7) + Vector3(0, 2.0, 0), Lair.way(z + 6.0) + Vector3(0, 1.0, 0))
			2: cam.global_transform = _shot(lair, Lair.way(z + 3.7, 0.9) + Vector3(0, 0.6, 0), Lair.way(z - 2.0) + Vector3(0, 1.6, 0))
		var behind := z - (9.0 if view == 1 else lerpf(5.4, 3.3, smoothstep(0.0, 5.0, u)) + 0.5 * sin(u * 3.0))
		flood.position = Lair.way(behind)
		ahead.position = Lair.way(z + 3.0) + Vector3(0, 2.0, 0)
		# La voûte et les parois : de gros blocs sur leurs talons, d'autres qui s'écrasent de chaque côté devant eux.
		while fallen[0] < z:
			fallen[0] += 0.36
			var aside := randf_range(1.7, 2.6) * (1.0 if randf() < 0.5 else -1.0)
			# Pas au milieu trop souvent : ils cacheraient la lave.
			if view != 1:
				var middle := randf() < 0.3
				lair.drop(Lair.way(fallen[0] - randf_range(0.2, 1.4), randf_range(-1.0, 1.0) if middle else aside), randf_range(0.6, 1.0) if middle else randf_range(1.1, 2.0), 4.2)
			lair.drop(Lair.way(fallen[0] + (randf_range(6.0, 11.0) if view == 1 else 3.4), aside), randf_range(0.5, 1.3), 4.4)
	_cut(cam.global_transform, 54.0)
	await _wait(5.3)
	_loops = Callable()
	flood.queue_free()
	ahead.queue_free()


## Le sol sous ce point, dehors.
func _ground(x: float, z: float) -> Vector3:
	var y: Variant = world.ground_height(x, z, 60.0)
	return Vector3(x, y if y != null else Volcano.HEIGHT, z)


func _look(from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, from).looking_at(at)


## 10. Dehors : l'entrée s'effondre, ils dévalent le sentier jusqu'à l'arrêt du FishoBus, et le volcan explose.
func _erupt() -> void:
	flash(1.0, 0.5)
	_inside(false)
	_bubbling.volume_db = -60.0
	tremor = 0.10
	var many := _cast_.size()
	var stop: Vector3 = world.bus_stops.filter(func(one): return one.id == "pied")[0].global_position
	var peak := Vector3(Volcano.PEAK.x, Volcano.HEIGHT + Volcano.CONE, Volcano.PEAK.y)
	# Du volcan vers l'arrêt : le côté d'où l'on regarde.
	var away := ((stop - peak) * Vector3(1, 0, 1)).normalized()
	var side := away.cross(Vector3.UP)
	var home := stop + REST_SPOT
	for k in many:
		var who: Node3D = _cast_[k].who
		who.reparent(self)
		var off := _rank(k)
		who.global_position = door.to_global(Vector3(off.x * 0.8, 0.02, -1.0 - off.y))
		who.rotation = Vector3(0, door.global_rotation.y + PI, 0)
		var by := [door.to_global(Vector3(off.x * 0.8, 0.02, 1.6))]
		var trail := [Volcano.ASCENT[-1], Volcano.ASCENT[-2], Volcano.ASCENT[-3]]
		for i in trail.size():
			for half in 2:
				var p: Vector3 = trail[i] if half else (trail[i] + (trail[i - 1] if i else door.global_position)) / 2.0
				by.append(_ground(p.x + off.x * 0.5, p.z + off.y * 0.3))
		var place := home + side * 1.35 * (k - (many - 1) * 0.5)
		by.append(_ground(place.x, place.z))
		_trot(who, by, 6.4)
	var lead: Node3D = _cast_[0].who
	_cut(_look(door.to_global(Vector3(2.4, 1.0, 6.6)), door.to_global(Vector3(-0.2, 1.6, 0))), 50.0)
	_noise("eboulement", 3.0)
	dust = Color(0.5, 0.36, 0.32, 0.9)
	_dust(door, Vector3(0, 0.6, -0.8), 12, 1.7, 1.3)
	await _wait(0.75)
	shake = 0.45
	door.collapse(not _skip)
	await _wait(0.75)
	# Le sentier : des rochers dévalent la pente derrière eux.
	for i in 13 if not _skip else 0:
		_tumble_down(0.16 * i, 0.9 + 0.35 * (i % 4))
	var post := home + away * (4.6 if many < 3 else 6.0) + side * 1.4 + Vector3.UP * 1.5
	_loops = func(_t):
		var middle := Vector3.ZERO
		for one in _cast_:
			middle += one.who.global_position / many
		cam.global_transform = _look(post, middle + Vector3.UP * 1.6)
	_cut(_look(post, lead.global_position + Vector3.UP * 1.6), 44.0 if many < 3 else 54.0)
	await _wait(2.2)
	# À l'arrêt : ils soufflent, puis se retournent.
	_loops = Callable()
	for k in many:
		var one := _cast_[k]
		one.who.find_children("*", "AnimationPlayer", true, false)[0].speed_scale = 1.6
		one.alive.stare = null
		var turn: Tween = one.who.create_tween()
		turn.tween_interval(0.5)
		turn.tween_property(one.who, "rotation:y", atan2(away.x, away.z), 0.3)
	_mood("wide", "o")
	Music.cut()
	# La montagne entière gonfle et se tasse, au-dessus d'eux.
	var rock: ShaderMaterial = world.get_node("Terrain").material_override
	rock.set_shader_parameter("throb_at", Volcano.PEAK)
	var began := _clock
	_loops = func(t: float):
		var u := t - began
		tremor = 0.03 + 0.03 * u
		rock.set_shader_parameter("throb", Vector2(smoothstep(0.0, 2.6, u), u))
	Music.play_file(SFX + "eboulement.ogg", 1.0, 0.7) if not _skip else null
	var from := home + away * (6.4 if many < 3 else 7.6) + side * 1.2 + Vector3.UP * 1.0
	_cut(_look(from, home + Vector3.UP * 5.6 - away * 8.0), 66.0)
	_glide(_look(from - away * 0.8, home + Vector3.UP * 7.2 - away * 8.0), 3.0)
	await _wait(3.1)
	# Boum.
	flash(1.0, 0.7)
	_noise("eruption", 5.0)
	shake = 0.8
	tremor = 0.05
	lines(1.0, true, 1.2)
	_mood("wide", "big")
	_loops = func(t: float):
		var u := t - began - 3.1
		rock.set_shader_parameter("throb", Vector2(maxf(0.0, 1.0 - u * 0.7) * cos(u * 9.0), t))
	var blast := Blast.new()
	world.add_child(blast)
	blast.global_position = peak - Vector3.UP * 3.0
	blast.start()
	await _wait(2.3)
	# De loin : la lave dévale de tous les côtés.
	var far := peak + Vector3(-56, -4, 38)
	_cut(_look(far, peak + Vector3(0, -1, 0)), 56.0)
	_glide(_look(far + Vector3(8, 3, -5), peak + Vector3(0, 2, 0)), 2.6)
	await _wait(2.2)
	# Tout en haut, il sort de l'explosion en tournoyant.
	rock.set_shader_parameter("throb", Vector2.ZERO)
	dress(DEAD)
	fish.show()
	fish_flat = 1.0
	fish_long = 7.0
	var launch := _clock
	var base := lair.to_local(peak)
	_loops = func(t: float):
		var u := t - launch
		fish_at = base + Vector3(-6.0 * u, 3.0 + 15.0 * u - 3.1 * u * u, 3.0 * u)
		fish_way = Vector2.from_angle(-1.2 + u * 5.5)
		paint.set_shader_parameter("heat", maxf(0.0, 0.5 - 0.3 * u))
		cam.look_at(lair.to_global(fish_at))
	_cut(_look(peak + Vector3(-15, 1.0, 20), peak + Vector3(0, 6, 0)), 52.0)
	_noise("sifflet_chute", -4.0, 0.6)
	await _wait(2.6)
	await _receive(home, away, side)
	blast.queue_free()
	rock.set_shader_parameter("throb", Vector2.ZERO)
	await Transition.play(func(): _back_to_village(home + Vector3.UP * 0.1, home - away * 5.0))
	world.hud.toast("L'entrée du volcan est bouchée pour de bon.")


## Un rocher qui rebondit le long du sentier, à leurs trousses.
func _tumble_down(late: float, big: float) -> void:
	var path := Curve3D.new()
	var aside := randf_range(-1.5, 1.5)
	path.add_point(door.to_global(Vector3(aside, 5.0, -1.5)))
	for i in 3:
		var p: Vector3 = Volcano.ASCENT[-1 - i]
		path.add_point(_ground(p.x + aside, p.z + 0.5 * aside))
	path.add_point(_ground(Volcano.ASCENT[-3].x - 6.0 + aside, Volcano.ASCENT[-3].z - 1.0) + Vector3.DOWN * 2.0)
	var stone := lair._rock(self, randi() % 7, path.get_point_position(0), Vector3.ONE * big, door.rocks[randi() % 3])
	stone.hide()
	var far := path.get_baked_length()
	var bounce := [0]
	var roll := stone.create_tween()
	roll.tween_interval(late)
	roll.tween_callback(stone.show)
	roll.tween_method(func(s: float):
		stone.position = path.sample_baked(s) + Vector3.UP * (0.4 * big + 1.1 * absf(sin(s * 0.9)))
		stone.rotation = Vector3(s, s * 0.6, 0.0)
		if int(s * 0.9 / PI) != bounce[0]:
			bounce[0] = int(s * 0.9 / PI)
			dust = Color(0.55, 0.48, 0.46, 0.85)
			_dust(self, stone.position, 4, 0.9 * big, 0.8)
			Music.sfx("stone", stone), 0.0, far, far / randf_range(7.5, 9.5))
	roll.tween_callback(stone.queue_free)


## 11. Il retombe droit dans leurs bras.
func _receive(middle: Vector3, ahead: Vector3, side: Vector3) -> void:
	tremor = 0.02
	_mood("wide", "o")
	var hold: Array[Node3D] = []
	for one in _cast_:
		var arms := preload("res://scripts/player.gd").ArmsOut.new()
		arms.skyward = true
		arms.wanted = 1.0
		one.who.find_children("*", "Skeleton3D", true, false)[0].add_child(arms)
		one.who.rotation.y = atan2(-ahead.x, -ahead.z)
		one.alive.stare = null
		one.alive.tilt = Vector3(0.4, 0, 0)
		hold.append(one.who)
	_cut(_look(middle + ahead * 6.6 + side * 1.0 + Vector3.UP * 1.3, middle + Vector3.UP * 2.2), 48.0)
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
	await Obtained.present(self, cam, middle, [info.name, "Le boss du volcan entre dans ton Fishodex !"], func(root: Node3D):
		var body := FishSprite.make(DEAD, 1.0)
		body.material_override.set_shader_parameter("shine", 0.35)
		root.add_child(body), {}, 1.5)
	# Ce qui brûlait en lui ouvre la porte de glace.
	if not Game.items.has("braise"):
		Game.gain("braise")
		await Obtained.present(self, cam, middle, "objet.braise", Tresors.build("braise"), {}, 1.5)


## Rend la main à cet endroit, face à la montagne, comme si de rien n'était (ou presque).
func _back_to_village(spot: Vector3, toward: Vector3) -> void:
	_inside(false)
	for one in _cast_:
		one.who.queue_free()
	_cast_.clear()
	door.settle()
	world.cave = null
	world.player.show()
	# Face à la montagne : la caméra n'est pas dedans, et l'on voit si la porte est bouchée.
	world.player.arrive(spot, toward)
	world.player.camera.make_current()
	world.player.set_view(Vector3(world.player.PITCH, world.player.pivot.rotation_degrees.y, 0))
	world.hud.show()
	world.travelling = false
	world.player.set_controls_enabled(true)
	Music.resume_game()
	Net.part()
	queue_free()
