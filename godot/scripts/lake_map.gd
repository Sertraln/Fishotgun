extends Control
## Carte orientée au nord. L'atlas couvre 681 m, centrés sur l'origine du monde.
const ATLAS := preload("res://assets/ui/atlas.png")
## Les alentours, plus grossiers : la mer.
const BEYOND := preload("res://assets/ui/atlas_far.png")
const BEYOND_SPAN := 1200.0
## Ce que la carte sait dessiner, en gros pixels. Chaque lettre est une couleur de TONES.
const TONES := {"k": "2b1a14", "r": "d8483f", "w": "fff4d8", "g": "7fb94e", "d": "4f8a3c", "b": "8a5530", "y": "ffc66a", "o": "f08a35", "s": "6fc3d6"}
const ICONS := {
	"casino": [
		".kkkkkkk.",
		"kwwwwwwrk",
		"kwkwwkwrk",
		"kwwwwwwrk",
		"kwwwkwwrk",
		"kwwwwwwrk",
		"kwkwwkwrk",
		"krrrrrrrk",
		".kkkkkkk."],
	"terrier": [
		"....kkk....",
		"..kkgggkk..",
		".kgggggggk.",
		"kggkkkkkggk",
		"kgkbbbbbkgk",
		"kgkbbbbbkgk",
		"kdkbbbybkdk",
		"kdkbbbbbkdk",
		"kkkkkkkkkkk"],
	# Un cabas de courses, pas une maison : c'est là qu'on achète.
	"boutique": [
		"...kkkkk...",
		"..k.....k..",
		"..k.....k..",
		"kkkkkkkkkkk",
		"krrwrrwrrrk",
		"kyyyyyyyyyk",
		"kyyyyyyyyyk",
		"kyykyyykyyk",
		"kyyykkkyyyk",
		"kyyyyyyyyyk",
		"kkkkkkkkkkk"],
	# Le FishoBus, de profil : une nageoire et des hublots.
	"bus": [
		".....kk......",
		"....kook.....",
		"kk.kkkkkkkk..",
		"kokoooooooook",
		"kookskskskook",
		"kookskskskook",
		"kokoooooooook",
		"kk.kyyyyyyyk.",
		"...kkkkkkkk..",
		"....kk..kk..."],
	# Là où l'on va : une épingle rouge, dont la pointe touche l'endroit.
	"but": [
		"...kkkkk...",
		".kkrrrrrkk.",
		".krwwrrrrk.",
		"krwrkkkrrrk",
		"krrkwwwkrrk",
		"krrkwwwkrrk",
		"krrkwwwkrrk",
		"krrrkkkrrrk",
		".krrrrrrrk.",
		".kkrrrrrkk.",
		"..kkrrrkk..",
		"...kkrkk...",
		"....krk....",
		".....k....."]}
static var _icons := {}
## Taille d'un gros pixel de la minimap, en pixels d'interface.
const TEXEL := 2.0
## Mètres que montre la grande carte dans sa largeur, au zoom 1.
const VIEW := 341.0
## Un gros pixel couvre 1 m, soit exactement 2 pixels de l'atlas : le terrain ne scintille pas en marchant.
const MINI_SCALE := 1.0
## Le joueur que la carte suit, et les autres : [place, où, vers où].
var seat := 0
var pals: Array[Array] = []
var player_pos := Vector2.ZERO
var facing := Vector2.UP
var pin: Node3D
var mini := false
var scale_m := 1.0
var center := Vector2.ZERO
## Rotation de la minimap : la direction de la caméra pointe vers le haut.
var spin := 0.0
## Les nuages du volcan, de 1 (couvert) à 0 (dissipés).
var veil := 1.0
## Ceux de la Banquise.
var rime := 1.0
## Ceux de la Ruche, du Désert et de la Mine.
var honey := 1.0
var dune := 1.0
var mole := 1.0
## Ceux de tout le reste : ils partent quand le FishoBus a présenté le pays (map_reveal.gd).
var mist := 1.0
## Les noms encore inconnus, en « ? », et où en est leur éclosion, de 0 à 1 (bloom_names).
var secret: Array[String] = []
var bloom := 0.0
## La région que ses nuages vont quitter sous nos yeux (« veil », « rime » ou « mist ») : ses repères sont déjà dessous.
var parting: StringName = ""
## Taille des noms de lacs, pour une carte qui les présente.
var big := 0
## Ce qu'on peut montrer et désigner : {at, icon, tint, name, note, go}. « go » lance le guidage.
var places: Array[Dictionary] = []
## Le lieu choisi sur la grande carte.
var chosen := ""
signal picked(place: Dictionary)
var land: Control
## Les nuages seuls, par-dessus les repères, le temps qu'ils partent.
var _haze: Control
## Les arrêts sont dessinés par la page du bus, qui en fait des boutons.
var show_stops := true
## Le terrain seul, sans aucun repère.
var bare := false
## Côté d'un gros pixel de cette carte : 1 pour la minimap, déjà dessinée en petit.
var texel := 1.0

