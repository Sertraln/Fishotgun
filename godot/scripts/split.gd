class_name Split
extends CanvasLayer
## L'écran de la coop locale. Ceux qui sont proches partagent une vue, qui recule quand ils s'écartent ; trop loin,
## un rondin se pose en travers de l'image et chacun repart avec sa moitié. Quand ils se retrouvent, il se retire.
## Seul, ou quand une scène filme, il ne fait rien.

## Une vue tient jusqu'à cette distance entre deux joueurs ; séparés, ils doivent se rapprocher davantage (mètres).
const APART := 18.0
const CLOSE := 12.0
const TIME := 0.85
## La part du temps où le rondin se pose, avant que les images ne bougent.
const LOG_IN := 0.38
## Épaisseur du rondin, en pixels d'interface, et côté de ses gros pixels.
const THICK := 16.0
const TEXEL := 2.0
## Calques de rendu, un par joueur : son poisson, que lui seul voit, et le fantôme qu'en voient les autres.
const OWN := 1 << 10
const GHOSTS := 1 << 14
const EVERYWHERE := Rect2(0, 0, 1, 1)
## Ce que chaque vue occupe de l'écran, pour 1, 2, 3 et 4 vues.
const LAYOUTS := [
	[EVERYWHERE],
	[Rect2(0, 0, 1, 0.5), Rect2(0, 0.5, 1, 0.5)],
	[Rect2(0, 0, 1, 0.5), Rect2(0, 0.5, 0.5, 0.5), Rect2(0.5, 0.5, 0.5, 0.5)],
	[Rect2(0, 0, 0.5, 0.5), Rect2(0.5, 0, 0.5, 0.5), Rect2(0, 0.5, 0.5, 0.5), Rect2(0.5, 0.5, 0.5, 0.5)],
]

var world: Node3D
## Vrai quand c'est lui qui dessine le monde, et non la caméra de la fenêtre.
var on := false
## Qui partage chaque vue, et ce que ces vues formaient avant de se couper (ou formeront en se rejoignant).
var teams: Array = []
var _whole: Array = []
## 1 : on se sépare ; -1 : on se rejoint ; 0 : rien ne bouge. _k va de 0 (ensemble) à 1 (séparés).
var _way := 0
var _k := 1.0
var _ports: Array[SubViewport] = []
var _eyes: Array[Camera3D] = []
var _images: Array[TextureRect] = []
var _bark: Control
## Où en est chaque vue à cette image, et si elle glisse depuis le bord de l'écran.
var _frames: Array[Rect2] = []
var _slides: Array[bool] = []
## Ce que chacun voit par-dessus sa vue (coop_pane.gd).
var panes: Array[CoopPane] = []
## Le regard de chacun à l'image d'avant : dans une vue partagée, celui qui tourne la caméra la tourne pour tous.
var _looks := {}
## La souris a été libérée pour choisir qui l'on conduit.
var _choosing := false
## Le recul de la vue partagée, qui ne saute jamais.
var _back := {}


func _init(w: Node3D) -> void:
	world = w
	# Sous le filtre DS, qui pixelise ainsi toutes les vues d'un coup.
	layer = -101


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in Party.MOST:
		var port := SubViewport.new()
		port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		port.msaa_3d = get_viewport().msaa_3d
		add_child(port)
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
	var over := CanvasLayer.new()
	over.layer = 0
	add_child(over)
	_bark = Control.new()
	_bark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bark.draw.connect(_draw_logs)
	over.add_child(_bark)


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
		var pane := maxi(0, _frames.find_custom(func(frame): return Rect2(frame.position * _bark.size, frame.size * _bark.size).has_point(event.position))) if on else -1
		var crowd: Array = teams[pane] if on else world.players
		var cam := _eyes[pane] if on else get_viewport().get_camera_3d()
		var corner := _frames[pane].position * _bark.size if on else Vector2.ZERO
		var shown := (_frames[pane].size * _bark.size / Vector2(_ports[pane].size)) if on else Vector2.ONE
		var far := func(one: Node3D) -> float: return (corner + cam.unproject_position(one.global_position + Vector3.UP) * shown).distance_to(event.position)
		var best: Node3D = crowd[0]
		for one: Node3D in crowd:
			if far.call(one) < far.call(best):
				best = one
		Party.pilot(best.seat)
		if _choosing:
			_choosing = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		world.hud.toast("Clavier et souris : P%d" % (Party.piloted + 1))
	else:
		return
	get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	CurveFollow.eyes = []
	get_viewport().disable_3d = false


