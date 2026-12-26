class_name WorldMap
extends Control
## La grande carte (touche M) : tout le pays, dans un cadre de rondins presque plein écran. On la tire à la
## souris, la molette zoome, et un clic sur un lieu ouvre sa fiche, d'où l'on se fait guider.
## À la manette : le stick déplace, les gâchettes zooment, A désigne ce qui est sous la mire.

signal left
## Retour aux pages du carnet.
signal turned

const EDGE := 26.0
const Chart := preload("res://scripts/lake_map.gd")

var chart: Control
var _card: Panel
var _name: Label
var _note: Label
var _go: Button
var _place := {}
var _aim: Control


func open(explorer: CharacterBody3D, marker: Node3D, outside: Variant) -> void:
	# La page du carnet est centrée : la carte, elle, prend tout l'écran.
	var all := get_viewport_rect().size
	Ink.place(self, (1020 - all.x) / 2.0, (604 - all.y) / 2.0, all.x, all.y)
	chart = Chart.new()
	# Les nuages d'une région vont se lever : ce qu'ils cachent est déjà dessous.
	for lake: int in FishDB.SHROUDS:
		if not Game.discovered.get(lake, true):
			chart.parting = FishDB.SHROUDS[lake]
	add_child(chart)
	Ink.place(chart, EDGE + 14, EDGE + 14, all.x - EDGE * 2 - 28, all.y - EDGE * 2 - 28)
	chart.mouse_filter = MOUSE_FILTER_STOP
	chart.zoom = 1.35
	chart.follow(explorer, marker, outside)
	chart.scale_m = chart.size.x / Trails.SPAN * chart.zoom
	chart.focus = chart.player_pos
	chart.pan(Vector2.ZERO)
	chart.picked.connect(_show)
	logs(self, Rect2(EDGE - 12, EDGE - 12, all.x - EDGE * 2 + 24, all.y - EDGE * 2 + 24))
	Ink.place(Ink.scrap(self, EDGE + 30, EDGE + 26, 168, 62), EDGE + 30, EDGE + 26, 168, 62)
	Ink.place(Ink.label(self, "Carte", 32, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER), EDGE + 30, EDGE + 35, 168, 44)
	var side := all.x - EDGE - 30
	Ink.place(Ink.button(self, Ink.key("back", "Fermer"), left.emit, Ink.PAPER, 17), side - 200, EDGE + 28, 200, 49)
	Ink.place(Ink.button(self, "Carnet", turned.emit, Ink.PAPER, 17), side - 350, EDGE + 28, 140, 49)
	var low := all.y - EDGE - 28
	for row: Array in [["+", 104, func(): chart.zoom_by(1.4)], ["-", 49, func(): chart.zoom_by(1.0 / 1.4)]]:
		Ink.place(Ink.button(self, row[0], row[2], Ink.PAPER, 28), side - 52, low - row[1], 52, 49)
	Ink.place(Ink.button(self, "Me retrouver", _find_me, Ink.MINT, 17), side - 230, low - 49, 170, 49)
	var how := Ink.label(self, "[Stick]   Déplacer        [%s / %s]   Zoom        [%s]   Choisir" % [Game.pad_word("LT"), Game.pad_word("RT"), Game.pad_word("A")] if Pad.showing() else "Maintiens et glisse pour te déplacer        Molette : zoom        Clique sur un lieu pour y aller", 16)
	Ink.tag(how)
	how.position = Vector2(EDGE + 64, all.y - EDGE - 60)
	_build_card(all)
	if Pad.showing():
		_aim = Control.new()
		_aim.mouse_filter = MOUSE_FILTER_IGNORE
		_aim.draw.connect(func():
			_aim.draw_arc(Vector2.ZERO, 15.0, 0, TAU, 24, Ink.DARK, 7.0)
			_aim.draw_arc(Vector2.ZERO, 15.0, 0, TAU, 24, Ink.PAPER, 3.0))
		add_child(_aim)
		_aim.position = chart.position + chart.size / 2.0
	Ink.wear(self)
	_part_the_clouds()


## Le cadre de rondins, le même que celui de la minimap.
static func logs(on: Control, at: Rect2) -> void:
	var wood := NinePatchRect.new()
	wood.texture = preload("res://assets/ui/minimap/cadre_rondins.png")
	wood.texture_filter = TEXTURE_FILTER_NEAREST
	wood.draw_center = false
	wood.mouse_filter = MOUSE_FILTER_IGNORE
	for edge in 4:
		wood.set_patch_margin(edge, 19)
	wood.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	wood.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	on.add_child(wood)
	Ink.place(wood, at.position.x, at.position.y, at.size.x / 2.0, at.size.y / 2.0)
	wood.scale = Vector2.ONE * 2.0


func _build_card(all: Vector2) -> void:
	_card = Ink.scrap(self, all.x - EDGE - 492, all.y - EDGE - 222, 396, 128)
	_name = Ink.label(_card, "", 24, Ink.RUST)
	_name.position = Vector2(24, 14)
	_note = Ink.label(_card, "", 15, Ink.INK)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(_note, 24, 48, 348, 40)
	_go = Ink.button(_card, "M'y guider", func():
		_place.go.call()
		left.emit(), Ink.GOLD, 17)
	_go.custom_minimum_size.y = 36
	Ink.place(_go, 226, 80, 146, 36)
	_card.hide()


func _show(place: Dictionary) -> void:
	_place = place
	_card.visible = not place.is_empty()
	if place.is_empty():
		return
	_name.text = place.name
	_note.text = place.note
	# Pendant les premiers pas, la boussole a déjà un but.
	_go.visible = place.go.is_valid() and Quests.first_steps() == Quests.Step.NONE
	Music.cue(520)
	Ink.pop(_card)


func _find_me() -> void:
	var glide := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glide.tween_method(func(at: Vector2):
		chart.focus = at
		chart.pan(Vector2.ZERO), chart.focus, chart.player_pos, 0.35 if Game.motion else 0.01)


## La première fois après être monté au volcan ou à la Banquise : la carte s'y rend, et le vent chasse les nuages.
func _part_the_clouds() -> void:
	var lake: int = FishDB.SHROUDS.find_key(chart.parting) if chart.parting else -1
	if lake < 0:
		return
	# Acquis dès l'ouverture : fermer la carte trop vite ne fait rien perdre.
	Game.discovered[lake] = true
	Game.save()
	await get_tree().create_timer(0.35).timeout
	if Game.motion:
		var glide := create_tween()
		glide.tween_method(func(at: Vector2):
			chart.focus = at
			chart.pan(Vector2.ZERO), chart.focus, Vector2(105, 100) if lake == FishDB.CLOUDED else Vector2(-12, -96), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await glide.finished
	Music.sfx("leaves")
	await chart.lift(chart.parting)
	Music.sfx("catch")


func _process(delta: float) -> void:
	if not Pad.showing():
		return
	var way := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if way.length() > 0.05:
		chart.pan(-way * 620.0 * delta)
	var by := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if absf(by) > 0.1:
		chart.zoom_by(1.0 + by * delta * 1.6)


func _input(event: InputEvent) -> void:
	if Pad.face_button(event) == JOY_BUTTON_A and Pad.hands.spots.is_empty() and not get_viewport().gui_get_focus_owner():
		get_viewport().set_input_as_handled()
		chart.pick(chart.size / 2.0)
		if _go.is_visible_in_tree():
			_go.grab_focus()