## La grande carte d'une page du carnet : la même image que la minimap, dans le même cadre de rondins.
static func framed(sheet: Control) -> Control:
	var chart: Control = load("res://scripts/lake_map.gd").new()
	sheet.add_child(chart)
	Ink.place(chart, 44, 107, 442, 442)
	WorldMap.logs(sheet, Rect2(18, 81, 494, 494))
	return chart

## Minimap de « side » pixels d'interface, posée dans « parent » : une petite image agrandie sans lissage.
static func tiny(parent: Control, x: float, y: float, side: float) -> Control:
	var view := SubViewport.new()
	view.disable_3d = true
	# Refaite seulement quand elle se redessine (_draw) : à quatre joueurs, il y en a quatre.
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var screen := TextureRect.new()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(view)
	parent.add_child(screen)
	screen.texture = view.get_texture()
	var chart: Control = load("res://scripts/lake_map.gd").new()
	chart.mini = true
	view.add_child(chart)
	# Un gros pixel occupe toujours un nombre entier de pixels d'écran, sinon ils sont inégaux.
	# La carte dépasse au besoin d'un rien, sous le cadre.
	var fit := func():
		var ratio := parent.get_viewport().get_screen_transform().get_scale().x
		var texel := maxf(roundf(TEXEL * ratio), 1.0) / ratio
		var cells := ceili(side / texel)
		view.size = Vector2i.ONE * cells
		chart.size = Vector2.ONE * cells
		Ink.place(screen, x, y, cells * texel, cells * texel)
		chart.queue_redraw()
	fit.call()
	parent.get_viewport().size_changed.connect(fit)
	screen.tree_exiting.connect(func(): parent.get_viewport().size_changed.disconnect(fit))
	return chart

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	land = Control.new()
	land.mouse_filter = Control.MOUSE_FILTER_IGNORE
	land.draw.connect(_draw_land)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/atlas.gdshader")
	paint.set_shader_parameter("areas", Trails.AREAS)
	paint.set_shader_parameter("wide", BEYOND_SPAN / Trails.SPAN)
	paint.set_shader_parameter("ring", not mini)
	land.material = paint
	if mini:
		land.show_behind_parent = true
		add_child(land)
	else:
		_pixelate(land)
		if parting:
			_haze = Control.new()
			_haze.material = paint.duplicate()
			_haze.material.set_shader_parameter("only", true)
			_haze.draw.connect(_draw_haze)
			_pixelate(_haze, true)
	_recall()

## Le terrain est dessiné en petit puis agrandi sans lissage, comme celui de la minimap.
func _pixelate(what: Control, over := false) -> void:
	var view := SubViewport.new()
	view.disable_3d = true
	view.transparent_bg = over
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	view.add_child(what)
	var screen := TextureRect.new()
	screen.show_behind_parent = not over
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(view)
	add_child(screen)
	screen.texture = view.get_texture()
	var fit := func():
		var ratio := get_viewport().get_screen_transform().get_scale().x
		texel = maxf(roundf(TEXEL * ratio), 1.0) / ratio
		view.size = Vector2i((size / texel).ceil())
		what.size = view.size
		screen.size = Vector2(view.size) * texel
		queue_redraw()
	fit.call()
	resized.connect(fit)
	get_viewport().size_changed.connect(fit)
	tree_exiting.connect(func(): get_viewport().size_changed.disconnect(fit))