## La caméra qui montre ce joueur, ou celle de la fenêtre.
func eye_of(who: Node3D) -> Camera3D:
	for i in teams.size() if on else 0:
		if who in teams[i]:
			return _eyes[i]
	return get_viewport().get_camera_3d()


## Vrai si ces deux-là sont dans la même image.
func together(a: Node3D, b: Node3D) -> bool:
	return teams.any(func(team): return a in team and b in team)


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	var ours: bool = Party.several() and world.players.any(func(one): return one.camera == eye)
	if ours != on:
		_turn(ours)
	if not on:
		_show_hunts()
		return
	var wish := _teams()
	if _way == 0 and wish != teams:
		var parts := _parts(teams, wish)
		if parts == teams:
			_whole = wish
			_way = -1
			_k = 1.0
		else:
			_whole = teams
			teams = parts
			_way = 1
			_k = 0.0
	elif _way > 0 and wish == _whole or _way < 0 and wish == teams:
		# On change d'avis en route : on repart dans l'autre sens.
		_way = -_way
	if _way != 0:
		_k = move_toward(_k, float(_way > 0), delta / (TIME if Game.motion else 0.05))
		if _way > 0 and _k >= 1.0:
			_way = 0
		elif _way < 0 and _k <= 0.0:
			_way = 0
			teams = _whole
			_looks.clear()
	_share_looks()
	_film(delta)
	_show_hunts()
	_bark.queue_redraw()


## Chaque pêche dessine dans la vue de son joueur ; elle attend quand une scène prend tout l'écran.
func _show_hunts() -> void:
	for who in world.hunts:
		var i := teams.find_custom(func(team): return who in team)
		var frame := Rect2()
		if on and not world.hushed and i >= 0 and teams[i].size() == 1:
			# Pas pendant qu'il quitte une vue partagée : l'image n'est pas encore la sienne.
			if _way == 0 or _whole.any(func(team): return team == teams[i]):
				frame = Rect2(_frames[i].position * _bark.size, _frames[i].size * _bark.size)
		world.hunts[who].settle(frame, not on or world.hushed)


## L'équipe a changé : on repart de la bonne découpe, sans transition.
func reset() -> void:
	if on:
		_turn(true)


func _turn(to: bool) -> void:
	on = to
	get_viewport().disable_3d = on
	_way = 0
	teams = []
	_back.clear()
	_looks.clear()
	if on:
		teams = _teams()
	for i in Party.MOST:
		_images[i].hide()
		_ports[i].render_target_update_mode = SubViewport.UPDATE_DISABLED
	for pane in panes:
		pane.hide()
	for one in world.players:
		one.room = 1.0
	CurveFollow.eyes = []
	world.hud.share_screen(on)
	_bark.visible = on


## Qui peut partager une vue : chacun rejoint la première dont il est proche de tous.
func _teams() -> Array:
	var all: Array = world.players
	# Quelqu'un agit, tout le monde attend : on ne regarde plus que lui.
	if world.hushed:
		return [all.duplicate()]
	var made := []
	for one: Node3D in all:
		var found := false
		for team: Array in made:
			if not one.fishing and team.all(func(other): return not other.fishing and one.global_position.distance_to(other.global_position) < (APART if together(one, other) or _joining(one, other) else CLOSE)):
				team.append(one)
				found = true
				break
		if not found:
			made.append([one])
	return made


func _joining(a: Node3D, b: Node3D) -> bool:
	return _way != 0 and _whole.any(func(team): return a in team and b in team)


