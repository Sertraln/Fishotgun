class_name BaitHunt
extends Node3D
## La pêche, sans changer de scène, en deux temps.
## La chance : l'appât coule, deux ou trois ombres viennent tourner, l'une d'elles mord ; la couleur
## du remous dit sa rareté. Le combat : elle bondit, un cercle se referme sur elle, on tire quand il
## touche le doré. Plus elle est rare, plus elle court partout, feinte et enrage ; au second raté, elle file.
## À plusieurs, chacun a la sienne dans sa part d'écran (split.gd) et voit celles des autres en fantôme.
## Pas de munitions : ce sont les appâts (scripts/baits.gd) qu'on achète et qu'on use.

signal finished

## Du banal à l'impossible. « one_in » : une touche sur tant est au moins aussi rare.
## hp : vie, à user avec les dégâts de l'arme (Weapons.LIST) ; tell : secondes pour viser ; good, perfect : écart
## permis, en secondes ; hops : ricochets par bond ; feint : part de cercles qui virent au rouge ;
## run : longueur d'un bond, en mètres ; reach : jusqu'où il s'écarte de l'appât ; flip : chances de
## faire demi-tour ; wild : irrégularité du rythme ; fov et back : recul de la caméra ;
## roam : il court dans tout le lac, et « reach » se compte depuis le lapin.
## Réglé par simulation pour un joueur moyen (écart de 48 ms), avec les armes (Weapons.LIST). Chaque cran est plus rapide
## et a plus de vie que le précédent. Un Insaisissable cède une fois sur dix à la lance neuve, une fois sur deux à la
## lance de niveau 7 ; un Impossible, une fois sur cinq au fusil neuf, trois fois sur cinq au fusil de niveau 7.
const RANKS := [
	{"name": "Abondant", "color": Color("fff4d8"), "one_in": 1, "hp": 24, "tell": 1.05, "good": 0.17, "perfect": 0.06, "hops": 1, "feint": 0.0, "run": 2.6, "reach": 3.0, "roam": false, "flip": 0.0, "wild": 0.05, "fov": 47.0, "back": 1.0},
	{"name": "Discret", "color": Color("ffcb2e"), "one_in": 3, "hp": 100, "tell": 0.92, "good": 0.115, "perfect": 0.046, "hops": 2, "feint": 0.08, "run": 3.6, "reach": 4.2, "roam": false, "flip": 0.2, "wild": 0.1, "fov": 50.0, "back": 1.0},
	{"name": "Insaisissable", "color": Color("c58bff"), "one_in": 15, "hp": 360, "tell": 0.81, "good": 0.098, "perfect": 0.039, "hops": 3, "feint": 0.18, "run": 5.0, "reach": 6.0, "roam": false, "flip": 0.3, "wild": 0.15, "fov": 55.0, "back": 1.0},
	{"name": "Inespéré", "color": Color("ff9a3d"), "one_in": 80, "hp": 560, "tell": 0.71, "good": 0.094, "perfect": 0.036, "hops": 4, "feint": 0.24, "run": 11.0, "reach": 22.0, "roam": true, "flip": 0.4, "wild": 0.2, "fov": 60.0, "back": 1.8},
	{"name": "Impossible", "color": Color("ff6fb5"), "one_in": 500, "hp": 1300, "tell": 0.62, "good": 0.082, "perfect": 0.032, "hops": 5, "feint": 0.3, "run": 18.0, "reach": 38.0, "roam": true, "flip": 0.48, "wild": 0.24, "fov": 64.0, "back": 3.0},
]
## Un seul raté pardonné ; il en profite pour reprendre cette part de sa vie.
const TRIES := 1
const HEAL := 0.1
## Dans la Cœlacave, une touche sur tant est celle du cœlacanthe : on y vient pour lui.
const DORMER := 8
## Une feinte commence comme un vrai cercle, et ne vire au rouge qu'après ce délai.
const BLUFF := 0.25
## Il accélère à mesure que sa vie baisse : au bout du combat, tout va plus vite de cette part.
const RUSH := 0.18
## Écart entre deux perles d'une salve, en secondes.
const SALVO := 0.035
## Sans cœur, chaque plongée a cette chance de faire passer un cœur ailé, qui traverse l'écran en ANGEL_TIME secondes.
const ANGEL_ODDS := 0.08
const ANGEL_TIME := 3.8
const ANGEL := preload("res://assets/ui/peche/coeur_aile.png")
## Côté d'un gros pixel de l'interface (comme Gauge et Crosshair).
const TEXEL := 3
## Prise de l'arme, depuis les pieds du lapin : à droite, en haut, devant.
const GRIP := Vector3(0.36, 0.78, 0.4)
## Distance à laquelle les ombres tournent autour de l'appât : au large, et dans l'étang de la Cœlacave.
const ORBIT := 1.9
const CAVE_ORBIT := 1.1
## L'appât met ce temps à couler, en secondes.
const SINK := 4.2
## Dans une part d'écran, l'interface est réduite : ses gros pixels font deux points au lieu de trois.
const TIGHT := 2.0 / 3.0
## On voit tirer ceux qui pêchent à moins de cette distance.
const NEARBY := 25.0

enum Step { INTRO, AIM, CAST, WAIT, COME, BITE, DIVE, LEAP, HAUL, PRIZE }

var world: Node3D
var who: CharacterBody3D
## Il pêche à côté d'autres joueurs, dans sa part d'écran.
var shared := false
var lake := 0
var step := Step.INTRO
static var learnt := false
## Rareté imposée par la console, ou -1.
static var forced := -1

var eye: Camera3D
var level := 0.0
var ahead := Vector3.FORWARD
var arm: Dictionary
## Poisson en jeu : son cran dans RANKS, sa fiche, sa vie et les ratés encore permis (-1 : il file).
var rank := 0
var fish := {}
var hp := 0.0
var tries := 0
## Multiple de la longueur de son espèce.
var size_roll := 1.0
## Appât lancé.
var used := Baits.FREE
## Ricochets restants du bond en cours, et cercle rouge à laisser passer.
var hops := 0
var feint := false
var bait := Vector3.ZERO

var _clock := 0.0
var _long := 1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _fired := false
var _beat := 1.0
var _leapt := false
var _streak := 0
## Tirs restants dans ce bond, et bond ralenti par le harpon.
var _left := 1
var _tugged := false
## Hauteur du bond en cours, et fausse piste de l'ombre avant de bondir.
var _high := 1.0
var _decoy := Vector3.ZERO
var _wait := 1.0
var _raging := false
var _freeze := 0.0
var _shake := 0.0
## Sursaut du poisson touché, de 1 à 0.
var _hurt := 0.0
var _mouse := Vector2.ZERO
var _home: Transform3D
## Le point de vue du combat : plus haut et plus loin quand il court dans tout le lac.
var _far: Transform3D
## Les ombres qui tournent : {node, long, speed, turn, side, wait, seen}. La première mordra.
var _shoal: Array[Dictionary] = []
var _shadow: MeshInstance3D
var _body: MeshInstance3D
var _bait: MeshInstance3D
var _glints: Glints
var _gun: MeshInstance3D
var _gun_size := 1.0
var _ui: CanvasLayer
## Toute l'interface, à la taille de l'écran ou de sa part.
var _root: Control
var _frame: SubViewportContainer
## Ses affaires à lui.
var kit: Game.Kit
## Couche dessinée trois fois plus petit puis agrandie : tout ce qu'on y trace devient du pixel art.
var _pixels: SubViewport
var _ink: Control
var _cross: Crosshair
var _tin: Control
var _tin_icon: TextureRect
var _tin_name: Label
var _tin_count: Label
var _sack: Label
var _swap: Label
var _ember: Label
var _how: Label
var _life: FishLife
var _danger: ColorRect
var _aura: ColorRect
## Étincelles et « ! » de la touche en cours : la caméra bouge, ils restent sur l'eau.
var _sign: Node2D
## Cœur ailé en vol : son avancement de 0 à 1 (-1 : aucun), son sens et sa hauteur. Un seul par combat.
var _angel := -1.0
var _angel_way := 1.0
var _angel_y := 0.0
var _blessed := false
var _card: CatchCard
var _verdict: Label


