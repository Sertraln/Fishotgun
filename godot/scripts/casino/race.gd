extends CasinoTable
## Course de poissons : quatre poissons, un pari sur le gagnant, mise libre.
## Chaque poisson a une chance sur quatre ; un gagnant rapporte 3,6 fois la mise
## (soit 90 % des mises rendues en moyenne).

const RUNNERS := [
	{"id": "sardine", "name": "Sardinette"},
	{"id": "poisson_clown", "name": "Clownou"},
	{"id": "crabe", "name": "Pince-Mi"},
	{"id": "requin_blanc", "name": "Mâchoire"},
]
const PAYOUT := 3.6
const TRACK := 608.0
## Largeur de la colonne des noms, à gauche des couloirs.
const NAMES := 182.0

var lanes: Array[TextureRect] = []
var pick := 0
var _seats: Array[Button] = []


func _ready() -> void:
	super._ready()
	header("Course de poissons", "Choisis ton poisson : s'il arrive premier, tu gagnes.")
	var track := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("2f7fa4")
	st.set_corner_radius_all(18)
	st.set_border_width_all(6)
	st.border_color = Color("ffcd68")
	st.set_content_margin_all(12)
	track.add_theme_stylebox_override("panel", st)
	body.add_child(track)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	track.add_child(rows)
	for i in RUNNERS.size():
		# Tout le couloir est un bouton : on parie en cliquant sur son poisson.
		var lane := Button.new()
		lane.custom_minimum_size = Vector2(NAMES + TRACK + 150, 74)
		lane.text = "  " + RUNNERS[i].name
		lane.alignment = HORIZONTAL_ALIGNMENT_LEFT
		lane.add_theme_font_size_override("font_size", 23)
		lane.add_theme_stylebox_override("focus", Ink.focus_box())
		lane.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		lane.pressed.connect(choose.bind(i))
		lane.draw.connect(func():
			for k in 6:
				lane.draw_rect(Rect2(NAMES + TRACK + 122 + 8 * (k % 2), 4 + 11 * k, 8, 11), Color.WHITE)
				lane.draw_rect(Rect2(NAMES + TRACK + 130 - 8 * (k % 2), 4 + 11 * k, 8, 11), Ink.DARK))
		rows.add_child(lane)
		_seats.append(lane)
		var runner := TextureRect.new()
		runner.texture = fish(RUNNERS[i].id)
		runner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		runner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		runner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		runner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lane.add_child(runner)
		runner.size = Vector2(116, 62)
		runner.position = Vector2(NAMES, 6)
		lanes.append(runner)
	bet_bar("Départ !")
	choose(0)


## Le couloir choisi est doré, les autres sont de la couleur de l'eau.
func choose(i: int) -> void:
	if busy:
		return
	pick = i
	for k in _seats.size():
		var mine := k == pick
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			_seats[k].add_theme_stylebox_override(state, Ink.box(Ink.GOLD if mine else Color("4a9cc0") if state == "hover" else Color("2f7fa4"), Color("ffe14d") if mine else Color("256885"), 3, 0))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			_seats[k].add_theme_color_override(state, Ink.DARK if mine else Color.WHITE)
	say_promise()


func promise() -> String:
	return "Si %s arrive premier :  +%s \ue000" % [RUNNERS[pick].name, Ink.short(roundi(stake * PAYOUT) - stake)]


func play() -> void:
	race()


func race() -> void:
	if not take_stake():
		return
	Music.sfx("lever")
	info.text = "Et c'est parti !"
	var winner := randi() % RUNNERS.size()
	# Allure de chaque poisson : le gagnant franchit la ligne en premier.
	var finish: Array[float] = []
	for i in RUNNERS.size():
		finish.append(4.0 if i == winner else randf_range(4.4, 5.4))
	for f in lanes:
		f.position.x = NAMES
	var t := 0.0
	var done := false
	while not done:
		await get_tree().process_frame
		t += get_process_delta_time()
		done = true
		for i in lanes.size():
			var k := clampf(t / finish[i], 0.0, 1.0)
			# Petits à-coups pour que la course reste incertaine.
			var wobble := 0.05 * sin(t * (3.0 + i) + i * 1.7) * (1.0 - k) * k * 4.0
			lanes[i].position.x = NAMES + clampf(k + wobble, 0.0, 1.0) * TRACK
			lanes[i].position.y = 6 + 3 * sin(t * 14.0 + i)
			if t < finish[i]:
				done = false
		if t > finish[winner] and info.text == "Et c'est parti !":
			info.text = "%s gagne !" % RUNNERS[winner].name
	var win := roundi(stake * PAYOUT) if pick == winner else 0
	settle(win, "%s arrive premier !" % RUNNERS[winner].name)