## Une région reste sous ses nuages tant que le FishoBus n'en a pas présenté l'arrêt (map_reveal.gd).
func _recall() -> void:
	for lake: int in FishDB.SHROUDS:
		var region: StringName = FishDB.SHROUDS[lake]
		if Game.discovered.has(lake):
			set(region, 0.0)
		_tint(region, get(region))
	if Game.discovered.has(Quests.POND):
		mist = 0.0
	_tint("mist", mist)

func _tint(what: StringName, value: Variant) -> void:
	for one: Control in [land, _haze]:
		if one:
			one.material.set_shader_parameter(what, value)

## Le vent chasse les nuages d'une région (« veil », « rime » ou « mist »), à partir du lapin. Renvoie quand c'est fini.
func lift(region: StringName) -> void:
	_tint("gust", player_pos)
	var blow := create_tween()
	blow.tween_method(func(t: float):
		set(region, t)
		_tint(region, t)
		queue_redraw(), 0.999, 0.0, 3.4 if Game.motion else 0.01).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await blow.finished
	parting = ""
	places = _places()
	queue_redraw()

## Tous les « ? » s'effacent ensemble, et les vrais noms surgissent à leur place.
func bloom_names() -> void:
	var pop := create_tween()
	pop.tween_callback(Music.sfx.bind("catch")).set_delay(0.18 if Game.motion else 0.0)
	pop.parallel().tween_method(func(t: float):
		bloom = t
		queue_redraw(), 0.0, 1.0, 0.85 if Game.motion else 0.01)
	await pop.finished
	secret.clear()
	queue_redraw()