## Le plus petit découpage commun aux deux, dans l'ordre des joueurs.
func _parts(a: Array, b: Array) -> Array:
	var made := []
	for one in world.players:
		var home := func(all: Array): return all.find_custom(func(team): return one in team)
		var key := Vector2i(home.call(a), home.call(b))
		var known := made.find_custom(func(part): return part[0] == key)
		if known < 0:
			made.append([key, [one]])
		else:
			made[known][1].append(one)
	return made.map(func(part): return part[1])


func _share_looks() -> void:
	for team: Array in teams:
		if team.size() < 2 or _way != 0:
			continue
		var lead: Vector3 = _looks.get(team[0], team[0].pivot.rotation)
		var turn := Vector3.ZERO
		for one in team:
			var was: Vector3 = _looks.get(one, one.pivot.rotation)
			var by := Vector3(one.pivot.rotation.x - was.x, angle_difference(was.y, one.pivot.rotation.y), 0)
			if by.length() > turn.length():
				turn = by
		lead += turn
		lead.x = clampf(lead.x, deg_to_rad(team[0].min_pitch), deg_to_rad(team[0].max_pitch))
		for one in team:
			one.pivot.rotation = lead
			_looks[one] = lead


## Une bande très large déformerait les bords : on y regarde d'un angle plus serré.
static func lens(fov: float, wide: float, most := 1.12) -> float:
	return minf(tan(deg_to_rad(fov) / 2.0), most / wide)


## D'où cette équipe est filmée : [place, tangente du demi-angle vertical].
func _shot(team: Array, frame: Rect2, delta: float) -> Array:
	var lead: CharacterBody3D = world.player if world.hushed and team.size() == world.players.size() else team[0]
	var wide := _pixels(frame).size.aspect()
	if team.size() == 1 and lead.fishing:
		var hunt: BaitHunt = world.hunts[lead]
		return [hunt.eye.get_camera_transform(), hunt.lens(wide)]
	if team.size() == 1:
		lead.room = lerpf(lead.room, clampf(wide / 2.6, 1.0, 1.35), 1.0 - exp(-7.0 * delta))
	if team.size() == 1 or world.hushed:
		return [lead.camera.global_transform, lens(lead.camera.fov, wide)]
	var middle := Vector3.ZERO
	for one in team:
		middle += one.pivot.global_position / team.size()
	var spread := 0.0
	var zoom := 0.0
	for one in team:
		spread = maxf(spread, middle.distance_to(one.pivot.global_position))
		zoom = maxf(zoom, one._zoom)
	var basis: Basis = lead.pivot.global_basis
	var goal := zoom + spread * 1.15
	var ray := PhysicsRayQueryParameters3D.create(middle, middle + basis.z * goal, lead.arm.collision_mask, world.players.map(func(one): return one.get_rid()))
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		goal = maxf(3.0, middle.distance_to(hit.position) - 0.3)
	_back[team[0]] = lerpf(_back.get(team[0], goal), goal, 1.0 - exp(-7.0 * delta))
	var at: Vector3 = middle + basis.z * _back[team[0]]
	at.y = maxf(at.y, lead.water_level + lead.water_clearance)
	return [Transform3D(basis, at), lens(lead.camera.fov, wide)]


