class_name Notes
extends Control
## Les messages du jeu : des parchemins usés, empilés en haut de l'écran, trois au plus.
## Plus il y en a, plus ils s'enroulent vite.

const MOST := 3
const WIDTH := 440.0

## Du plus récent au plus ancien, et le temps de lecture qui reste à chacun.
var _notes: Array[Label] = []
var _left: Array[float] = []
## À plusieurs, le joueur que ça concerne, ou -1 : le message va dans son coin d'écran.
var _for: Array[int] = []
## Donne le coin d'écran d'un joueur (hud.gd).
var spot := Callable()
## Sous la boussole en jeu ; tout en haut ailleurs.
var top := 14.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func add(copy: String, seat := -1) -> void:
	var time := maxf(2.6, copy.length() * 0.055)
	if _notes and _notes[0].text == copy and _for[0] == seat:
		_left[0] = time
		Ink.pop(_notes[0])
		return
	var l := Ink.label(self, copy, 18, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_stylebox_override("normal", parchment())
	_for.push_front(seat)
	var area := _area(seat)
	l.size = Vector2(area.size.x, 0)
	l.pivot_offset = Vector2(area.size.x / 2.0, 30)
	l.position = area.position
	_notes.push_front(l)
	_left.push_front(time)
	if Game.motion:
		# Le parchemin se déroule.
		l.scale.x = 0.15
		l.create_tween().set_ignore_time_scale().tween_property(l, "scale:x", 1.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	while _notes.size() > MOST:
		_drop(MOST)


## Où se déroule le message, et sa largeur.
func _area(seat: int) -> Rect2:
	var pane: Rect2 = spot.call(seat) if spot.is_valid() else Rect2()
	if not pane.has_area():
		return Rect2((get_viewport_rect().size.x - WIDTH) / 2.0, top, WIDTH, 0)
	var wide := minf(WIDTH, pane.size.x - 40.0)
	return Rect2(pane.get_center().x - wide / 2.0, pane.position.y + 88.0, wide, 0)


static func parchment() -> StyleBoxTexture:
	var sheet := Ink.worn(preload("res://assets/ui/carnet/parchemin.png"), Color.WHITE, 11)
	sheet.texture_margin_right = 39
	sheet.texture_margin_top = 21
	sheet.texture_margin_bottom = 24
	sheet.set_content_margin_all(16)
	sheet.content_margin_left = 44
	sheet.content_margin_right = 44
	sheet.content_margin_bottom = 22
	return sheet


func _drop(i: int) -> void:
	var l := _notes[i]
	_notes.remove_at(i)
	_left.remove_at(i)
	_for.remove_at(i)
	var out := l.create_tween().set_ignore_time_scale().set_parallel()
	out.tween_property(l, "modulate:a", 0.0, 0.18)
	if Game.motion:
		out.tween_property(l, "scale:x", 0.15, 0.18).set_ease(Tween.EASE_IN)
	out.chain().tween_callback(l.queue_free)


func _process(delta: float) -> void:
	tick(delta)


## Appelé à part par le mode photo, où le temps du jeu est arrêté.
func tick(delta: float) -> void:
	# Caché par un carnet ou un dialogue, le message attend qu'on puisse le lire.
	if not is_visible_in_tree():
		return
	# Les messages d'un même coin s'empilent.
	var down := {}
	for i in _notes.size():
		var l := _notes[i]
		var area := _area(_for[i])
		var y: float = down.get(area.position, area.position.y)
		l.position = Vector2(area.position.x, lerpf(l.position.y, y, 1.0 - exp(-14.0 * delta)))
		# Le texte ne connaît sa hauteur qu'une fois à sa largeur : on resserre le papier dessus.
		l.size = Vector2(area.size.x, 0)
		down[area.position] = y + l.size.y + 2.0
	for i in range(_notes.size() - 1, -1, -1):
		_left[i] -= delta * (1.0 + 0.6 * (_notes.size() - 1))
		if _left[i] <= 0.0:
			_drop(i)
