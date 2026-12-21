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
const TRACK := 640.0

var lanes: Array[TextureRect] = []
var _race_time := 0.0


func _ready() -> void:
	super._ready()
	header("Course de poissons", "Parie sur le gagnant  •  Gain ×3,6")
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
		var lane := Control.new()
		lane.custom_minimum_size = Vector2(TRACK + 150, 78)
		lane.draw.connect(func():
			lane.draw_line(Vector2(0, 77), Vector2(TRACK + 150, 77), Color(1, 1, 1, 0.25), 2.0)
			lane.draw_line(Vector2(TRACK + 125, 0), Vector2(TRACK + 125, 78), Color.WHITE, 4.0))
		rows.add_child(lane)
		var fish := TextureRect.new()
		fish.texture = load("res://assets/textures/fish/%s.png" % RUNNERS[i].id)
		fish.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fish.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fish.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lane.add_child(fish)
		fish.custom_minimum_size = Vector2(130, 76)
		fish.size = Vector2(130, 76)
		fish.position = Vector2(0, 1)
		lanes.append(fish)
	bet_bar()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	for i in RUNNERS.size():
		var b := play_button(RUNNERS[i].name, 160)
		b.pressed.connect(func(): race(i))
		row.add_child(b)
	footer()
	info.text = "Choisis ta mise, puis ton poisson."


func race(pick: int) -> void:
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
		f.position.x = 0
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
			lanes[i].position.x = clampf(k + wobble, 0.0, 1.0) * TRACK
			lanes[i].position.y = 1 + 3 * sin(t * 14.0 + i)
			if t < finish[i]:
				done = false
		if t > finish[winner] and info.text == "Et c'est parti !":
			info.text = "%s gagne !" % RUNNERS[winner].name
	var win := roundi(stake * PAYOUT) if pick == winner else 0
	var message := "%s gagne  •  " % RUNNERS[winner].name
	message += ("Gagné ! +%d écailles nettes" % (win - stake)) if win > 0 else ("Perdu, −%d écailles" % stake)
	settle(win, message)
