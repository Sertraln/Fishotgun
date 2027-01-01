class_name Split
extends CanvasLayer
## L'écran de la coop locale, qui n'a que deux états : tous ensemble dans une seule vue, qui recule quand on s'écarte ;
## ou chacun la sienne, toujours à la même place. Entre les deux, un rondin se pose en travers de l'image, puis chaque
## morceau d'image glisse derrière son lapin ; le même chemin dans l'autre sens quand on se retrouve.
## Seul, ou quand une scène filme, il ne fait rien.

## On se sépare quand deux joueurs sont plus loin que APART, et on se retrouve quand tous tiennent dans CLOSE (mètres).
const APART := 18.0
const CLOSE := 11.0
## Il faut rester groupés un instant pour se retrouver, et ne pas venir de se séparer (secondes).
const SETTLED := 0.6
const REST := 2.5
const TIME := 1.0
## La part du temps où le rondin se pose, avant que les images ne bougent.
const LOG_IN := 0.32
## Au-delà, la caméra n'irait pas d'une vue à l'autre sans traverser une maison : on fond d'une image à l'autre.
const FLIGHT := 30.0
## Épaisseur du rondin, en pixels d'interface, et côté de ses gros pixels.
const THICK := 16.0
const TEXEL := 2.0
## Calques de rendu, un par joueur : son poisson, que lui seul voit, et le fantôme qu'en voient les autres.
const OWN := 1 << 10
const GHOSTS := 1 << 14
const EVERYWHERE := Rect2(0, 0, 1, 1)
## La place de chacun à l'écran, à 1, 2, 3 et 4.
const LAYOUTS := [
	[EVERYWHERE],
	[Rect2(0, 0, 1, 0.5), Rect2(0, 0.5, 1, 0.5)],
	[Rect2(0, 0, 1, 0.5), Rect2(0, 0.5, 0.5, 0.5), Rect2(0.5, 0.5, 0.5, 0.5)],
	[Rect2(0, 0, 0.5, 0.5), Rect2(0.5, 0, 0.5, 0.5), Rect2(0, 0.5, 0.5, 0.5), Rect2(0.5, 0.5, 0.5, 0.5)],
]
## La vue commune vient après celles des joueurs.
const ALL := 4

var world: Node3D
## Vrai quand c'est lui qui dessine le monde, et non la caméra de la fenêtre.
var on := false
## Où l'on va : chacun sa vue. _k y mène, de 0 (ensemble) à 1 (séparés).
var apart := false
var _k := 0.0
var _since := 0.0
var _near := 0.0
var _ports: Array[SubViewport] = []
var _eyes: Array[Camera3D] = []
var _images: Array[TextureRect] = []
var _bark: Control
## Ce que chacun voit par-dessus sa vue (coop_pane.gd).
var panes: Array[CoopPane] = []
## Le regard de chacun à l'image d'avant : dans la vue commune, celui qui tourne la caméra la tourne pour tous.
var _looks := {}
## La souris a été libérée pour choisir qui l'on conduit.
var _choosing := false
## Le recul de la vue commune, qui ne saute jamais.
var _back := -1.0
## Au sortir d'une scène, la vue commune part de celui qui agissait (1), puis revient sur l'équipe (0).
var _solo := 0.0
var _shadows := 2048


func _init(w: Node3D) -> void:
	world = w
	# Sous le filtre DS, qui pixelise ainsi toutes les vues d'un coup.
	layer = -101


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in ALL + 1:
		var port := SubViewport.new()
		port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		port.msaa_3d = get_viewport().msaa_3d
		add_child(port)
		DSScreen.thrift(port)
		var eye := Camera3D.new()
		port.add_child(eye)
		var image := TextureRect.new()
		image.texture = port.get_texture()
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.hide()
		add_child(image)
		_ports.append(port)
		_eyes.append(eye)
		_images.append(image)
	# La vue commune sous les autres.
	move_child(_images[ALL], 0)
	var over := CanvasLayer.new()
	over.layer = 0
	add_child(over)
	_bark = Control.new()
	_bark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bark.draw.connect(_draw_logs)
	over.add_child(_bark)
	get_viewport().size_changed.connect(_measure)