func start(w: Node3D, at_lake: int, player: CharacterBody3D) -> void:
	world = w
	who = player
	lake = at_lake
	shared = Party.several()
	kit = Game.kits[who.seat]
	arm = Weapons.stats(kit.weapon, maxi(1, int(kit.arms.get(kit.weapon, 0))))
	_survey()
	_build()
	# La souris est tenue : le viseur bouge à sa place, sans jamais quitter l'eau ni la fenêtre.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_mouse = _field().get_center()
	Music.perfect(0, true)
	_home = _view()
	await _glide(who.camera.global_transform, _home, who.camera.fov, 48.0)
	if not Game.fishing_taught:
		await FishLesson.open(self).tree_exited
		if not is_inside_tree():
			return
	_ready_to_cast()


## Cherche le côté où l'eau est la plus libre.
func _survey() -> void:
	var from: Vector3 = who.global_position
	level = world.cave.global_position.y + Coelacave.POND.y + Coelacave.SURFACE if lake == FishDB.COELACAVE else world._shoals[who.seat].global_position.y
	var most := -1.0
	for i in 32:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 32.0)
		var open := 0.0
		for side: float in [-0.5, 0.0, 0.5]:
			for r in range(3, 12, 2):
				open += float(_free(from + way.rotated(Vector3.UP, side) * r))
		if open > most:
			most = open
			ahead = way


func _free(p: Vector3) -> bool:
	if lake == FishDB.COELACAVE:
		# De la place pour les ombres qui tournent, sinon elles passent sur les pierres.
		var off: Vector3 = (p - world.cave.global_position - Coelacave.POND) / Vector3(Coelacave.POND_SIZE.x - CAVE_ORBIT, 1.0, Coelacave.POND_SIZE.y - CAVE_ORBIT)
		return Vector2(off.x, off.z).length() < 1.0
	return Trails.depth(p.x, p.z) > 1.1 and absf(world.water_level(p.x, p.z) - level) < 0.2 and Bridge.gap(p.x, p.z) > Bridge.HALF_WIDTH + 1.5 and not Glacier.iced(p.x, p.z, 0.9)


# --- Mise en place -----------------------------------------------------------------

func _build() -> void:
	var player: CharacterBody3D = who
	eye = Camera3D.new()
	eye.far = player.camera.far
	add_child(eye)
	_gun = MeshInstance3D.new()
	add_child(_gun)
	Weapons.dress(_gun, kit.weapon, Weapons.skin(kit.weapon, int(kit.arms.get(kit.weapon, 0))))
	Weapons.ignite(_gun, kit.flame > 0)
	var worn := player.model.find_child("Shotgun", true, false) as MeshInstance3D
	if worn:
		_gun_size = worn.global_basis.get_scale().x
		worn.hide()
	_pose(false)
	_bait = MeshInstance3D.new()
	_bait.mesh = QuadMesh.new()
	_bait.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bait.extra_cull_margin = 4.0
	var soak := ShaderMaterial.new()
	soak.shader = preload("res://shaders/sunk_bait.gdshader")
	soak.render_priority = 1
	_bait.material_override = soak
	add_child(_bait)
	_bait.hide()
	_shadow = _make_shadow()
	_build_ui()


## Une ombre de poisson à la surface ; son dessin est choisi à chaque lancer.
func _make_shadow() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = PlaneMesh.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/shoal.gdshader")
	paint.set_shader_parameter("shore_map", Trails.SHORE)
	paint.set_shader_parameter("shore_span", Trails.SPAN)
	paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	paint.set_shader_parameter("water_level", level)
	paint.set_shader_parameter("phase", randf() * 9.0)
	node.material_override = paint
	add_child(node)
	node.hide()
	return node


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	# À plusieurs, sous les rondins et sous la pause des autres.
	_ui.layer = -1 if shared else 5
	_ui.visible = not shared
	add_child(_ui)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.clip_contents = shared
	_ui.add_child(_root)
	_frame = sheet(_root)
	_pixels = _frame.get_child(0)
	# Sans animations, le rouge reste fixe.
	_danger = _make_rim(26.0 if Game.motion else 0.0)
	_aura = _make_rim(0.0)
	if not shared:
		get_viewport().size_changed.connect(_fit)
	_fit()
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.draw.connect(_paint)
	_pixels.add_child(_ink)
	# La boîte d'appâts, et ce qu'il reste de place dans le sac.
	# À plusieurs, tout est réduit avec la vue : elle est plus grande pour rester lisible depuis un canapé.
	var shelf := Control.new()
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shelf)
	shelf.scale = Vector2.ONE * (1.4 if shared else 1.0)
	_tin = Ink.scrap(shelf, 22, 20, 292, 82)
	_tin_icon = Ink.sticker(_tin, Baits.icon(Baits.FREE), 14, 12, 56)
	_tin_name = Ink.label(_tin, "", 19, Ink.INK)
	_tin_name.position = Vector2(82, 13)
	_tin_count = Ink.label(_tin, "", 24, Ink.RUST)
	_tin_count.position = Vector2(82, 40)
	Ink.sticker(_tin, "res://assets/ui/icons/bag.png", 194, 41, 28)
	_sack = Ink.label(_tin, "", 20, Ink.BLUE)
	_sack.position = Vector2(226, 43)
	var px := 30 if shared else 16
	_swap = Ink.label(_root, "", px)
	Ink.tag(_swap)
	_swap.position = Vector2(48, 164 if shared else 122)
	_how = Ink.label(_root, "", px)
	Ink.tag(_how)
	_how.position = Vector2(48, 150 + px)
	_ember = Ink.label(_root, "", px, Weapons.HOT.lightened(0.25))
	Ink.tag(_ember)
	_ember.position = Vector2(48, 164 + 3.2 * px if shared else 178.0 + px)
	var out := Ink.label(_root, Ink.key("back", "Arrêter", _padded()), px + 1)
	Ink.tag(out)
	out.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	out.position = Vector2(48, out.position.y - (44 if shared else 32))
	_life = FishLife.new()
	_root.add_child(_life)
	_life.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)
	_life.position.y += 8
	_verdict = Ink.label(_root, "", 34, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(_verdict, 12)
	_verdict.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	# Juste sous le nom du poisson.
	_verdict.offset_top = 122
	_verdict.offset_bottom = 168
	_verdict.modulate.a = 0.0
	_cross = Crosshair.new()
	_root.add_child(_cross)
	Game.changed.connect(_show_tin)
	_show_tin()


## Une couche en gros pixels, où l'on dessine en pixels d'interface : son enfant est à remplir. Le combat du volcan s'en sert aussi.
static func sheet(parent: Control) -> SubViewportContainer:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.stretch_shrink = TEXEL
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Une couche transparente garde ses couleurs déjà mélangées : sans ce mode, les lueurs viraient au gris.
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	frame.material = blend
	parent.add_child(frame)
	var pixels := SubViewport.new()
	pixels.transparent_bg = true
	pixels.disable_3d = true
	frame.add_child(pixels)
	pixels.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE / TEXEL)
	return frame