## Zoom et déplacement de la grande carte : la molette, ou maintenir et glisser. Un clic sans bouger désigne un lieu.
const NEAR := 4.5
const FAR := 0.5
var zoom := 1.0
var focus := Vector2.ZERO
var _drag := 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_by(1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_default_cursor_shape = CURSOR_DRAG if event.pressed else CURSOR_ARROW
		if event.pressed:
			_drag = 0.0
		elif _drag < 6.0:
			pick(event.position)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag += event.relative.length()
		pan(event.relative)
	else:
		return
	accept_event()

## Le point sous la souris ne bouge pas.
func zoom_by(by: float, at := size / 2.0) -> void:
	var under := focus + (at - size / 2.0) / scale_m
	zoom = clampf(zoom * by, FAR, NEAR)
	scale_m = size.x / VIEW * zoom
	focus = under - (at - size / 2.0) / scale_m
	pan(Vector2.ZERO)

func pan(by: Vector2) -> void:
	focus -= by / scale_m
	focus = focus.clamp(Vector2(-240, -210), Vector2(190, 300))
	queue_redraw()

func pick(at: Vector2) -> void:
	var best := {}
	var near := 34.0
	for one in places:
		var far := plot(one.at).distance_to(at)
		if far < near:
			near = far
			best = one
	chosen = best.get("name", "")
	picked.emit(best)
	queue_redraw()

func follow(player: CharacterBody3D, destination: Node3D, outside: Variant = null) -> void:
	player_pos = flat(player.global_position if outside == null else outside)
	facing = flat(-player.pivot.global_basis.z).normalized()
	seat = player.number()
	pals.clear()
	for one in player.get_parent().company() if outside == null else []:
		if one != player:
			pals.append([one.number(), flat(one.global_position), flat(one.heading()).normalized()])
	spin = 0.0
	var cam: Camera3D = player.get_parent().split.eye_of(player)
	if mini and cam:
		var ahead := flat(-cam.global_basis.z)
		if ahead.length() > 0.01:
			spin = Vector2.UP.angle() - ahead.angle()
	pin = destination
	_recall()
	if not mini:
		places = _places()
	queue_redraw()

func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func plot(p: Vector2) -> Vector2:
	return ((p - center) * scale_m).rotated(spin) + size * 0.5

func caption(copy: String, p: Vector2, px: int, color: Color) -> void:
	var font := get_theme_default_font()
	var half := font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2
	var pos := p - Vector2(half, -px * 0.33)
	draw_string_outline(font, pos, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Ink.DARK)
	draw_string(font, pos, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func frame() -> void:
	scale_m = MINI_SCALE if mini else size.x / VIEW * zoom
	# La minimap avance d'un pixel entier à la fois.
	var step := scale_m / texel
	center = ((player_pos if mini else focus) * step).round() / step

func _draw_land() -> void:
	frame()
	var half := size * 0.5 / texel
	var step := scale_m / texel
	land.draw_set_transform_matrix(Transform2D(spin, half) * Transform2D(0.0, -half))
	# La transparence dit au shader quelle carte il colorie ; il la rend opaque.
	land.draw_texture_rect(BEYOND, Rect2((Vector2.ONE * -0.5 * BEYOND_SPAN - center) * step + half, Vector2.ONE * BEYOND_SPAN * step), false, Color(1, 1, 1, 0.5))
	# L'atlas, par-dessus, plus fin.
	land.draw_texture_rect(ATLAS, Rect2((Vector2.ONE * -0.5 * Trails.SPAN - center) * step + half, Vector2.ONE * Trails.SPAN * step), false)

## Les mêmes nuages, sans la carte. L'image des alentours couvre tout : elle suffit.
func _draw_haze() -> void:
	var half := size * 0.5 / texel
	var step := scale_m / texel
	_haze.draw_texture_rect(BEYOND, Rect2((Vector2.ONE * -0.5 * BEYOND_SPAN - center) * step + half, Vector2.ONE * BEYOND_SPAN * step), false, Color(1, 1, 1, 0.5))

func _draw() -> void:
	frame()
	land.queue_redraw()
	if mini:
		(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
	if _haze:
		_haze.queue_redraw()
	if bare:
		return
	if mini:
		for one in _places():
			if one.icon is Texture2D:
				var loc := plot(one.at)
				if Rect2(Vector2.ZERO, size).has_point(loc):
					draw_texture(one.icon, (loc - one.icon.get_size() / 2.0).round())
	else:
		# Les noms des lacs d'abord : les repères passent devant. Trop petite, la carte s'en passe.
		for one in places:
			if one.icon == null and scale_m > 1.0:
				var px := big if big else 13 if scale_m < 2.0 else 15 if scale_m < 3.5 else 19
				if one.name in secret:
					_bloom(one.name, plot(one.at), px)
				else:
					caption(one.name, plot(one.at), px, Ink.GOLD if one.name == chosen else Color("d8f2f7"))
		for one in places:
			if one.icon != null:
				_badge(one)
	for q in Quests.log_book() if mini else []:
		var loc := plot(flat(q.at))
		if q.state != Quests.State.DONE and _clear(flat(q.at)) and Rect2(Vector2.ZERO, size).has_point(loc):
			caption("!" if q.state == Quests.State.OPEN else "?", loc, 22, Ink.GOLD)
	var here := (size / 2.0).floor() if mini else plot(player_pos).clamp(Vector2(20, 24), size - Vector2(20, 20))
	if mini:
		# Les autres d'abord, retenus au bord quand ils sont trop loin : on sait toujours vers où aller.
		for one in pals:
			_stamp_head(one[0], plot(one[1]).clamp(Vector2(7, 14), size - Vector2(7, 8)))
		_stamp_head(seat, here - Vector2(0, texel))
		if is_instance_valid(pin):
			_pin_down(plot(flat(pin.global_position)), texel)
		return
	for one in pals:
		_portrait(one[0], plot(one[1]).clamp(Vector2(20, 24), size - Vector2(20, 20)), one[2])
	_portrait(seat, here, facing)
	if is_instance_valid(pin):
		_lead_to(here, plot(flat(pin.global_position)))

## L'épingle, plantée là où l'on va, et qui sautille. Hors de la carte, elle attend au bord et une flèche dit par où.
func _pin_down(at: Vector2, big_pixel: float) -> void:
	var art := icon("but")
	var tall := art.get_size() * big_pixel
	var room := Rect2(Vector2(tall.x / 2.0 + 3.0, tall.y + 3.0), (size - Vector2(tall.x + 6.0, tall.y + 8.0)).max(Vector2.ZERO))
	var beat := absf(sin(Time.get_ticks_msec() * 0.004)) if Game.motion else 0.0
	var foot := at.clamp(room.position, room.end)
	if room.has_point(at):
		# L'onde part du point exact.
		for k in 2:
			var t := fposmod(Time.get_ticks_msec() * 0.0006 + k * 0.5, 1.0) if Game.motion else 0.4 + 0.4 * k
			draw_set_transform(foot, 0.0, Vector2(1.0, 0.55))
			draw_arc(Vector2.ZERO, (2.0 + 11.0 * t) * big_pixel, 0, TAU, 28, Color(Ink.RED, 1.0 - t), 2.0 * big_pixel)
		draw_set_transform(Vector2.ZERO)
	else:
		var way := (at - foot).normalized()
		var from := foot - Vector2(0, tall.y * 0.6)
		var side := way.orthogonal()
		var tip := from + way * tall.y * 0.98
		for one: Array in [[2.0, Ink.DARK], [0.0, Ink.GOLD]]:
			var fat: float = one[0] * big_pixel
			draw_colored_polygon(PackedVector2Array([tip + way * fat, from + way * tall.y * 0.62 + side * (4.5 * big_pixel + fat), from + way * tall.y * 0.62 - side * (4.5 * big_pixel + fat)]), one[1])
	draw_texture_rect(art, Rect2(((foot - Vector2(tall.x / 2.0, tall.y + beat * 3.0 * big_pixel)) / texel).round() * texel, tall), false)

## Sur la grande carte : des petits pas du lapin jusqu'à l'épingle, et le nom de l'endroit au-dessus.
func _lead_to(from: Vector2, to: Vector2) -> void:
	var far := from.distance_to(to)
	var d := 34.0
	while d < far - 14.0:
		var step := from.move_toward(to, d)
		draw_circle(step, 5.0, Ink.DARK)
		draw_circle(step, 3.0, Ink.PAPER)
		d += 15.0
	_pin_down(to, 3.0)
	if Rect2(Vector2.ZERO, size).has_point(to):
		var world := get_tree().get_first_node_in_group("world")
		if world and world.hud.compass.pin_name:
			caption(world.hud.compass.pin_name, to - Vector2(0, 62), 20, Ink.PAPER)

## Elle bouge : la grande carte se redessine tant qu'elle est là.
func _process(_delta: float) -> void:
	if not mini and is_instance_valid(pin) and Game.motion:
		queue_redraw()

## Sa tête sur la minimap, et son numéro au-dessus quand on est plusieurs.
func _stamp_head(who: int, at: Vector2) -> void:
	_stamp(Kin.LIST[Party.face(who)].mark, at)
	if Party.crowd():
		# Trois pixels de large par signe : un P, un chiffre.
		var from := (at + Vector2(-4, -13)).round()
		draw_rect(Rect2(from - Vector2.ONE, Vector2(9, 7)), Ink.DARK)
		for sign: Array in [["111101111100100", 0], [["010110010010111", "111001111100111", "111001111001111", "101101111001001"][who], 4]]:
			for k in 15:
				if sign[0][k] == "1":
					draw_rect(Rect2(from + Vector2(sign[1] + k % 3, k / 3), Vector2.ONE), Kin.SEATS[who].lightened(0.25))

## Sa tête en grand, dans un rond, et une flèche dans la direction de son regard.
func _portrait(who: int, here: Vector2, look: Vector2) -> void:
	var way := look.rotated(spin)
	var tip := here + way * 34.0
	draw_colored_polygon(PackedVector2Array([tip + way * 5.0, here + way * 14.0 + way.orthogonal() * 17.0, here + way * 14.0 - way.orthogonal() * 17.0]), Ink.DARK)
	draw_circle(here, 24.0, Ink.DARK)
	draw_colored_polygon(PackedVector2Array([tip, here + way * 16.0 + way.orthogonal() * 12.0, here + way * 16.0 - way.orthogonal() * 12.0]), Ink.GOLD)
	draw_circle(here, 20.0, Kin.SEATS[who] if Party.crowd() else Color("7ac0a4"))
	var face: Texture2D = Kin.LIST[Party.face(who)].mark
	var art := face.get_size() * 3.0
	draw_texture_rect(face, Rect2(here - art / 2.0, art), false)
	if Party.crowd():
		caption("P%d" % (who + 1), here - Vector2(0, 33), 17, Kin.SEATS[who].lightened(0.2))

## Un nom inconnu, puis son petit éclat : les « ? » rentrent en eux-mêmes, le nom jaillit, huit étincelles s'écartent.
func _bloom(copy: String, at: Vector2, px: int) -> void:
	var out := bloom < 0.22
	var k := bloom / 0.22 if out else (bloom - 0.22) / 0.78
	# Le nom dépasse un peu sa taille avant de s'y poser.
	var grown := 1.0 - k * k if out else 1.0 + 2.4 * pow(minf(k * 2.0, 1.0) - 1.0, 3.0) + 1.4 * pow(minf(k * 2.0, 1.0) - 1.0, 2.0)
	draw_set_transform(at, 0.0, Vector2.ONE * maxf(grown, 0.01))
	caption("???" if out else copy, Vector2.ZERO, px, Color("d8f2f7") if out else Ink.GOLD.lerp(Color("d8f2f7"), smoothstep(0.4, 1.0, k)))
	draw_set_transform(Vector2.ZERO)
	if out:
		return
	var wide := get_theme_default_font().get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0
	var side := roundf(lerpf(4.0, 1.0, k)) * texel
	for i in 8:
		var way := Vector2.from_angle(TAU * i / 8.0 + 0.3)
		var spot := at + way * Vector2(wide * 0.75 + 34.0 * sqrt(k), px * 0.6 + 26.0 * sqrt(k))
		draw_rect(Rect2((spot / texel).round() * texel - Vector2.ONE * side / 2.0, Vector2.ONE * side), Color(Ink.GOLD, 1.0 - k * k))

## Une pastille ronde avec son dessin, et son nom dessous.
func _badge(one: Dictionary) -> void:
	var at := plot(one.at)
	var on: bool = one.name == chosen
	# Sur la petite carte de la pause, les noms se marcheraient dessus : seuls les dessins restent.
	var tight := scale_m < 2.0
	var r := 13.0 if tight else 23.0 if on else 19.0
	draw_circle(at + Vector2(1, 3), r + 1.0, Color(Ink.DARK, 0.5))
	draw_circle(at, r, Ink.GOLD if on else Ink.DARK)
	draw_circle(at, r - 3.0, one.tint)
	if one.icon is Texture2D:
		var art: Vector2 = one.icon.get_size() * (1.0 if tight else 2.0)
		draw_texture_rect(one.icon, Rect2((at - art / 2.0).round(), art), false)
	else:
		caption(one.icon, at + Vector2(0, 1), 16 if tight else 24, Ink.PAPER)
	if scale_m > 3.2 or on:
		caption(one.name, at + Vector2(0, r + 13.0), 16, Ink.GOLD if on else Ink.PAPER)

## Ce point n'est pas sous les nuages.
func _clear(p: Vector2) -> bool:
	var part: StringName = FishDB.SHROUDS.get(Trails.lake_at(p.x, p.y), &"mist")
	return part == parting or get(part) < 0.5

func _places() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	var world := get_tree().get_first_node_in_group("world")
	var tour := Quests.first_steps()
	var add := func(at: Vector2, art: Variant, tint: Color, copy: String, note: String, go: Callable):
		if _clear(at):
			all.append({"at": at, "icon": art, "tint": tint, "name": copy, "note": note, "go": go})
	if world == null:
		return all
	var hud: Node = world.hud
	if not mini:
		for i in FishDB.LAKES:
			var lake: Array = FishDB.LAKES[i]
			var n := Game.lake_count(i)
			# Le grand lac du volcan est plein d'îles : son nom se pose au large. Celui du Bain-Marie s'écarte des nuages de l'est.
			add.call(lake[2] + {FishDB.CLOUDED: Vector2(23, -22), 7: Vector2(-9, 0)}.get(i, Vector2.ZERO), null, FishDB.TINTS[lake[1][0]], lake[0], "%s, %s" % [" et ".join(lake[1].map(func(one): return FishDB.FAMILIES[one])), "%d prise%s" % [n, "s" if n > 1 else ""] if n else "encore aucune prise"], hud.route.bind(i))
		if Game.cave_open:
			add.call(Volcano.MOUND, "?", Color("7a4f9e"), Game.lake_name(FishDB.COELACAVE), "Une grotte, et son étang noir", hud._aim.bind(world.get_node_or_null("Coelacave"), Game.lake_name(FishDB.COELACAVE)))
	# L'arrêt n'existe pas encore pour qui n'a pas vu le marchand.
	if show_stops and tour != Quests.Step.GIFT:
		for stop: BusStop in world.bus_stops:
			if stop.known():
				add.call(flat(stop.global_position), icon("bus"), Color("8fd6e0"), "Arrêt " + stop.stop_name, "Le FishoBus s'y arrête", hud._aim.bind(stop, "Arrêt " + stop.stop_name))
			elif not mini:
				add.call(flat(stop.global_position), "?", Color("8b9a96"), "Arrêt inconnu", "Va le voir à pied pour que le FishoBus s'y arrête", hud._aim.bind(stop, "Arrêt inconnu"))
	add.call(flat(world.SHOP_POS), icon("boutique"), Color("f4c98a"), "Boutique", "Vendre ses poissons, acheter armes et appâts", hud.route.bind(-1))
	add.call(flat(world.CASINO_POS), icon("casino"), Color("c49be0"), "Casino", "Entre riche, sors pauvre", hud.route.bind(-3))
	add.call(flat(Burrow.SPOT), icon("terrier"), Color("d9e8a0"), "Terrier", "Chez toi. Mamie a sûrement fait de la soupe", hud._aim.bind(world.burrow, "Terrier"))
	if mini:
		return all
	if Game.gps:
		add.call(flat(Quests.TERMINUS), "!", Ink.RED, "Terminus", "Un aller simple. Appelle le FishoBus", hud.route.bind(-4))
	var book := Quests.log_book()
	for i in book.size():
		var q: Dictionary = book[i]
		# Le marchand et Lionel ont déjà leur pastille.
		if q.state != Quests.State.DONE and (q.node in Quests.FOLK or q.has("tale") and not q.node in ["ShopkeeperTalk", "Casino"]):
			add.call(flat(q.at), "!" if q.state == Quests.State.OPEN else "?", Color("e0912f"), q.who, q.title, hud.route.bind(-5 - i))
	for one: Array in [[&"veil", Vector2(118, 112)], [&"rime", Vector2(-10, -98)], [&"honey", Vector2(-185, -10)], [&"dune", Vector2(-140, 185)], [&"mole", Vector2(60, 238)]]:
		if parting == one[0] or get(one[0]) < 0.5 or mist > 0.5 and parting != &"mist":
			continue
		all.append({"at": one[1], "icon": "?", "tint": Color("7f97b0"), "name": "Sous les nuages", "note": "Ils se lèveront quand tu y trouveras un arrêt de FishoBus", "go": Callable()})
	return all

static func icon(what: String) -> ImageTexture:
	if not _icons.has(what):
		var rows: Array = ICONS[what]
		var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] != ".":
					image.set_pixel(x, y, Color(TONES[rows[y][x]]))
		_icons[what] = ImageTexture.create_from_image(image)
	return _icons[what]

## Image centrée, calée sur les gros pixels de la carte.
func _stamp(image: Texture2D, p: Vector2) -> void:
	draw_texture_rect(image, Rect2((p / texel - image.get_size() / 2.0).round() * texel, image.get_size() * texel), false)