## Essai de la coop à soi seul (console, « coop ») : le clic droit libère la souris, et cliquer sur un lapin, ou dans
## sa vue, le prend en main.
func _input(event: InputEvent) -> void:
	if not Party.pads.any(func(pad): return pad >= Party.MOCK) or world.preview or not (event is InputEventMouseButton and event.pressed):
		return
	var loose := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	if event.button_index == MOUSE_BUTTON_RIGHT and not loose:
		_choosing = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and _choosing):
		var best: Node3D = world.players[0]
		var cam := eye_of(best)
		var far := func(one: Node3D) -> float: return (cam.unproject_position(one.global_position + Vector3.UP) * _bark.size / Vector2(_ports[ALL].size)).distance_to(event.position)
		for one: Node3D in world.players:
			if frame_of(one).has_point(event.position) if parted() else far.call(one) < far.call(best):
				best = one
		Party.pilot(best.seat)
		if _choosing:
			_choosing = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		world.hud.toast("Clavier et souris : P%d" % (Party.piloted + 1), best.seat)
	else:
		return
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	_shade(2048)
	CurveFollow.eyes = []
	get_viewport().disable_3d = false


## Les images se séparent : chacun regarde la sienne.
func parted() -> bool:
	return on and _k > LOG_IN


## La place de ce joueur à l'écran, en pixels d'interface ; tout l'écran quand on est ensemble.
func frame_of(who: Node3D) -> Rect2:
	var frame: Rect2 = LAYOUTS[world.players.size() - 1][who.seat] if parted() else EVERYWHERE
	return Rect2(frame.position * _bark.size, frame.size * _bark.size)


## La caméra qui montre ce joueur, ou celle de la fenêtre.
func eye_of(who: Node3D) -> Camera3D:
	return get_viewport().get_camera_3d() if not on else _eyes[who.seat if parted() else ALL]


## Vrai si ces deux-là sont dans la même image.
func together(_a: Node3D, _b: Node3D) -> bool:
	return not parted()


func _process(delta: float) -> void:
	_run(delta)
	_show_hunts()