## Prend toute la place donnée, en pixels d'interface : la fenêtre entière, ou sa part d'écran.
func _fit(pane := get_viewport().get_visible_rect()) -> void:
	var by := TIGHT if shared else 1.0
	_root.position = pane.position
	if _root.size == pane.size / by:
		return
	_root.scale = Vector2.ONE * by
	_root.size = pane.size / by
	# Un multiple exact de la grille, sinon les gros pixels n'ont pas tous la même taille.
	_frame.size = (_root.size / TEXEL).ceil() * TEXEL
	for rim: ColorRect in [_danger, _aura]:
		rim.size = _root.size
		rim.material.set_shader_parameter("screen", _root.size)
	_mouse = _mouse.clamp(_field().position, _field().end)


## Appelé à chaque image par l'écran partagé. « pane » est vide quand sa vue n'est pas à lui seul.
func settle(pane: Rect2, frozen: bool) -> void:
	process_mode = PROCESS_MODE_DISABLED if frozen else PROCESS_MODE_INHERIT
	_ui.visible = pane.has_area()
	if _ui.visible:
		_fit(pane)


## Il joue à la manette : les autres que P1 en ont toujours une.
func _padded() -> bool:
	return who.seat != Party.piloted or Pad.showing()


## Un liseré au bord de l'écran, invisible tant que « strength » vaut 0.
func _make_rim(swell: float) -> ColorRect:
	var rim := ColorRect.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.material = ShaderMaterial.new()
	rim.material.shader = preload("res://shaders/rim.gdshader")
	rim.material.set_shader_parameter("swell", swell)
	rim.material.set_shader_parameter("strength", 0.0)
	_pixels.add_child(rim)
	return rim


func _show_tin() -> void:
	var id := _chosen()
	_tin_icon.texture = load(Baits.icon(id))
	_tin_name.text = Baits.LIST[id].name
	_tin_count.text = "à volonté" if id == Baits.FREE else "x%d" % int(kit.baits.get(id, 0))
	_tin_count.add_theme_font_size_override("font_size", 17 if id == Baits.FREE else 24)
	_sack.text = "%d / %d" % [kit.bag.size(), kit.bag_slots]


func _chosen() -> String:
	return kit.bait if _owned(kit.bait) else Baits.FREE


func _owned(id: String) -> bool:
	return id == Baits.FREE or int(kit.baits.get(id, 0)) > 0


## À plusieurs, pas de menu qui arrête tout le monde : une touche passe à l'appât suivant.
func _next_bait() -> void:
	var ids := Baits.LIST.keys().filter(_owned)
	kit.bait = ids[(ids.find(_chosen()) + 1) % ids.size()]
	Game.changed.emit()
	Ink.pop(_tin)
	Music.cue(520, 1.4)


## Là où viser sert à quelque chose : l'eau devant le lapin, sous la vie du poisson.
func _field() -> Rect2:
	var all := _root.size
	return Rect2(all * Vector2(0.06, 0.13), all * Vector2(0.88, 0.6))


## Place de la caméra : au-dessus du lapin, rapprochée si un décor gêne. « more » : combien de fois plus loin.
func _view(more := 1.0) -> Transform3D:
	var from: Vector3 = who.global_position + Vector3.UP * 2.2
	var back := (Vector3.UP * 4.4 - ahead * 5.6) * more
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + back, 1))
	var at := from + back * (1.0 if hit.is_empty() else clampf(from.distance_to(hit.position) / back.length() - 0.1, 0.4, 1.0))
	return Transform3D(Basis.IDENTITY, at).looking_at(who.global_position + ahead * 6.0, Vector3.UP)


func _glide(from: Transform3D, to: Transform3D, wide: float, narrow: float) -> void:
	eye.global_transform = from
	eye.fov = wide
	if not shared:
		eye.make_current()
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(eye, "global_transform", to, 0.8)
	tw.tween_property(eye, "fov", narrow, 0.8)
	await tw.finished


## Les bras tendus sous l'arme, ou levés sous la prise.
func _pose(proud: bool) -> void:
	_gun.visible = not proud
	if who._arms:
		who._arms.skyward = proud
		who._arms.wanted = 1.0


# --- Écran et eau --------------------------------------------------------------------

## Le monde s'enroule vers l'horizon : ce qu'on voit est plus bas que ce qui est.
func _screen(p: Vector3) -> Vector2:
	var at := eye.get_camera_transform().affine_inverse() * (p - Vector3.UP * CurveFollow.drop(eye, p))
	return _root.size / 2.0 + Vector2(at.x, -at.y) * _root.size.y / 2.0 / lens(_root.size.aspect()) / maxf(-at.z, 0.01)


## La direction que montre ce point de l'écran.
func _ray(mouse: Vector2) -> Vector3:
	var off := (mouse - _root.size / 2.0) / (_root.size.y / 2.0) * lens(_root.size.aspect())
	return (eye.global_basis * Vector3(off.x, -off.y, -1.0)).normalized()


## Tangente du demi-angle vertical, dans une image de cette largeur.
func lens(wide: float) -> float:
	# À la pêche tout se passe au milieu : on accepte des bords plus étirés pour voir l'eau de plus haut.
	return Split.lens(eye.fov, wide, 1.45) if shared else tan(deg_to_rad(eye.fov) / 2.0)


func _water_under(mouse: Vector2) -> Vector3:
	var o := eye.get_camera_transform().origin
	var n := _ray(mouse)
	n.y = minf(n.y, -0.06)
	var p := o
	var drop := 0.0
	for i in 5:
		p = o + n * ((level - drop - o.y) / n.y)
		drop = CurveFollow.drop(eye, p)
	p.y = level
	return p


## Endroit où l'appât tombera : sous le viseur, ramené dans l'eau libre à bonne distance.
func _landing(mouse: Vector2) -> Vector3:
	var foot := Vector3(who.global_position.x, level, who.global_position.z)
	var way := _water_under(mouse) - foot
	var side := clampf(ahead.signed_angle_to(way.normalized(), Vector3.UP), -0.55, 0.55)
	var far := clampf(way.length(), 4.5, 9.5)
	for r: float in [far, 7.0, 6.0, 5.0, 8.0, 4.0]:
		for turn: float in [side, side * 0.5, 0.0]:
			var p := foot + ahead.rotated(Vector3.UP, turn) * r
			if _free(p):
				return p
	return foot + ahead * 5.0


## Où l'on vise. À la manette, le viseur suit tout seul : il ne reste que le bon moment.
func _pointer() -> Vector2:
	if not _padded():
		return _mouse
	return _screen(_body.global_position) if step == Step.LEAP and _body else _screen(bait) if step > Step.AIM else _field().get_center()


# --- Déroulé ---------------------------------------------------------------------------

func _ready_to_cast() -> void:
	if kit.bag.size() >= kit.bag_slots:
		# Plus de place : il range tout seul, il faut passer à la boutique.
		step = Step.AIM
		world.hud.toast("Ton sac est plein : va vendre tes prises au marchand !", who.seat)
		stop()
		return
	step = Step.AIM
	kit.bait = _chosen()
	_show_tin()


