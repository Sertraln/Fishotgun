class_name CatchCard
extends Control
## La vignette d'une prise : sa taille d'abord (le compteur part de x1 et s'emballe), puis sa rareté,
## sa mutation, son prix, et le bouton qui la met dans le sac. Rien d'autre.

signal closed

const WIDE := 560.0
const HIGH := 522.0
## Hauteur repliée, tant que la taille n'est pas tombée.
const SHORT := 322.0
const HOLD := 0.45

## {"id", "cm", "mut"} et multiple de la longueur de l'espèce.
var fish := {}
var size_roll := 1.0
## Cran de BaitHunt.RANKS.
var rank := {}
var collect: Button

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
var _facts: Array[Control] = []


static func show_off(parent: Node, prize: Dictionary, roll: float) -> CatchCard:
	var c := CatchCard.new()
	c.fish = prize
	c.size_roll = roll
	c.rank = BaitHunt.RANKS[FishDB.get_fish(FishDB.index_of(prize.id)).rarity]
	parent.add_child(c)
	return c


func _ready() -> void:
	# Au retour d'une partie quittée en pleine prise, le jeu est en pause derrière elle.
	process_mode = PROCESS_MODE_ALWAYS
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
	_art = Ink.sticker(glow, FishDB.image_path(FishDB.index_of(fish.id)), 145, 2, 220)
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
	_fact(_info.name, 29, Ink.RUST, 308)
	_fact(rank.name, 20, rank.color.darkened(0.55), 346)
	_fact("%s%s" % [BagBar.size_text(fish.cm), "      %s, prix x%s" % [mutation.name, str(mutation.value).trim_suffix(".0").replace(".", ",")] if fish.mut else ""], 18, Ink.BLUE, 374)
	_fact("%s \ue000" % Ink.short(Game.price(fish)), 28, Ink.INK, 402)
	collect = Ink.button(_card, "Collecter", press, Ink.GOLD, 22)
	Ink.place(collect, 110, 446, 340, 56)
	collect.focus_mode = FOCUS_NONE if Party.several() and not Game.pending else FOCUS_ALL
	_facts.append(collect)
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
		var unfold := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		unfold.tween_property(_paper, "size:y", HIGH, 0.25)
		unfold.tween_property(_card, "position:y", _rest.y, 0.25)
		Music.cue(790, 1.5)
		for i in _facts.size():
			var f := _facts[i]
			f.show()
			f.modulate.a = 0.0
			f.create_tween().tween_property(f, "modulate:a", 1.0, 0.12).set_delay(0.12 + 0.06 * i)
		# À plusieurs, chacun ferme la sienne avec son bouton : pas de sélection commune (bait_hunt.gd).
		if collect.focus_mode != FOCUS_NONE:
			collect.grab_focus()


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


## Le poisson grossit à l'écran, de moins en moins.
func _grow(now: float) -> void:
	_art.scale = Vector2.ONE * clampf(0.92 * pow(now, 0.45), 0.5, 1.5)


static func _times(v: float) -> String:
	return ("x%.2f" % v).replace(".", ",")


static func _heat(v: float) -> Color:
	return Color("9fc4d8") if v < 0.8 else Ink.PAPER if v < 1.3 else Ink.GOLD if v < 2.0 else Color("ff9a3d") if v < 3.0 else Color("ff6fb5")