func _run(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var ours: bool = Party.several() and world.players.any(func(one): return one.camera == eye)
	if ours != on:
		_turn(ours)
	if not on:
		return
	_since += delta
	_decide(delta)
	_k = move_toward(_k, float(apart), delta / (TIME if Game.motion else 0.05))
	if not world.hushed and _k == 0.0:
		_solo = move_toward(_solo, 0.0, delta * 2.0)
	_share_looks()
	_film(delta)
	_bark.queue_redraw()


## Pendant une scène, l'écran reste comme il est.
func _decide(delta: float) -> void:
	if world.hushed:
		return
	var far := 0.0
	var busy := false
	for one: Node3D in world.players:
		busy = busy or one.occupied()
		for other: Node3D in world.players:
			far = maxf(far, one.global_position.distance_to(other.global_position))
	_near = _near + delta if far < CLOSE and not busy else 0.0
	# À peine retrouvés, on ne se quitte pas pour deux pas de trop.
	# Sous terre, une paroi entre deux lapins : aucune vue ne les montrerait tous les deux.
	var walled: bool = world.player.walled and _hidden()
	if walled:
		_near = 0.0
	if not apart and (busy or walled or far > (APART if _since > REST else APART * 1.4)) or apart and _near > SETTLED and _since > REST:
		apart = not apart
		_since = 0.0
		_near = 0.0


func _hidden() -> bool:
	var space := world.get_world_3d().direct_space_state
	var first: Vector3 = world.player.pivot.global_position
	return world.players.any(func(one): return one != world.player and not space.intersect_ray(PhysicsRayQueryParameters3D.create(first, one.pivot.global_position, one.arm.collision_mask, world.players.map(func(two): return two.get_rid()))).is_empty())


## Chaque pêche dessine dans la vue de son joueur ; elle attend quand une scène prend tout l'écran.
func _show_hunts() -> void:
	for who in world.hunts:
		world.hunts[who].settle(frame_of(who) if on and _k == 1.0 and not world.hushed else Rect2(), not on or world.hushed)


## Quelqu'un arrive ou s'en va : on repart de la bonne découpe, tout de suite et sans image vide.
func reset() -> void:
	if on:
		_turn(false)
		_run(0.0)


func _turn(to: bool) -> void:
	on = to
	get_viewport().disable_3d = on
	_shade(2048)
	_back = -1.0
	_since = REST
	_near = 0.0
	_looks.clear()
	_solo = float(on and world.hushed)
	apart = false
	if on:
		_decide(0.0)
	_k = float(apart)
	for one in world.players:
		one.room = 1.0
	CurveFollow.eyes = []
	_measure()
	for i in ALL + 1:
		_images[i].hide()
		_ports[i].render_target_update_mode = SubViewport.UPDATE_DISABLED
	while panes.size() < Party.MOST:
		panes.append(CoopPane.new(self, panes.size()))
		world.hud.add_child(panes[-1])
		world.hud.move_child(panes[-1], 0)
	if not on:
		for pane in panes:
			pane.hide()
	world.hud.share_screen()
	_bark.visible = on


## Chaque vue garde sa taille d'un bout à l'autre : rien n'est refait pendant qu'on se sépare.
func _measure() -> void:
	for i in ALL + 1 if on else 0:
		if i == ALL or i < world.players.size():
			var pixels := _pixels(EVERYWHERE if i == ALL else LAYOUTS[world.players.size() - 1][i])
			_ports[i].size = Vector2i(pixels.size)
			var ratio := get_viewport().get_screen_transform().get_scale()
			_images[i].position = pixels.position / ratio
			_images[i].size = pixels.size / ratio


func _share_looks() -> void:
	if _k > 0.0:
		_looks.clear()
		return
	var all: Array = world.players
	var lead: Vector3 = _looks.get(all[0], all[0].pivot.rotation)
	var turn := Vector3.ZERO
	for one in all:
		var was: Vector3 = _looks.get(one, one.pivot.rotation)
		var by := Vector3(one.pivot.rotation.x - was.x, angle_difference(was.y, one.pivot.rotation.y), 0)
		if by.length() > turn.length():
			turn = by
	lead += turn
	lead.x = clampf(lead.x, deg_to_rad(all[0].min_pitch), deg_to_rad(all[0].max_pitch))
	for one in all:
		one.pivot.rotation = lead
		_looks[one] = lead


## Une bande très large déformerait les bords : on y regarde d'un angle plus serré.
static func lens(fov: float, wide: float, most := 1.12) -> float:
	return minf(tan(deg_to_rad(fov) / 2.0), most / wide)


## Sa vue à lui : [place, tangente du demi-angle vertical].
func _own_shot(one: CharacterBody3D, delta: float) -> Array:
	var wide := _pixels(LAYOUTS[world.players.size() - 1][one.seat]).size.aspect()
	if one.fishing:
		var hunt: BaitHunt = world.hunts[one]
		return [hunt.eye.get_camera_transform(), hunt.lens(wide)]
	if one.riding:
		return [one.riding.cam.global_transform, lens(one.riding.cam.fov, wide)]
	one.room = lerpf(one.room, clampf(wide / 2.6, 1.0, 1.35), 1.0 - exp(-7.0 * delta))
	return [one.camera.global_transform, lens(one.camera.fov, wide)]


## La vue commune : le milieu de l'équipe, d'assez loin pour tenir tout le monde.
func _shared_shot(delta: float) -> Array:
	var all: Array = world.players
	var lead: CharacterBody3D = all[0]
	var middle := Vector3.ZERO
	for one in all:
		middle += one.pivot.global_position / all.size()
	var spread := 0.0
	var zoom := 0.0
	for one in all:
		spread = maxf(spread, middle.distance_to(one.pivot.global_position))
		zoom = maxf(zoom, one._zoom)
	var basis: Basis = lead.pivot.global_basis
	var goal := zoom + minf(spread, APART) * 1.15
	var ray := PhysicsRayQueryParameters3D.create(middle, middle + basis.z * goal, lead.arm.collision_mask, all.map(func(one): return one.get_rid()))
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		goal = maxf(0.5 if lead.walled else 3.0, middle.distance_to(hit.position) - 0.3)
	_back = goal if _back < 0.0 else lerpf(_back, goal, 1.0 - exp(-7.0 * delta))
	var at: Vector3 = middle + basis.z * _back
	at.y = maxf(at.y, lead.water_level + lead.water_clearance)
	var place := Transform3D(basis, at)
	if _solo > 0.0:
		place = place.interpolate_with(world.player.camera.global_transform, smoothstep(0.0, 1.0, _solo))
	return [place, lens(lead.camera.fov, _pixels(EVERYWHERE).size.aspect())]


func _film(delta: float) -> void:
	# Le rondin d'abord, puis les images s'écartent.
	var e := smoothstep(LOG_IN, 1.0, _k)
	var shared := _shared_shot(delta) if _k < 1.0 else []
	var under := not parted()
	var count: int = world.players.size()
	var seen: Array[Camera3D] = []
	# Chaque vue refait ses ombres : plus petite, elle se contente d'une image plus petite.
	_shade(2048 if under or count < 3 else 1024)
	for i in Party.MOST:
		var used := i < count and parted()
		_images[i].visible = used
		_ports[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS if used else SubViewport.UPDATE_DISABLED
		_images[i].modulate.a = 1.0
		if not used:
			continue
		var own := _own_shot(world.players[i], delta)
		var frame: Rect2 = LAYOUTS[count - 1][i]
		var shift := Vector2.ZERO
		if shared and (own[0] as Transform3D).origin.distance_to(shared[0].origin) > FLIGHT:
			_images[i].modulate.a = e
			under = true
		elif shared:
			# Il ne montre d'abord que son morceau de l'image commune : la coupure ne fait rien sauter.
			var off := frame.get_center() - Vector2(0.5, 0.5)
			shift = Vector2(off.x * _pixels(EVERYWHERE).size.aspect(), -off.y) * 2.0 * shared[1] * (1.0 - e)
			own = [(shared[0] as Transform3D).interpolate_with(own[0], e), lerpf(shared[1] * frame.size.y, own[1], e)]
		_aim(i, own, shift)
		seen.append(_eyes[i])
	_images[ALL].visible = under
	_ports[ALL].render_target_update_mode = SubViewport.UPDATE_ALWAYS if under else SubViewport.UPDATE_DISABLED
	if under:
		_aim(ALL, shared, Vector2.ZERO)
		seen.append(_eyes[ALL])
	CurveFollow.eyes = seen
	for i in panes.size():
		panes[i].visible = i < count
		if i < count:
			panes[i].cover(world.players[i], _k)
	world.hud.part_ways(_k)


func _shade(side: int) -> void:
	if side != _shadows:
		_shadows = side
		RenderingServer.directional_shadow_atlas_set_size(side, true)


func _aim(i: int, shot: Array, shift: Vector2) -> void:
	var near: float = world.player.camera.near
	_eyes[i].global_transform = shot[0]
	var hidden := 0
	for seat in Party.MOST:
		hidden |= (GHOSTS if i == seat else OWN) << seat
	_eyes[i].cull_mask = 0xFFFFF & ~hidden
	_eyes[i].set_frustum(2.0 * near * shot[1], shift * near, near, world.player.camera.far)


## Une part de l'écran, en vrais pixels entiers.
func _pixels(frame: Rect2) -> Rect2:
	var all := Vector2(get_viewport().size)
	var from := (frame.position * all).round()
	return Rect2(from, (frame.end * all).round() - from)


# --- Le rondin -------------------------------------------------------------------------------

## Tous poussent depuis le milieu de l'écran, et une corde les tient là où ils se croisent.
func _draw_logs() -> void:
	var grown := smoothstep(0.0, LOG_IN, _k)
	var count: int = world.players.size()
	var half := _bark.size / 2.0
	if count > 2:
		var tall := half.y if count == 4 else half.y / 2.0
		_draw_log(Vector2(half.x, half.y if count == 4 else half.y * 1.5), Vector2(0, tall), grown)
	_draw_log(half, Vector2(half.x, 0), grown)
	if count > 2:
		_draw_knot(half, grown)


## Un rondin en gros pixels, aux couleurs du cadre de la carte. Il pousse depuis son milieu ; ses bouts sont sciés.
func _draw_log(middle: Vector2, half: Vector2, grown: float) -> void:
	if grown <= 0.0:
		return
	var upright := half.x == 0.0
	var long := snappedf((half.y if upright else half.x) * grown, TEXEL)
	# On le dessine couché, puis on tourne la toile.
	_bark.draw_set_transform(middle.snapped(Vector2.ONE * TEXEL), PI / 2.0 if upright else 0.0)
	var top := -THICK / 2.0
	_bark.draw_rect(Rect2(-long, top, 2.0 * long, THICK), Color("321a16"))
	_bark.draw_rect(Rect2(-long, top + 2, 2.0 * long, THICK - 4), Color("a5694c"))
	_bark.draw_rect(Rect2(-long, top + 2, 2.0 * long, 2), Color("d09a6c"))
	_bark.draw_rect(Rect2(-long, top + 10, 2.0 * long, 4), Color("7f4a37"))
	# L'écorce : des stries et des nœuds semés sans ordre, toujours les mêmes.
	var dice := RandomNumberGenerator.new()
	dice.seed = 7 if upright else 3
	var x := -1000.0
	while x < 1000.0:
		x += snappedf(dice.randf_range(16.0, 58.0), TEXEL)
		var wide := snappedf(dice.randf_range(6.0, 26.0), TEXEL)
		var y := top + 6.0 + TEXEL * dice.randi_range(0, 2)
		var knot := dice.randf() < 0.16
		if absf(x) + wide > long - 8.0:
			continue
		_bark.draw_rect(Rect2(x, y, wide, 2), Color("93593f"))
		if knot:
			_bark.draw_rect(Rect2(x, top + 4, 10, 6), Color("6a3b2b"))
			_bark.draw_rect(Rect2(x + 2, top + 4, 6, 4), Color("d09a6c"))
			_bark.draw_rect(Rect2(x + 4, top + 6, 2, 2), Color("6a3b2b"))
	if grown < 1.0:
		for s: float in [-1.0, 1.0]:
			var end := s * long - (6.0 if s > 0.0 else 0.0)
			_bark.draw_rect(Rect2(end, top, 6, THICK), Color("321a16"))
			_bark.draw_rect(Rect2(end + 2, top + 2, 2 if s > 0.0 else 4, THICK - 4), Color("ecc48f"))
	_bark.draw_set_transform(Vector2.ZERO)


## Là où deux rondins se croisent, une corde les tient.
func _draw_knot(at: Vector2, grown: float) -> void:
	var side := snappedf(26.0 * grown, 2.0 * TEXEL)
	if side < 8.0:
		return
	var from := at.snapped(Vector2.ONE * TEXEL) - Vector2.ONE * side / 2.0
	_bark.draw_rect(Rect2(from + Vector2(2, 0), Vector2(side - 4, side)), Color("321a16"))
	_bark.draw_rect(Rect2(from + Vector2(0, 2), Vector2(side, side - 4)), Color("321a16"))
	_bark.draw_rect(Rect2(from + Vector2(2, 2), Vector2(side - 4, side - 4)), Color("e9d2a0"))
	var y := 6.0
	while y < side - 4.0:
		_bark.draw_rect(Rect2(from + Vector2(2, y), Vector2(side - 4, 2)), Color("b08f5c"))
		y += 6.0