## Lance l'appât choisi. Le lapin le jette, il ne reste que lui dans l'eau.
func _cast(to: Vector3) -> void:
	step = Step.CAST
	bait = to
	used = Game.as_player(who.seat, Baits.spend.bind(_chosen()))
	_pose(false)
	_bait.material_override.set_shader_parameter("art", load(Baits.icon(used)))
	_bait.material_override.set_shader_parameter("sink", 0.0)
	_bait.show()
	Music.sfx("jump")
	var from := _hand()
	var tw := create_tween()
	tw.tween_method(func(t: float):
		_face(_bait, from.lerp(to, t) + Vector3.UP * 4.0 * 2.0 * t * (1.0 - t), Vector2.RIGHT, 0.85, t * TAU), 0.0, 1.0, 0.6)
	await tw.finished
	Splash.burst(self, to, 0.55)
	Music.sfx("water")
	_call_fish()


## Tire au sort qui mordra, et l'entoure d'une ou deux curieuses.
func _call_fish() -> void:
	step = Step.WAIT
	_clock = 0.0
	rank = _present(forced) if forced >= 0 else _here(Game.as_player(who.seat, roll.bind(used)))
	fish = _specimen(_species(rank))
	hp = _full()
	_life.value = 1.0
	_life.trail = 1.0
	tries = TRIES
	_blessed = false
	_leapt = false
	_streak = 0
	_raging = false
	_long = clampf(fish.cm, 75.0, 270.0) * FishModel.UNITS_PER_CM
	_shoal = []
	var start := randf() * TAU
	var crowd := randi_range(2, 3)
	for i in crowd:
		var kind := FishDB.index_of(fish.id) if i == 0 else _species(roll(Baits.FREE))
		var node := _shadow if i == 0 else _make_shadow()
		# La famille se reconnaît à l'ombre ; sa taille est celle de l'espèce, pas encore la sienne.
		var info := FishDB.get_fish(kind)
		var long := clampf(info.cm, 70.0, 190.0) * FishModel.UNITS_PER_CM * 1.6
		(node.mesh as PlaneMesh).size = Vector2.ONE * long
		node.material_override.set_shader_parameter("shape", load(FishDB.shadow_path(kind)))
		node.material_override.set_shader_parameter("shown", 0.0)
		node.show()
		var way := Vector3.FORWARD.rotated(Vector3.UP, start + i * TAU / crowd + randf_range(-0.4, 0.4))
		# Jamais depuis la berge : elles arrivent du large ou des côtés.
		if way.dot(ahead) < -0.2:
			way = way.bounce(ahead)
		var far := 6.0
		while far > 1.5 and not _free(bait + way * far):
			far -= 0.5
		node.position = Vector3(bait.x, level + 0.014 + 0.004 * i, bait.z) + way * far
		_shoal.append({"node": node, "turn": atan2(way.z, -way.x), "speed": randf_range(2.2, 2.9), "side": 1.0 if randf() < 0.5 else -1.0, "wait": i * randf_range(0.2, 0.45), "seen": 0.0})


## Tirage de la rareté, selon l'appât et les trèfles.
static func roll(with: String) -> int:
	var luck := randf() / Baits.luck(with)
	for r in range(RANKS.size() - 1, 0, -1):
		if luck < 1.0 / RANKS[r].one_in or Baits.LIST[with].floor == r:
			return r
	return 0


## Dans la grotte, le dormeur est la raison d'être de l'étang : l'Impossible y mord une fois sur DORMER.
func _here(at: int) -> int:
	return RANKS.size() - 1 if lake == FishDB.COELACAVE and randi() % DORMER == 0 else _present(at)


## Il n'est que là : dans les autres lacs du volcan, qui n'ont pas d'Impossible, on descend d'un cran.
func _present(at: int) -> int:
	while not range(FishDB.count()).any(func(i): return FishDB.get_fish(i).rarity == at and FishDB.lives_in(i, lake)):
		at -= 1
	return at


## Sa vie au complet. Le dormeur de la grotte est tout engourdi : il en a moitié moins que les autres Impossibles.
func _full() -> float:
	return RANKS[rank].hp * (0.5 if lake == FishDB.COELACAVE and rank == RANKS.size() - 1 else 1.0)


## Une espèce de ce lac, de cette rareté : les crans de RANKS sont ceux de FishDB.Rarity.
func _species(at: int) -> int:
	at = _present(at)
	var all: Array = range(FishDB.count()).filter(func(i): return FishDB.get_fish(i).rarity == at and FishDB.lives_in(i, lake))
	var local := all.filter(func(i): return FishDB.get_fish(i).category in FishDB.lake_families(lake))
	return (local if local and randf() < 0.66 else all).pick_random()


## Sa taille et sa mutation, que l'appât peut aider.
func _specimen(kind: int) -> Dictionary:
	var info := FishDB.get_fish(kind)
	size_roll = FishDB.roll_size() * Baits.LIST[used].size
	return {"id": info.id, "cm": maxi(1, roundi(info.cm * size_roll)), "mut": FishDB.roll_mutation(Baits.LIST[used].shine)}


# --- La touche -----------------------------------------------------------------------------

## Elle mord : tout l'effet est dans la couleur, on ne dit pas ce que c'est.
func _bite() -> void:
	step = Step.BITE
	_clock = 0.5 + 0.22 * rank
	var of: Dictionary = RANKS[rank]
	# Dans la grotte, la mare tient déjà dans l'image, et plus loin la caméra sortirait des murs.
	var small := lake == FishDB.COELACAVE
	_far = _view(1.0 if small else of.back)
	if of.roam and not small:
		_far = _far.looking_at(who.global_position + ahead * of.reach * 0.4, Vector3.UP)
	_bait.hide()
	_sign = preload("res://scripts/fishing/bite_fx.gd").new()
	_sign.rank = rank
	_sign.tint = RANKS[rank].color
	_sign.position = _screen(bait)
	_root.add_child(_sign)
	if rank >= 2:
		_glow(RANKS[rank].color)
	Splash.burst(self, bait, 0.6 + 0.1 * rank)
	Music.sfx("splash")
	Music.bite(rank)
	_shake = [0.03, 0.07, 0.15, 0.24, 0.34][rank]
	if Game.motion:
		eye.fov -= 1.0 + 1.4 * rank
	if rank >= 2:
		_jolt()
	for one in _shoal.slice(1):
		one.speed = 7.0


