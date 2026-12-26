class_name CoopPane
extends Control
## Ce qu'une équipe voit par-dessus son morceau d'écran (split.gd) : sa boussole, sa petite carte et ce qu'elle peut
## faire ici. La première vue garde la boussole et la carte du jeu en solo.

var split: Split
var _index := 0
var _team: Array = []
var _compass: Compass
var _board: Control
var _chart: Control
var _prompts: Array[Label] = []
var _tick := 0.0


func _init(owner_split: Split) -> void:
	split = owner_split
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in Party.MOST:
		var line := Ink.label(self, "", 22, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		Ink.tag(line)
		line.hide()
		_prompts.append(line)


func cover(index: int, team: Array, frame: Rect2) -> void:
	show()
	var hud: CanvasLayer = split.world.hud
	_index = index
	_team = team
	if _index > 0 and not _compass:
		_compass = Compass.new()
		_compass.world = split.world
		add_child(_compass)
		var made: Array = hud.make_board(self)
		_board = made[0]
		_chart = made[1]
	var mine := Rect2(frame.position * size, frame.size * size)
	var needle: Compass = hud.compass if index == 0 else _compass
	needle.who = team[0]
	place(mine, needle, hud.board if index == 0 else _board)
	# Qui pêche a autre chose à regarder.
	needle.visible = hud._overlay and not team[0].fishing
	(hud.board if index == 0 else _board).visible = needle.visible
	if index == 0:
		hud.squeeze(mine.size.x < size.x)
	if index > 0:
		_compass.pin = hud.compass.pin
		_compass.pin_name = hud.compass.pin_name
		_compass.lead = hud.compass.lead
	_tell(mine)


## La boussole au milieu et la carte dans le coin ; côte à côte, et plus petites, dans une moitié de largeur.
static func place(mine: Rect2, needle: Control, board: Control) -> void:
	var narrow := mine.size.x < mine.size.y * 2.2 and mine.size.y < 500.0
	board.scale = Vector2.ONE * (0.5 if narrow else 1.0)
	board.position = Vector2(mine.end.x - (112.0 if narrow else 214.0), mine.position.y + 9.0)
	needle.scale = Vector2.ONE * (0.6 if narrow else 1.0)
	var wide := Compass.WIDE * needle.scale.x
	needle.position = Vector2(board.position.x - wide - 10.0 if narrow else mine.get_center().x - wide / 2.0, mine.position.y + 12.0)


## Ce que chacun peut faire ici. À plusieurs dans la même vue, on dit pour qui.
func _tell(mine: Rect2) -> void:
	# Au-dessus du sac, si la vue descend jusque-là.
	var foot := mine.end.y - (144.0 if mine.end.y > size.y - 4.0 else 58.0)
	for i in Party.MOST:
		var line := _prompts[i]
		var copy: String = split.world.prompts.get(_team[i], "") if i < _team.size() and split.world.hud._overlay else ""
		line.visible = copy != ""
		if copy == "":
			continue
		var seat: int = _team[i].seat
		Ink.button_prompt(line, copy if _team.size() == 1 else copy.replace("[E]", "[E]   P%d  " % (seat + 1)), "interact", Party.padded(seat), Party.pads[seat])
		Ink.place(line, mine.position.x, foot, mine.size.x, 40)
		foot -= 46.0


func _process(delta: float) -> void:
	_tick -= delta
	if _chart and visible and _tick <= 0.0 and not get_tree().paused:
		_tick = 0.055
		_chart.follow(_team[0], split.world.hud.pin)
