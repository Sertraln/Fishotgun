class_name QuestCard
extends Control
## Une quête sur un bout de parchemin, avec la petite tête du personnage qui dodeline
## d'un coup sec, à gauche, à droite, comme une marionnette. Dans le jeu il s'enroule :
## il n'en reste qu'une ligne, avec le nom et le compte.

const HEAD := 84
## Secondes entre deux à-coups.
const TICK := 0.42
## Hauteur du parchemin enroulé, et du rouleau qui pend au bout.
const ROLLED := 43.0
const ROLL := 12.0
const VIEW := 88

signal resized_live
## De 0, déroulé, à 1, enroulé.
var folded := 0.0
var _full := 0.0
var _paper: Panel
var _inside: Control
var _face: Control
var _count: Label
var _title: Label
var _clock := 0.0


## key : nom de l'action qui l'enroule, ou rien s'il reste ouvert (dans le carnet).
static func make(parent: Node, q: Dictionary, wide: float, key := "") -> QuestCard:
	var c := QuestCard.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var y := 37.0 + 22.0
	var room := wide - HEAD - 30.0
	var hint := Ink.label(c, q.hint, 13, Ink.RUST)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var deep := hint.get_theme_font("font").get_multiline_string_size(q.hint, HORIZONTAL_ALIGNMENT_LEFT, room, 13).y
	var high: float = y + 21.0 * q.goals.size() + (deep + 8.0 if q.hint else 0.0) + 12.0
	high = maxf(high, 92.0)
	c._full = high
	c._paper = Ink.scrap(c, 0, 0, wide, high)
	if q.state == Quests.State.DONE:
		c._paper.modulate = Color(0.86, 0.84, 0.8)
	# Le texte est coupé par le bord du papier pendant qu'il s'enroule.
	var inside := Control.new()
	inside.clip_contents = true
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	c._paper.add_child(inside)
	c._inside = inside
	var who := Ink.label(inside, q.who, 18, q.tint)
	Ink.stroke(who, 7)
	who.position = Vector2(HEAD + 14, 9)
	var state: String = "[%s]" % Game.key_name(key) if key else {Quests.State.OPEN: "À prendre", Quests.State.ACTIVE: "En cours", Quests.State.DONE: "Finie"}[q.state]
	Ink.place(Ink.label(inside, state, 14, Ink.RUST, HORIZONTAL_ALIGNMENT_RIGHT), wide - 130, 13, 112, 20)
	c._title = Ink.label(inside, q.title, 17, Ink.INK)
	c._title.position = Vector2(HEAD + 14, 32)
	var have := 0
	var need := 0
	for goal: Array in q.goals:
		var full: bool = goal[1] == goal[2]
		have += goal[1]
		need += goal[2]
		Ink.label(inside, goal[0], 15, Ink.BLUE if full else Ink.INK).position = Vector2(HEAD + 14, y)
		Ink.place(Ink.label(inside, "%d / %d" % [goal[1], goal[2]], 15, Ink.BLUE if full else Ink.RUST, HORIZONTAL_ALIGNMENT_RIGHT), wide - 100, y, 82, 20)
		y += 21.0
	hint.reparent(inside, false)
	Ink.place(hint, HEAD + 14, y + 2, room, deep + 4.0)
	c._count = Ink.label(inside, "%d / %d" % [have, need], 17, Ink.BLUE if have == need else Ink.INK, HORIZONTAL_ALIGNMENT_RIGHT)
	Ink.place(c._count, wide - 154, 11, 90, 22)
	if key:
		var roll := Control.new()
		roll.name = "Roll"
		roll.mouse_filter = MOUSE_FILTER_IGNORE
		roll.draw.connect(c._draw_roll.bind(roll, wide))
		c.add_child(roll)
	var view := Ink.medal(q.head, VIEW, q.tint)
	c.add_child(view)
	view.pivot_offset = Vector2.ONE * VIEW / 2.0
	c._face = view
	c.pose(0.0)
	return c


## Enroule ou déroule, d'un geste.
func fold(on: bool) -> void:
	if Game.motion:
		create_tween().tween_method(pose, folded, float(on), 0.42).set_trans(Tween.TRANS_BACK if not on else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		pose(float(on))


func pose(t: float) -> void:
	folded = t
	var high := lerpf(_full, ROLLED, t)
	_paper.size.y = high
	_inside.size = _paper.size
	_title.modulate.a = clampf(2.0 - t * 2.0, 0.0, 1.0)
	_count.modulate.a = clampf(t * 2.0 - 1.0, 0.0, 1.0)
	size = Vector2(_paper.size.x, high + (ROLL if has_node("Roll") else 0.0))
	if has_node("Roll"):
		get_node("Roll").position.y = high - ROLL * 0.6
	# Centrée dans la colonne à gauche du texte ; enroulée, elle rapetisse et dépasse du papier.
	_face.position = Vector2((HEAD + 6 - VIEW) / 2.0, lerpf((high - VIEW) / 2.0, -55.0, t))
	resized_live.emit()


## Le bas du parchemin : un rouleau de papier vu de côté, plus épais quand tout est enroulé.
func _draw_roll(on: Control, wide: float) -> void:
	for row: Array in [[0, 3, Color("7a4a2c")], [3, 3, Color("fbf3dc")], [6, 3, Color("e8cf9c")], [9, 3, Color("c79f63")], [12, 3, Color("7a4a2c")]]:
		on.draw_rect(Rect2(-3, row[0], wide + 6, row[1]), row[2])
	for x: float in [-6.0, wide]:
		on.draw_rect(Rect2(x, 0, 6, 15), Color("7a4a2c"))
		on.draw_rect(Rect2(x + 3, 3, 3, 9) if x < 0.0 else Rect2(x, 3, 3, 9), Color("d9b377"))


func _process(delta: float) -> void:
	_clock += delta
	var small := lerpf(1.0, 0.62, folded)
	if not Game.motion:
		_face.scale = Vector2.ONE * small
		return
	# Deux poses et rien entre les deux ; un petit tassement à l'instant du changement.
	var beat := int(_clock / TICK)
	_face.rotation = 0.17 if beat % 2 else -0.17
	_face.scale = (Vector2(1.08, 0.9) if fmod(_clock, TICK) < 0.07 else Vector2.ONE) * small