## Une belle prise : le bord de l'écran prend sa couleur un instant.
func _glow(tint: Color) -> void:
	var paint: ShaderMaterial = _aura.material
	paint.set_shader_parameter("light", tint)
	paint.set_shader_parameter("shade", tint.darkened(0.3))
	paint.set_shader_parameter("width", 20.0 + 5.0 * rank)
	var tw := create_tween()
	tw.tween_property(paint, "shader_parameter/strength", 1.0, 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(paint, "shader_parameter/strength", 0.0, 0.75).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


## L'interface sursaute avec l'eau, pour les plus rares.
func _jolt() -> void:
	if not Game.motion:
		return
	_tin.pivot_offset = _tin.size / 2.0
	var tw := _tin.create_tween()
	for i in 2 + rank:
		tw.tween_property(_tin, "rotation", (0.02 + 0.012 * rank) * (1.0 if i % 2 else -1.0), 0.05)
	tw.tween_property(_tin, "rotation", 0.0, 0.05)


## Nage : chaque ombre vire vers l'appât, puis tourne autour. « rush » la fait foncer dessus.
func _swim(one: Dictionary, delta: float, rush := false, away := false) -> float:
	if one.wait > 0.0:
		one.wait -= delta
		return INF
	var node: MeshInstance3D = one.node
	var gap := (bait - node.position) * Vector3(1, 0, 1)
	var far := gap.length()
	var way := gap
	if away:
		way = -gap
	elif not rush and far < 2.6:
		# En orbite : de côté, avec un rappel vers le bon rayon.
		way = gap.rotated(Vector3.UP, PI / 2.0 * one.side).normalized() + gap.normalized() * (far - (CAVE_ORBIT if lake == FishDB.COELACAVE else ORBIT)) * 0.9
	one.turn = rotate_toward(one.turn, atan2(-way.z, way.x), delta * (9.0 if rush or away else 2.8))
	var speed: float = 6.5 if rush else one.speed * (1.0 if away else clampf(far / 2.6, 0.62, 1.0))
	node.position += Vector3(cos(one.turn), 0, -sin(one.turn)) * speed * delta
	node.rotation.y = one.turn
	one.seen = move_toward(one.seen, 0.0 if away else 1.0, delta * 1.6)
	node.material_override.set_shader_parameter("shown", one.seen)
	return far


# --- Le combat ------------------------------------------------------------------------------

## L'ombre plonge et file se placer ; les plus rares passent d'abord par une fausse piste.
func _dive() -> void:
	step = Step.DIVE
	var of: Dictionary = RANKS[rank]
	_wait = 0.8 * of.tell * _pace() * randf_range(1.0 - of.wild, 1.0 + 2.0 * of.wild)
	_clock = _wait
	_tugged = false
	hops = randi_range(1, of.hops)
	var side := (eye.global_basis.x * Vector3(1, 0, 1)).normalized() * (1.0 if randf() < 0.5 else -1.0)
	_from = _anywhere(_shadow.position) if of.roam else _reachable(-side * of.reach * randf_range(0.25, 0.9))
	_decoy = (_anywhere(_from) if of.roam else _reachable(side * of.reach * randf_range(0.5, 0.9))) if rank >= 2 and randf() < 0.6 else _from
	_to = _next_stop(side)
	if tries == 0 and not _blessed and randf() < ANGEL_ODDS:
		_send_angel()


## Plus sa vie baisse, plus il est pressé.
func _pace() -> float:
	return 1.0 - RUSH * (1.0 - hp / _full())


## Pour ceux qui courent dans tout le lac : un point d'eau que la caméra du combat voit, à un bon bond de « from ».
func _anywhere(from: Vector3) -> Vector3:
	var of: Dictionary = RANKS[rank]
	var foot := Vector3(who.global_position.x, level, who.global_position.z)
	var was := [eye.global_transform, eye.fov]
	eye.global_transform = _far
	eye.fov = of.fov
	var field := _field().grow(-40.0)
	var best := bait
	var miss := INF
	for i in 40:
		# Tiré sur l'écran plutôt que sur l'eau : il va aussi souvent dans les coins qu'au milieu.
		var p := _water_under(field.position + field.size * Vector2(randf(), randf()))
		var gap := p.distance_to(foot)
		if gap < 4.5 or gap > of.reach or not _free(p) or not field.has_point(_screen(p + Vector3.UP * 2.5)):
			continue
		var off := absf(p.distance_to(from) - of.run * randf_range(0.75, 1.25))
		# Pas derrière une berge ni sous le pont.
		if off < miss and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_far.origin, p + Vector3.UP * 0.8, 1)).is_empty():
			miss = off
			best = p
	eye.global_transform = was[0]
	eye.fov = was[1]
	return best


## Point d'eau libre à cet écart de l'appât, ramené vers lui si la berge ou le bord de l'écran gêne.
func _reachable(off: Vector3) -> Vector3:
	var field := _field()
	for i in 8:
		var p := bait + off
		var x := _screen(p).x
		if _free(p) and x > field.position.x + 50.0 and x < field.end.x - 50.0:
			return p
		off *= 0.8
	return bait


## Où il retombera : tout droit ou en demi-tour, plus ou moins loin, un peu en biais.
func _next_stop(way: Vector3) -> Vector3:
	var of: Dictionary = RANKS[rank]
	if of.roam:
		return _anywhere(_from)
	way = (way * Vector3(1, 0, 1)).normalized()
	if randf() < of.flip:
		way = -way
	var jump: Vector3 = way.rotated(Vector3.UP, randf_range(-0.3, 0.3)) * of.run * randf_range(0.65, 1.25)
	for turn: float in [1.0, -1.0]:
		var off := (_from + jump * turn - bait) * Vector3(1, 0, 1)
		var p := _reachable(off.limit_length(of.reach))
		if p.distance_to(_from) > of.run * 0.45:
			return p
	return bait


func _leap() -> void:
	step = Step.LEAP
	_shadow.hide()
	_body = FishSprite.make(fish.id, _long, fish.mut)
	if shared:
		FishSprite.haunt(_body, Kin.SEATS[who.seat], Split.OWN << who.seat, Split.GHOSTS << who.seat)
	add_child(_body)
	_face(_body, _from, Vector2.RIGHT, _long)
	Music.sfx("splash")
	_hop(true)
	if fish.mut and not _leapt:
		# Sa mutation se découvre ici, à sa première sortie de l'eau.
		_glints = Glints.over(_root, fish.mut, Vector2.ZERO, Vector2.ONE * 50.0, 20.0, 2)
		_glints.burst()
		Music.sfx("catch")
	_leapt = true


## Un bond. Les ricochets s'enchaînent plus vite, et un poisson enragé plus vite encore.
func _hop(first := false) -> void:
	hops -= 1
	_clock = 0.0
	_fired = false
	_left = arm.shots
	var of: Dictionary = RANKS[rank]
	# Jamais deux feintes de suite, ni sur le premier bond : il y a toujours un vrai tir à faire.
	feint = not first and not feint and randf() < of.feint
	_beat = of.tell * randf_range(1.0 - of.wild, 1.0 + of.wild) * (1.0 if learnt else 1.4) * (1.0 if first else 0.85) * _pace()
	if _tugged:
		_beat *= 1.0 + 0.2 * arm.slow
	_tugged = false
	_high = randf_range(0.8, 1.0 + 1.5 * of.wild)
	Splash.burst(self, _from, clampf(_long * 0.35, 0.6, 1.6))


## Tir pendant le bond : il faut être dessus, au bon moment.
func _fire(mouse: Vector2) -> void:
	if _fired:
		return
	_left -= 1
	_fired = _left <= 0 or feint
	var here := _screen(_body.global_position)
	Music.shot(kit.weapon)
	_cross.fire()
	var fx := preload("res://scripts/fishing/shot_fx.gd").new()
	fx.kind = kit.weapon
	fx.from = _screen(_gun.global_position)
	fx.to = mouse
	fx.glow = Weapons.HOT if kit.flame else arm.tint
	var off := _clock - _beat
	var slack := _slack()
	# Une salve : chaque perle arrive un peu avant ou un peu après, et se juge toute seule.
	var hits := range(arm.burst).filter(func(i): return absf(off + (i - (arm.burst - 1) / 2.0) * SALVO) <= slack).size()
	var on: bool = mouse.distance_to(here) <= _ring() * 0.85 + 14.0 + arm.wide
	# La visée est aidée : si le tir porte, il va droit sur le poisson.
	if on and hits and not feint:
		fx.to = here
	_pixels.add_child(fx)
	# Où part le tir, à la distance du poisson : les autres le voient de chez eux.
	var spot := eye.global_position + _ray(fx.to) * eye.global_position.distance_to(_body.global_position)
	for other: BaitHunt in world.hunts.values():
		if other != self:
			other.echo(self, spot)
	if feint:
		_miss("Une feinte !")
	elif not on:
		_miss("À côté !")
	elif not hits:
		_miss("Trop tôt !" if off < 0.0 else "Trop tard !")
	elif arm.burst > 1:
		_hit(hits == arm.burst, float(hits) / arm.burst)
	else:
		_hit(absf(off) <= RANKS[rank].perfect * (1.0 + 1.5 * arm.grab))


