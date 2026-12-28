class_name Loading
extends Control
## L'écran de chargement, sur le noir de l'iris : le logo à sa place de l'accueil, et un lapin qui avance en sautillant
## sur ses propres traces, au fil de ce qui est prêt. Les quatre se relaient, celui de la partie d'abord.

const MARKS := 13
const GAP := 34.0
## Côté d'un gros pixel.
const TEXEL := 4.0
## Durée d'un petit saut, et sa hauteur.
const HOP := 0.34
const HIGH := 22.0
## Le suivant prend sa place tous les tant de sauts, au plus haut du saut.
const RELAY := 3
## Pendant un long travail, une image toutes les tant de millisecondes.
const PACE := 25
const TEAM := ["pruneau", "civet", "terrine", "moutarde"]

var logo: TextureRect
var _trail: Control
var _rabbit: TextureRect
var _heads: Array = []
var _marks: Array[Control] = []
## Où en est le chargement, et le lapin derrière lui, de 0 à 1.
var _goal := 0.0
var _at := 0.0
var _clock := 0.0
## Les sauts déjà commencés.
var _hops := 0
## La dernière image dessinée, en millisecondes.
var _drawn := Time.get_ticks_msec()


func _init(hero: String) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	logo = TextureRect.new()
	logo.texture = load("res://assets/textures/logo_color.png")
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	logo.texture_filter = TEXTURE_FILTER_NEAREST
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(logo)
	logo.anchor_left = 0.5
	logo.anchor_right = 0.5
	var art := logo.texture.get_size() * TEXEL
	logo.offset_left = -art.x / 2.0
	logo.offset_right = art.x / 2.0
	logo.offset_bottom = art.y
	_trail = Control.new()
	_trail.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_trail)
	_trail.anchor_left = 0.5
	_trail.anchor_right = 0.5
	_trail.anchor_top = 1.0
	_trail.anchor_bottom = 1.0
	_trail.offset_top = -150.0
	for i in MARKS:
		var mark := Control.new()
		mark.position = Vector2((i - (MARKS - 1) / 2.0) * GAP, 0)
		# Les deux longues pattes arrière, arrondies, et derrière elles les petites de devant, l'une après l'autre.
		for one: Array in [[0, -4, 5, 3], [-1, -3, 7, 1], [0, 1, 5, 3], [-1, 2, 7, 1], [-5, -3 if i % 2 else 1, 2, 2], [-9, 1 if i % 2 else -3, 2, 2]]:
			var toe := ColorRect.new()
			toe.color = Color("fff4d8")
			toe.mouse_filter = MOUSE_FILTER_IGNORE
			toe.position = Vector2(one[0], one[1]) * TEXEL / 2.0
			toe.size = Vector2(one[2], one[3]) * TEXEL / 2.0
			mark.add_child(toe)
		_trail.add_child(mark)
		_marks.append(mark)
	_rabbit = TextureRect.new()
	var first := maxi(0, TEAM.find(hero))
	_heads = range(TEAM.size()).map(func(i): return load("res://assets/ui/minimap/tete_%s.png" % TEAM[(first + i) % TEAM.size()]))
	_rabbit.texture = _heads[0]
	_rabbit.texture_filter = TEXTURE_FILTER_NEAREST
	_rabbit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rabbit.mouse_filter = MOUSE_FILTER_IGNORE
	_trail.add_child(_rabbit)
	_pose()


func _ready() -> void:
	logo.offset_top = get_viewport_rect().size.y * 0.05
	logo.offset_bottom = logo.offset_top + logo.texture.get_size().y * TEXEL


func reach(share: float) -> void:
	_goal = maxf(_goal, share)


func _process(_delta: float) -> void:
	_run()


func _run() -> void:
	var now := Time.get_ticks_msec()
	# Au plus un dixième de seconde : après un arrêt, il reprend son saut au lieu d'en sauter plusieurs.
	var delta := minf((now - _drawn) / 1000.0, 0.1)
	_drawn = now
	_clock += delta
	# Un ressort à chaque appui, le premier dès le départ ; chaque lapin a sa note.
	if _clock / HOP >= _hops:
		_hops = int(_clock / HOP) + 1
		Music.foley("boing", -9.0, [1.0, 0.89, 1.12, 1.26][_who()] * randf_range(0.97, 1.03))
	# Il ne s'arrête jamais tout à fait : sans nouvelles, il avance à son pas, de plus en plus petit.
	_at = minf(maxf(lerpf(_at, _goal, 1.0 - exp(-3.0 * delta)), _at + 0.11 * (0.62 - _at) * delta), 1.0)
	_pose()


## Le jeu est trop occupé pour animer quoi que ce soit : on dessine l'image suivante d'ici, si la dernière a assez duré.
func breathe() -> void:
	if not is_processing() or Time.get_ticks_msec() - _drawn < PACE:
		return
	_run()
	RenderingServer.force_draw()


## Le lapin du moment : le relais se fait en l'air.
func _who() -> int:
	return int((_clock / HOP + 0.5) / RELAY) % _heads.size()


func _pose() -> void:
	var from: float = _marks[0].position.x
	var x := lerpf(from, -from, _at)
	var up := absf(sin(_clock / HOP * PI)) if Game.motion else 0.0
	_rabbit.texture = _heads[_who()]
	_rabbit.size = _rabbit.texture.get_size() * TEXEL
	_rabbit.position = (Vector2(x - _rabbit.size.x / 2.0, -_rabbit.size.y - 4.0 - HIGH * up) / TEXEL).round() * TEXEL
	for i in MARKS:
		_marks[i].modulate.a = 1.0 if _marks[i].position.x <= x else 0.22


func leave(with_logo: bool) -> void:
	var out := create_tween().set_parallel()
	out.tween_property(_trail, "modulate:a", 0.0, 0.18)
	if with_logo:
		out.tween_property(logo, "modulate:a", 0.0, 0.18)
	await out.finished
	# Il est parti : plus de sauts, ni leur bruit.
	set_process(false)