func _film(delta: float) -> void:
	CurveFollow.eyes = _eyes.slice(0, teams.size())
	var near: float = world.player.camera.near
	var far: float = world.player.camera.far
	# Le rondin d'abord, puis les images s'écartent.
	var e := smoothstep(LOG_IN, 1.0, _k) if _way else 1.0
	_frames.clear()
	_slides.clear()
	for i in Party.MOST:
		var used := i < teams.size()
		_images[i].visible = used
		_ports[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS if used else SubViewport.UPDATE_DISABLED
		if not used:
			continue
		var frame: Rect2 = LAYOUTS[teams.size() - 1][i]
		var own := _shot(teams[i], frame, delta)
		var place: Transform3D = own[0]
		var half: float = own[1]
		var shift := Vector2.ZERO
		_slides.append(false)
		if _way:
			var home := _whole.find_custom(func(team): return teams[i][0] in team)
			var before: Rect2 = LAYOUTS[_whole.size() - 1][home]
			var shared := _shot(_whole[home], before, delta)
			var from: float = shared[1]
			if before.encloses(frame):
				# Il ne montre d'abord que son morceau de l'image commune : la coupure ne fait rien sauter.
				var off := (frame.get_center() - before.get_center()) / before.size
				shift = Vector2(off.x * _pixels(before).size.aspect(), -off.y) * 2.0 * from * (1.0 - e)
				from *= frame.size.y / before.size.y
			elif before.intersects(frame):
				# La même équipe, qui cède ou reprend un bout de sa bande.
				frame = Rect2(before.position.lerp(frame.position, e), before.size.lerp(frame.size, e))
			else:
				# Une nouvelle place : sa vue entre par le bord et pousse celle qui tenait toute la bande.
				var host := _whole.find_custom(func(team): return (LAYOUTS[_whole.size() - 1][_whole.find(team)] as Rect2).encloses(frame))
				var there := teams.find(_whole[host])
				if there >= 0 and (LAYOUTS[_whole.size() - 1][host] as Rect2).intersects(LAYOUTS[teams.size() - 1][there]):
					_slides[i] = true
					if frame.position.x > 0.0:
						frame.position.x += frame.size.x * (1.0 - e)
					frame.size.x *= e
			half = lerpf(from, half, e)
			place = (shared[0] as Transform3D).interpolate_with(place, e)
		_frames.append(frame)
		_images[i].visible = frame.size.x > 0.004
		if not _images[i].visible:
			continue
		_eyes[i].global_transform = place
		var hidden := 0
		for seat in Party.MOST:
			hidden |= (GHOSTS if teams[i].size() == 1 and teams[i][0].seat == seat else OWN) << seat
		_eyes[i].cull_mask = 0xFFFFF & ~hidden
		_eyes[i].set_frustum(2.0 * near * half, shift * near, near, far)
		var pixels := _pixels(frame)
		if _ports[i].size != Vector2i(pixels.size):
			_ports[i].size = Vector2i(pixels.size)
		var ratio := get_viewport().get_screen_transform().get_scale()
		_images[i].position = pixels.position / ratio
		_images[i].size = pixels.size / ratio
	for i in Party.MOST:
		while panes.size() <= i:
			panes.append(CoopPane.new(self))
			world.hud.add_child(panes[-1])
			world.hud.move_child(panes[-1], 0)
		if i < teams.size() and _way == 0:
			panes[i].cover(i, teams[i], LAYOUTS[teams.size() - 1][i])
		else:
			panes[i].hide()
	var foot := func(i: int) -> bool: return LAYOUTS[teams.size() - 1][i].end.y > 0.99 and teams[i].size() == 1 and teams[i][0].fishing
	world.hud.step_aside(teams[0].size() == 1 and teams[0][0].fishing, teams.size() > 1 and range(teams.size()).any(foot))


## Une part de l'écran, en vrais pixels entiers.
func _pixels(frame: Rect2) -> Rect2:
	var all := Vector2(get_viewport().size)
	var from := (frame.position * all).round()
	return Rect2(from, (frame.end * all).round() - from)


# --- Le rondin -------------------------------------------------------------------------------

func _draw_logs() -> void:
	if teams.is_empty():
		return
	var before := _whole.size() if _way else teams.size()
	var grown := smoothstep(0.0, LOG_IN, _k) if _way else 1.0
	# Debout, un par rangée partagée ; puis celui du milieu, couché, et la corde là où ils se croisent.
	var knot := 0.0
	for i in _frames.size() - 1:
		var left := _frames[i]
		if absf(left.position.y - _frames[i + 1].position.y) > 0.01:
			continue
		var slid := _slides[i] or _slides[i + 1]
		var there := slid or before == 4 or (before == 3 and left.position.y > 0.1)
		knot = maxf(knot, 1.0 if there and not slid else grown)
		_draw_log(Vector2(left.end.x, left.get_center().y) * _bark.size, Vector2(0, left.size.y / 2.0) * _bark.size, 1.0 if there else grown)
	if teams.size() > 1:
		_draw_log(_bark.size / 2.0, Vector2(_bark.size.x / 2.0, 0), 1.0 if before > 1 else grown)
	if knot > 0.0 and not true in _slides:
		_draw_knot(_bark.size / 2.0, knot)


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