## Quelqu'un tire à côté : on voit passer son coup, léger et à sa couleur.
func echo(from: BaitHunt, spot: Vector3) -> void:
	if from.who.global_position.distance_to(who.global_position) > NEARBY or step == Step.PRIZE:
		return
	for p in [from._gun.global_position, spot]:
		if (eye.global_transform.affine_inverse() * p).z > -0.5:
			return
	var fx := preload("res://scripts/fishing/shot_fx.gd").new()
	fx.kind = from.kit.weapon
	fx.from = _screen(from._gun.global_position)
	fx.to = _screen(spot)
	fx.glow = Weapons.HOT if from.kit.flame else from.arm.tint
	fx.modulate = Color(Color.WHITE.lerp(Kin.SEATS[from.who.seat], 0.5), 0.5)
	_pixels.add_child(fx)


## Écart permis. Une arme à large gerbe pardonne davantage.
func _slack() -> float:
	return RANKS[rank].good * (1.0 + arm.wide * 0.004)


## « part » : ce qui a touché d'une salve de perles.
func _hit(perfect: bool, part := 1.0) -> void:
	_fired = true
	var force: float = arm.dmg * part * (arm.crit if perfect else 1.0) * (Game.FLAME_BOOST if kit.flame else 1.0)
	hp = maxf(0.0, hp - force)
	_streak = _streak + 1 if perfect else 0
	_tugged = arm.slow > 0.0
	_judge("%s   -%d" % ["PARFAIT !" if perfect else "Touché !", roundi(force)], Ink.GOLD if perfect else Ink.PAPER)
	if perfect:
		Music.perfect(mini(_streak, 3))
	else:
		Music.cue(560, 1.5)
	_hurt = 1.0
	_freeze = 0.11 if perfect else 0.06
	_shake = 0.09 if perfect else 0.04
	if hp <= 0.0:
		# Le dernier coup se savoure, d'autant plus que la bête est rare.
		_freeze = 0.15 + 0.12 * rank
		_caught()
	elif rank >= 2 and not _raging and hp <= _full() * 0.35:
		_raging = true
		_judge("Il enrage !", Ink.RED)
		Music.sfx("rumble")


func _miss(why: String) -> void:
	if not _fired and _left > 0:
		# Le pistolet a une seconde bulle dans le même bond.
		_judge(why + " Encore une bulle !", Ink.PAPER)
		Music.cue(300, 0.6)
		return
	_fired = true
	_streak = 0
	Music.cue(240, 0.4)
	_shake = 0.05
	if randf() < arm.save:
		_judge(why + " Rattrapé !", Ink.MINT)
		return
	tries -= 1
	hp = minf(_full(), hp + _full() * HEAL)
	_judge(why + (" Dernière chance !" if tries == 0 else ""), Ink.RED)
	if tries == 0:
		_life.beat()


## Un cœur ailé traverse l'écran : le premier clic dessus rend le cœur perdu.
func _send_angel() -> void:
	_blessed = true
	_angel = 0.0
	_angel_way = 1.0 if randf() < 0.5 else -1.0
	_angel_y = randf_range(0.28, 0.62)
	Music.cue(1046, 1.4)


## Il flotte d'un bord à l'autre, en montagnes russes.
func _angel_at() -> Vector2:
	var all := _root.size
	var x := lerpf(-0.06, 1.06, _angel)
	return Vector2((x if _angel_way > 0.0 else 1.0 - x) * all.x, all.y * (_angel_y + 0.11 * sin(_angel * 13.0)))


func _catch_angel() -> void:
	_angel = -1.0
	tries = TRIES
	_life.beat()
	_judge("Cœur retrouvé !", Ink.MINT)
	Music.sfx("catch")


## Fin d'un bond : il ricoche, replonge, ou s'échappe.
func _fall() -> void:
	if feint and not _fired:
		_judge("Bien vu !", Ink.MINT)
	elif not _fired:
		_left = 0
		_miss("Trop tard !")
	if tries >= 0 and hops > 0:
		var way := _to - _from
		_from = _to
		_to = _next_stop(way)
		Music.sfx("water")
		_hop()
		return
	Splash.burst(self, _to, clampf(_long * 0.4, 0.6, 1.8))
	Music.sfx("water")
	_body.queue_free()
	_body = null
	if tries >= 0:
		_shadow.position = Vector3(_to.x, _shadow.position.y, _to.z)
		_shadow.show()
		_dive()
		return
	step = Step.HAUL
	_drop_glints()
	Music.cue(340, 0.38)
	_judge("Adieu, %s…" % FishDB.get_fish(FishDB.index_of(fish.id)).name if _met() else "Il t'a échappé…", Ink.RED, 1.8)
	await get_tree().create_timer(2.8).timeout
	if is_inside_tree() and step == Step.HAUL:
		_ready_to_cast()


# --- La prise ------------------------------------------------------------------------------

func _caught() -> void:
	step = Step.HAUL
	learnt = true
	Game.as_player(who.seat, Game.cool_down)
	Weapons.ignite(_gun, kit.flame > 0)
	_drop_glints()
	Music.sfx("splash")
	# Réservée tout de suite : quitter le jeu maintenant ne la fait pas perdre.
	if shared:
		# Deux prises peuvent tomber ensemble : celle-ci va droit dans le sac, la vignette ne fait que la montrer.
		Game.as_player(who.seat, Game.add_fish.bind(FishDB.index_of(fish.id), lake, fish.cm, fish.mut))
	else:
		Game.reserve(FishDB.index_of(fish.id), lake, size_roll, fish.mut)
	var body := _body
	_body = null
	var from := body.global_position
	var near := eye.global_position - eye.global_basis.z * 3.4
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_method(func(t: float):
		_face(body, from.lerp(near, t * t) + Vector3.UP * sin(t * PI) * 1.1, Vector2.RIGHT, lerpf(_long, minf(_long, 1.7), t), (1.0 - t) * TAU), 0.0, 1.0, 0.55)
	await tw.finished
	if not is_inside_tree():
		return
	body.queue_free()
	_pose(true)
	step = Step.PRIZE
	_card = CatchCard.show_off(_root, fish, size_roll)
	await _card.closed
	_store()


## Dans le sac.
func _store() -> void:
	step = Step.HAUL
	if not shared:
		Game.collect()
	_pose(false)
	_ready_to_cast()


func _drop_glints() -> void:
	if _glints:
		_glints.queue_free()
		_glints = null


# --- Fin ---------------------------------------------------------------------------------------

func stop() -> void:
	if step == Step.PRIZE:
		_card.press()
		return
	if step in [Step.INTRO, Step.HAUL, Step.CAST]:
		return
	step = Step.INTRO
	_root.hide()
	var camera: Camera3D = who.camera
	await _glide(eye.global_transform, camera.global_transform, eye.fov, camera.fov)
	if not shared:
		camera.make_current()
	finished.emit()
	queue_free()


## L'arme revient dans le dos, même si le monde est quitté en pleine partie.
func _exit_tree() -> void:
	var player: CharacterBody3D = who
	var gun := player.model.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.show()
	if player._arms:
		player._arms.skyward = false
		player._arms.wanted = 1.0 if is_instance_valid(player._load) else 0.0


