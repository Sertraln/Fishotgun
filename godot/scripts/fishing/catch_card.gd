class_name CatchCard
extends Control
## La vignette d'une prise. On ne connaît pas encore sa taille : le compteur part de x1, s'emballe
## vers le vrai chiffre (x0,5 au plus petit, sans limite en haut), puis se change en centimètres.

signal closed

const WIDE := 560.0
const HIGH := 484.0
## Hauteur repliée, tant que la taille n'est pas tombée.
const SHORT := 322.0
const HOLD := 0.45

## {"id", "cm", "mut"} et multiple de la longueur de l'espèce.
var fish := {}
var size_roll := 1.0
## Cran de BaitHunt.RANKS, et une ligne sur le combat.
var rank := {}
var deed := ""

var _info := {}
var _clock := -0.35
var _spin := 1.0
var _step := 0
var _landed := false
var _told := false
var _done := false
var _card: Control
var _paper: Panel
var _rest := Vector2.ZERO
var _art: TextureRect
var _glints: Glints
var _count: Label
var _rule: Control
var _facts: Array[Control] = []


static func show_off(parent: Node, prize: Dictionary, roll: float, of: Dictionary, about: String) -> CatchCard:
	var c := CatchCard.new()
	c.fish = prize
	c.size_roll = roll
	c.rank = of
	c.deed = about
	parent.add_child(c)
	return c


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_info = FishDB.get_fish(FishDB.index_of(fish.id))
	# Plus la taille est folle, plus le compteur s'emballe longtemps.
	_spin = 0.9 + 0.65 * absf(log(size_roll) / log(2.0))
	_card = Control.new()
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_card)
	_card.size = Vector2(WIDE, HIGH)
	_card.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	_rest = _card.position
	_card.position.y += (HIGH - SHORT) / 2.0
	_paper = Ink.scrap(_card, 0, 0, WIDE, SHORT)
	var glow := ColorRect.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/backdrop.gdshader")
	paint.set_shader_parameter("tint", rank.color.darkened(0.1))
	paint.set_shader_parameter("side", Vector2(510, 246))
	glow.material = paint
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	glow.clip_contents = true
	_paper.add_child(glow)
	Ink.place(glow, 25, 24, 510, 246)
	_rule = Control.new()
	_rule.mouse_filter = MOUSE_FILTER_IGNORE
	glow.add_child(_rule)
	Ink.place(_rule, 0, 0, 510, 246)
	_rule.draw.connect(_draw_rule)
	_art = Ink.sticker(glow, FishDB.image_path(FishDB.index_of(fish.id)), 145, -16, 220)
	_art.pivot_offset = Vector2(110, 110)
	if fish.mut:
		var coat := ShaderMaterial.new()
		coat.shader = preload("res://shaders/fish_skin.gdshader")
		coat.set_shader_parameter("skin", fish.mut)
		_art.material = coat
		_glints = Glints.over(glow, fish.mut, Vector2(255, 94), Vector2(150, 70), 21.0, 3)
	for x: float in [-26.0, WIDE - 82.0]:
		var tape := Ink.sticker(_card, "res://assets/ui/carnet/tape.png", x, -16, 108)
		tape.pivot_offset = Vector2(54, 54)
		tape.rotation = -0.7 if x < 0.0 else 0.7
	_count = Ink.label(_card, "x1,00", 54, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(_count, 14)
	Ink.place(_count, 0, 240, WIDE, 70)
	_count.pivot_offset = Vector2(WIDE / 2.0, 35)
	var mutation: Dictionary = FishDB.MUTATIONS[fish.mut]
	_fact(_info.name + (" " + mutation.name if fish.mut else ""), 29, Ink.RUST, 312)
	_fact(rank.name + ("   •   1 sur %d" % rank.one_in if rank.one_in > 1 else ""), 20, rank.color.darkened(0.55), 350)
	var extra: Array[String] = ["%d \ue000" % Game.price(fish)]
	if not Game.unlocked[FishDB.index_of(fish.id)]:
		extra.append("Nouvelle espèce !")
	elif fish.cm > int(Game.best.get(fish.id, 0)):
		extra.append("Record battu !")
	_fact("   •   ".join(extra), 18, Ink.INK, 378)
	_fact(deed, 15, Ink.BLUE, 404)
	_fact(Ink.key("shoot", "Dans le sac !   (%d / %d)" % [Game.bag.size() + 1, Game.bag_slots]), 18, Ink.RUST, 436)
	for f in _facts:
		f.hide()
	Ink.wear(_card)
	Ink.pop(_card)
	_grow(1.0)


func _fact(copy: String, px: int, tint: Color, y: float) -> void:
	var l := Ink.label(_card, copy, px, tint, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(l, 10, y, WIDE - 20, px + 10)
	_facts.append(l)


## Premier appui : le compteur va droit au résultat. Ensuite : dans le sac.
func press() -> void:
	if _done:
		return
	if not _told:
		_clock = maxf(_clock, _spin)
		return
	_done = true
	Music.sfx("coins")
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_card, "scale", Vector2.ONE * 0.1, 0.22)
	tw.tween_property(_card, "position", Vector2(20, 20), 0.22)
	await tw.finished
	closed.emit()
	queue_free()


func _process(delta: float) -> void:
	_clock += delta
	if _done or _clock < 0.0:
		return
	if _clock < _spin:
		_roll(pow(size_roll, pow(_clock / _spin, 1.9)))
		return
	if not _landed:
		_landed = true
		_grow(size_roll)
		_count.text = _times(size_roll)
		_count.add_theme_color_override("font_color", _heat(size_roll))
		_punch(1.0 + clampf(size_roll * 0.22, 0.2, 0.9))
		if size_roll >= 1.5:
			Music.perfect(clampi(int(size_roll) - 1, 0, 3))
		else:
			Music.cue(520 if size_roll >= 0.8 else 300, 1.25 if size_roll >= 0.8 else 0.7)
		if _glints:
			_glints.burst()
	elif not _told and _clock > _spin + HOLD:
		_told = true
		# Le multiple bascule et montre la vraie longueur.
		var flip := create_tween()
		flip.tween_property(_count, "scale:y", 0.0, 0.09)
		var unfold := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		unfold.tween_property(_paper, "size:y", HIGH, 0.25)
		unfold.tween_property(_card, "position:y", _rest.y, 0.25)
		flip.tween_callback(func():
			_count.text = BagBar.size_text(fish.cm)
			Music.cue(790, 1.5))
		flip.tween_property(_count, "scale:y", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for i in _facts.size():
			var f := _facts[i]
			f.show()
			f.modulate.a = 0.0
			f.create_tween().tween_property(f, "modulate:a", 1.0, 0.12).set_delay(0.12 + 0.06 * i)


## Un cran du compteur : un tic par demi-ton de taille, plus aigu quand il grandit.
func _roll(now: float) -> void:
	_count.text = _times(now)
	_count.add_theme_color_override("font_color", _heat(now))
	_grow(now)
	var step := roundi(log(now) / log(2.0) * 9.0)
	if step == _step:
		return
	_step = step
	Music.cue(roundi(440.0 * pow(2.0, clampi(step, -9, 27) / 12.0)), 1.0)
	_count.scale = Vector2.ONE * 1.12
	if now > 2.0 and Game.motion:
		_card.rotation = randf_range(-0.006, 0.006) * now


func _punch(force: float) -> void:
	_card.rotation = 0.0
	if not Game.motion:
		return
	_count.scale = Vector2.ONE * force
	_count.create_tween().tween_property(_count, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Le poisson grossit à l'écran, de moins en moins : au-delà, c'est la règle qui rétrécit.
func _grow(now: float) -> void:
	_art.scale = Vector2.ONE * clampf(0.82 * pow(now, 0.45), 0.5, 1.5)
	_rule.set_meta("cm", _info.cm * now)
	_rule.queue_redraw()


## Règle sous le poisson, une graduation tous les dix centimètres (cinquante pour les géants).
func _draw_rule() -> void:
	var cm: float = _rule.get_meta("cm", 100.0)
	var wide := 200.0 * _art.scale.x
	var unit := 10.0 if cm < 250.0 else 50.0 if cm < 1200.0 else 100.0
	var from := 255.0 - wide / 2.0
	_rule.draw_rect(Rect2(from - 6, 189, wide + 12, 21), Gauge.EDGE)
	_rule.draw_rect(Rect2(from - 3, 192, wide + 6, 15), Color("f2c65a"))
	for i in int(cm / unit) + 1:
		var x := roundf((from + wide * i * unit / cm) / 3.0) * 3.0
		_rule.draw_rect(Rect2(x, 192, 3, 12 if i % 5 == 0 else 6), Gauge.EDGE)


static func _times(v: float) -> String:
	return ("x%.2f" % v).replace(".", ",")


static func _heat(v: float) -> Color:
	return Color("9fc4d8") if v < 0.8 else Ink.PAPER if v < 1.3 else Ink.GOLD if v < 2.0 else Color("ff9a3d") if v < 3.0 else Color("ff6fb5")