# --- Boucle --------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and who.seat == Party.piloted:
		_mouse += event.relative * (Game.mouse_sensitivity / 0.15)
		_mouse = _mouse.clamp(_field().position, _field().end)


func _unhandled_input(event: InputEvent) -> void:
	if step == Step.INTRO or get_tree().paused or shared and Party.seat_of(event) != who.seat:
		return
	if event.is_action_pressed("pause"):
		stop()
	elif step == Step.AIM and event.is_action_pressed("bait"):
		if shared:
			_next_bait()
		else:
			BaitMenu.open(self)
	elif step == Step.AIM and event.is_action_pressed("quests"):
		FishLesson.open(self)
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or Pad.face_button(event) == JOY_BUTTON_A:
		if _angel >= 0.0 and not _padded() and _mouse.distance_to(_angel_at()) < 52.0:
			_catch_angel()
		elif step == Step.AIM:
			_cast(_landing(_pointer()))
		elif step == Step.LEAP:
			_fire(_pointer())
		elif step == Step.PRIZE:
			_card.press()
	elif shared and step == Step.PRIZE and event.is_action_pressed("ui_accept"):
		_card.press()
	elif _angel >= 0.0 and Pad.face_button(event) == JOY_BUTTON_Y:
		# À la manette le viseur suit le poisson : Y attrape le cœur, tant qu'il est au milieu.
		if absf(_angel - 0.5) < 0.2:
			_catch_angel()
	else:
		return
	get_viewport().set_input_as_handled()


func _hand() -> Vector3:
	return who.global_position + Vector3.UP * 0.95 + ahead * 0.4


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 0.5)
	eye.h_offset = randf_range(-_shake, _shake) if Game.motion else 0.0
	_cross.position = _pointer()
	_ink.queue_redraw()
	if is_instance_valid(_sign):
		_sign.position = _screen(bait)
	_danger.material.set_shader_parameter("strength", move_toward(_danger.material.get_shader_parameter("strength"), 1.0 if tries == 0 and step in [Step.DIVE, Step.LEAP] else 0.0, delta * 3.0))
	if _freeze > 0.0:
		_freeze -= delta
		return
	if _angel >= 0.0:
		_angel += delta / ANGEL_TIME
		if _angel > 1.0 or not step in [Step.DIVE, Step.LEAP]:
			_angel = -1.0
	if step != Step.INTRO:
		# La caméra se penche doucement vers ce qui se passe.
		var near := step in [Step.COME, Step.BITE, Step.DIVE, Step.LEAP]
		var rest: Vector3 = who.global_position + ahead * 6.0
		# Et recule quand la bête est rare : elle court bien plus loin.
		var fight := step in [Step.BITE, Step.DIVE, Step.LEAP]
		eye.fov = lerpf(eye.fov, RANKS[rank].fov if fight else 48.0, minf(1.0, delta * (4.0 if fight else 2.2)))
		var look := _far if fight and RANKS[rank].roam else _home.looking_at(rest.lerp(bait, 0.45) if near else rest, Vector3.UP)
		eye.global_transform = eye.global_transform.interpolate_with(look, minf(1.0, delta * (4.0 if fight else 2.5)))
	match step:
		Step.WAIT, Step.COME:
			_clock += delta
			_soak()
			for i in _shoal.size():
				var far := _swim(_shoal[i], delta, i == 0 and step == Step.COME)
				if i > 0:
					continue
				if step == Step.WAIT and far < 2.7 and _clock > 2.0 and randf() < delta * 1.6 or _clock > SINK * 0.72:
					step = Step.COME
				if step == Step.COME and far < 0.45:
					_bite()
		Step.BITE:
			_clock -= delta
			# On devine sa vraie taille sous la surface.
			(_shadow.mesh as PlaneMesh).size = (_shadow.mesh as PlaneMesh).size.lerp(Vector2.ONE * _long * 1.35, minf(1.0, delta * 6.0))
			_shadow.rotation.y += delta * 9.0
			if _clock <= 0.0:
				_dive()
		Step.DIVE:
			_clock -= delta
			var gap := ((_decoy if _clock > _wait * 0.5 else _from) - _shadow.position) * Vector3(1, 0, 1)
			var heading := gap if gap.length() > 0.6 else _to - _from
			_shadow.position += gap * minf(1.0, delta * 8.0)
			_shadow.rotation.y = lerp_angle(_shadow.rotation.y, atan2(-heading.z, heading.x), minf(1.0, delta * 12.0))
			if _clock <= 0.0:
				_leap()
		Step.LEAP:
			if feint and _clock < BLUFF and _clock + delta >= BLUFF:
				Music.cue(190, 0.7)
			_clock += delta
			var t := _clock / (_beat * 2.0)
			_hurt = move_toward(_hurt, 0.0, delta * 2.0)
			_face(_body, _arc(t), _screen(_arc(t + 0.04)) - _screen(_arc(t)), _long * (1.0 + 0.18 * _hurt), sin(_hurt * 14.0) * 0.4 * _hurt)
			if t >= 1.0:
				_fall()
	if step in [Step.BITE, Step.DIVE, Step.LEAP]:
		_scatter(delta)
	if _glints:
		_glints.visible = step == Step.LEAP and _body != null
		if _glints.visible:
			_glints.position = _screen(_body.global_position)
			_glints.spread = Vector2(1.25, 0.8) * _ring()
	_hold()
	_refresh()


## L'appât s'enfonce en se balançant.
func _soak() -> void:
	var t := clampf(_clock / SINK, 0.0, 1.0)
	_bait.material_override.set_shader_parameter("sink", t)
	var sway := sin(_clock * 2.4)
	_face(_bait, bait + Vector3(0, -0.15, 0) + eye.global_basis.x * sway * 0.12, Vector2.RIGHT, 0.85 * (1.0 - 0.4 * t), sway * 0.3)


## Les autres filent dès que ça mord.
func _scatter(delta: float) -> void:
	for one in _shoal.slice(1):
		_swim(one, delta, false, true)
		if one.seen <= 0.0:
			one.node.queue_free()
			_shoal.erase(one)


## Le bond : il jaillit, plane un instant au sommet, puis retombe d'un coup. Le sommet tombe pile
## quand les cercles se touchent, et le bond ne dure pas plus longtemps pour autant.
func _arc(t: float) -> Vector3:
	var u := clampf(t, 0.0, 1.0) * 2.0 - 1.0
	var side := 0.5 + 0.5 * (0.7 * u + 0.3 * u * u * u)
	return _from.lerp(_to, side) + Vector3.UP * (1.0 - pow(absf(u), 2.5)) * (1.35 + _long * 0.18 + 0.06 * _from.distance_to(_to)) * _high


## Tourne un dessin vers la caméra, le museau dans la direction « way » de l'écran.
func _face(body: Node3D, at: Vector3, way: Vector2, long: float, twist := 0.0) -> void:
	face(eye, body, at, way, long, twist)


static func face(from: Camera3D, body: Node3D, at: Vector3, way: Vector2, long: float, twist := 0.0) -> void:
	var left := way.x < 0.0
	var turn := -atan2(way.y, absf(way.x)) + twist
	var flat := Basis(Vector3.BACK, -turn if left else turn) * Basis.from_scale(Vector3(-long if left else long, long, long))
	body.global_transform = Transform3D(from.global_basis * flat, at)
	if body.has_node("Ghost"):
		body.get_node("Ghost").global_transform = Transform3D(flat, at)


## L'arme tenue à deux pattes contre le flanc droit, à la hauteur des pattes et non de la tête.
func _hold() -> void:
	var player: CharacterBody3D = who
	var aim := bait if step in [Step.CAST, Step.WAIT, Step.COME, Step.BITE, Step.DIVE] else _body.global_position if step == Step.LEAP and _body else _water_under(_pointer())
	var flat := ((eye.global_position if step == Step.PRIZE else aim) - player.global_position) * Vector3(1, 0, 1)
	if flat.length() < 0.2:
		return
	flat = flat.normalized()
	player.model.rotation.y = lerp_angle(player.model.rotation.y, atan2(-flat.x, -flat.z), 0.2)
	var front: Vector3 = -player.model.global_basis.z.normalized()
	var at: Vector3 = player.global_position + Vector3.UP * GRIP.y + front * GRIP.z + front.cross(Vector3.UP) * GRIP.x
	# Le canon suit la cible sans jamais se dresser devant la tête.
	var tilt := clampf(asin(clampf((aim - at).normalized().y, -1.0, 1.0)), -0.3, 0.3)
	var way := front * cos(tilt) + Vector3.UP * sin(tilt)
	# Canon le long de -Y, dessus vers -Z (voir Weapons).
	var side := way.cross(Vector3.UP).normalized()
	_gun.global_transform = Transform3D(Basis(side, -way, -side.cross(way)).orthonormalized().scaled(Vector3.ONE * _gun_size), at)


# --- Affichage -------------------------------------------------------------------------------------

func _judge(copy: String, tint: Color, long := 0.6) -> void:
	_verdict.text = copy
	_verdict.add_theme_color_override("font_color", tint)
	_verdict.pivot_offset = _verdict.size / 2.0
	_verdict.modulate.a = 1.0
	Ink.pop(_verdict)
	var tw := _verdict.create_tween()
	tw.tween_interval(long)
	tw.tween_property(_verdict, "modulate:a", 0.0, 0.25)


func _refresh() -> void:
	_cross.visible = step in [Step.DIVE, Step.LEAP]
	_swap.visible = step == Step.AIM
	_swap.text = Ink.key("bait", "Choisir l'appât" if not shared else "Changer d'appât", _padded())
	# À plusieurs, l'eau d'abord : la touche marche toujours, on ne l'affiche plus.
	_how.visible = _swap.visible and not shared
	_ember.visible = _swap.visible and kit.flame > 0
	_ember.text = "Arme brûlante : encore %d prise%s" % [kit.flame, "s" if kit.flame > 1 else ""]
	_how.text = Ink.key("quests", "Comment pêcher ?", _padded())
	_life.visible = step in [Step.DIVE, Step.LEAP]
	# Dans un quart d'écran, pas de place pour les deux.
	_tin.visible = not shared or not (_life.visible or step == Step.PRIZE)
	if not _life.visible:
		return
	var title: String = FishDB.get_fish(FishDB.index_of(fish.id)).name if _leapt and _met() else "???"
	_life.show_state(title, hp / _full(), Color("d9705f") if _raging else RANKS[rank].color.darkened(0.08), tries > 0)


## Déjà dans le Fishodex ? Sinon, son nom reste un mystère tant qu'on ne l'a pas attrapé.
func _met() -> bool:
	return Game.unlocked[FishDB.index_of(fish.id)]


func _ring() -> float:
	return clampf(_screen(_body.global_position).distance_to(_screen(_body.global_position + eye.global_basis.x * _long)) * 0.52, 46.0, 120.0)


func _paint() -> void:
	if _angel >= 0.0:
		var art := Vector2(45, 30) * TEXEL
		var flap: int = [0, 1, 2, 1][int(_angel * ANGEL_TIME * 9.0) % 4]
		_ink.draw_texture_rect_region(ANGEL, Rect2((_angel_at() - art / 2.0).snappedf(TEXEL), art), Rect2(flap * 45, 0, 45, 30))
		if _padded():
			# Le bouton Y de la manette, au-dessus de lui.
			var at := _angel_at() - Vector2(0, 62)
			_ink.draw_circle(at, 21.0, Gauge.EDGE)
			_ink.draw_circle(at, 15.0, Ink.PAD_COLORS[JOY_BUTTON_Y] if Pad.kind() == Pad.Kind.XBOX else Color("3b3d4c"))
	if step == Step.AIM:
		# Une cible au crayon, posée à plat sur l'eau.
		var at := _screen(_landing(_pointer()))
		_ink.draw_set_transform(at, 0.0, Vector2(1.0, 0.55))
		sketch(_ink, Vector2.ZERO, 45.0 + 3.0 * sin(Time.get_ticks_msec() * 0.006), Ink.PAPER, 6.0)
		for i in 4:
			var way := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
			_ink.draw_line(way * 12.0, way * 24.0, Gauge.EDGE, 13.0)
			_ink.draw_line(way * 13.0, way * 23.0, Ink.PAPER, 6.0)
		_ink.draw_set_transform(Vector2.ZERO)
	elif step == Step.LEAP and _body and not _fired:
		var at := _screen(_body.global_position)
		var goal := _ring()
		if feint and _clock > BLUFF:
			crossed(_ink, at, goal)
		else:
			closing(_ink, at, goal, (_beat - _clock) / _beat, absf(_clock - _beat) <= _slack())


## La cible barrée d'une feinte. Rouge et barrée : la forme le dit aussi à qui distingue mal les couleurs.
static func crossed(on: CanvasItem, at: Vector2, goal: float) -> void:
	sketch(on, at, goal, Color("ff4b3e"), 12.0)
	var slash := Vector2(goal, goal) * 0.707
	on.draw_line(at - slash, at + slash, Gauge.EDGE, 19.0)
	on.draw_line(at - slash * 0.98, at + slash * 0.98, Color("ff4b3e"), 11.0)


## La cible d'un bond : le cercle clair se referme ; il touche le doré au bon moment. « left » : ce qu'il reste, de 1 à 0.
static func closing(on: CanvasItem, at: Vector2, goal: float, left: float, close: bool) -> void:
	sketch(on, at, goal, Ink.GOLD, 12.0 if close else 9.0)
	var r := maxf(9.0, goal * (1.0 + left * 1.9))
	var tint := Color("7df0dc") if close else Ink.PAPER
	sketch(on, at, r, tint, 6.0)
	# Quatre pointes tournées vers le poisson, qui avancent avec lui.
	for i in 4:
		var way := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
		var tip := at + way * (r - 3.0)
		var side := way.orthogonal() * 10.0
		on.draw_colored_polygon(PackedVector2Array([tip - way * 5.0, tip + way * 18.0 + side * 1.5, tip + way * 18.0 - side * 1.5]), Gauge.EDGE)
		on.draw_colored_polygon(PackedVector2Array([tip, tip + way * 14.0 + side, tip + way * 14.0 - side]), tint)


## Cercle au crayon : le trait tremble un peu, redessiné six fois par seconde, et son bas est ombré.
static func sketch(on: CanvasItem, at: Vector2, r: float, tint: Color, wide: float) -> void:
	var take := floorf(Time.get_ticks_msec() * 0.006) if Game.motion else 0.0
	var line := PackedVector2Array()
	for i in 41:
		var a := i * TAU / 40.0
		line.append(at + Vector2.from_angle(a) * (r + 1.6 * sin(a * 3.0 + take * 2.1) + 1.1 * sin(a * 5.0 - take * 3.7)))
	on.draw_polyline(line, Gauge.EDGE, wide + 8.0)
	on.draw_polyline(line, tint, wide)
	on.draw_polyline(line.slice(1, 20), tint.darkened(0.22), wide)
