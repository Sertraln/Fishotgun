extends CanvasLayer
## Console de triche cachée. S'ouvre avec le code ↑ ↑ ↓ ↓ ← → ← → B A
## (ou Ctrl + Maj + V). « aide » liste les commandes.

const CODE := [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]
const SKINS := {
	"lapin": "res://assets/models/player_rounded.glb",
	"ancien": "res://assets/models/player.glb",
	"marchand": "res://assets/models/Shopkeeper_rounded.glb",
	"marchand_ancien": "res://assets/models/Shopkeeper.glb",
}
const HELP := """Commandes :
  fishodex            complète le Fishodex
  ecailles <n>        donne n \ue000 (10000 par défaut)
  tirs <n>            donne n munitions (100 par défaut)
  speciales <n>       donne n munitions spéciales
  jour / nuit         midi ou 22 h
  heure <h>           règle l'heure (0 à 24)
  modele <nom>        lapin, ancien, marchand, marchand_ancien
  trouvailles         débloque toutes les trouvailles
  meteo <pluie|beau>  lance une averse ou ramène le soleil
  vitesse             enlève ou remet la limite de vitesse du bhop
  fin                 lance la scène de fin
  armes <n>           toutes les armes au niveau n (1 à 7)
  poisson <mutation> <taille>  shiny, golden, celestial ou normal ; taille en multiple (3 = x3)
  aide                cette liste      •      Échap pour fermer"""

var world: Node3D
var panel: PanelContainer
var log_label: Label
var field: LineEdit
var hint: Label
const COMMANDS := ["aide", "fishodex", "ecailles", "tirs", "speciales", "jour", "nuit", "heure", "modele", "trouvailles", "armes", "poisson", "vitesse", "meteo", "fin"]
var _typed: Array[int] = []
var _was_paused := false


func _init(w: Node3D) -> void:
	world = w


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.04, 0.06, 0.92)
	st.border_color = Color("59efd4")
	st.set_border_width_all(2)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	panel.anchor_right = 1.0
	panel.offset_bottom = 330
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	log_label = Label.new()
	log_label.custom_minimum_size.y = 250
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	log_label.add_theme_color_override("font_color", Color("b9ffe9"))
	log_label.add_theme_font_size_override("font_size", 15)
	log_label.clip_text = true
	col.add_child(log_label)
	field = LineEdit.new()
	field.placeholder_text = "> commande (aide pour la liste)"
	field.add_theme_font_size_override("font_size", 18)
	field.text_submitted.connect(_run)
	field.text_changed.connect(_suggest)
	field.gui_input.connect(_on_field_key)
	col.add_child(field)
	hint = Label.new()
	hint.add_theme_color_override("font_color", Color("7fb8a8"))
	hint.add_theme_font_size_override("font_size", 14)
	col.add_child(hint)
	panel.hide()
	_print("Console de triche. Tape « aide ».")


func _input(event: InputEvent) -> void:
	if panel.visible and Pad.face_button(event) == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_toggle(false)
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if panel.visible:
		if key == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_toggle(false)
		return
	if key == KEY_V and event.ctrl_pressed and event.shift_pressed:
		get_viewport().set_input_as_handled()
		_toggle(true)
		return
	_typed.append(key)
	if _typed.size() > CODE.size():
		_typed.pop_front()
	if _typed == CODE:
		_typed.clear()
		_toggle(true)


func _toggle(on: bool) -> void:
	if on == panel.visible:
		return
	panel.visible = on
	if on:
		_was_paused = get_tree().paused
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Music.cue(880, 1.5)
		field.grab_focus()
	else:
		field.release_focus()
		get_tree().paused = _was_paused
		if not _was_paused and not world.preview:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Commandes qui commencent par ce qui est tapé (ou qui le contiennent).
func _matches(text: String) -> Array:
	var words := text.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return []
	var start := words[0]
	if words.size() > 1 or text.ends_with(" "):
		if start == "modele":
			var rest := words[1] if words.size() > 1 else ""
			return SKINS.keys().filter(func(k: String): return k.begins_with(rest)).map(func(k): return "modele " + k)
		return []
	var found := COMMANDS.filter(func(c: String): return c.begins_with(start))
	if found.is_empty():
		found = COMMANDS.filter(func(c: String): return start in c)
	return found


func _suggest(text: String) -> void:
	var found := _matches(text)
	hint.text = ("Tab : " + "   ".join(found)) if not found.is_empty() else ""


## Tab complète avec la première suggestion au lieu de changer de champ.
func _on_field_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		field.accept_event()
		var found := _matches(field.text)
		if not found.is_empty():
			field.text = found[0] + ("" if found[0].begins_with("modele ") else " ")
			field.caret_column = field.text.length()
			_suggest(field.text)


func _print(line: String) -> void:
	var lines := (log_label.text + "\n" + line).split("\n")
	log_label.text = "\n".join(lines.slice(maxi(0, lines.size() - 14)))


func _run(text: String) -> void:
	field.clear()
	hint.text = ""
	# Le curseur reste dans le champ pour enchaîner les commandes.
	field.call_deferred("grab_focus")
	field.call_deferred("edit")
	var words := text.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return
	_print("> " + text)
	var arg := words[1] if words.size() > 1 else ""
	match words[0]:
		"aide", "help":
			_print(HELP)
		"fishodex":
			for i in FishDB.count():
				if not Game.unlocked[i]:
					Game.unlocked[i] = true
					Game.totals[FishDB.get_fish(i).id] = maxi(1, int(Game.totals.get(FishDB.get_fish(i).id, 0)))
			Game.save()
			_print("Fishodex complet (24/24).")
		"ecailles", "écailles":
			var n := int(arg) if arg.is_valid_int() else 10000
			Game.scales = maxi(0, Game.scales + n)
			Game.save()
			_print("+%d \ue000 (total %d)." % [n, Game.scales])
		"tirs":
			Game.ammo += int(arg) if arg.is_valid_int() else 100
			Game.save()
			_print("Munitions : %d." % Game.ammo)
		"speciales", "spéciales":
			Game.specials += int(arg) if arg.is_valid_int() else 20
			Game.save()
			_print("Munitions spéciales : %d." % Game.specials)
		"meteo", "météo":
			if arg == "pluie":
				Game.set_weather("pluie", -1.0, float(words[2]) if words.size() > 2 and words[2].is_valid_float() else 2.5)
				Game.save()
				_print("Averse pour %.1f h de jeu." % Game.rain_hours)
			elif arg in ["beau", "soleil"]:
				Game.set_weather("beau")
				Game.save()
				_print("Le soleil revient.")
			else:
				_print("Usage : meteo pluie [heures]  ou  meteo beau")
		"jour":
			Game.time_of_day = 12.0
			_print("Il est midi.")
		"nuit":
			Game.time_of_day = 22.0
			_print("Il est 22 h.")
		"heure":
			if arg.is_valid_float():
				Game.time_of_day = fposmod(float(arg), 24.0)
				_print("Il est %02d h %02d." % [int(Game.time_of_day), int(fmod(Game.time_of_day, 1.0) * 60.0)])
			else:
				_print("Usage : heure 18.5")
		"modele", "modèle":
			if SKINS.has(arg):
				world.player.set_skin(SKINS[arg])
				_print("Modèle : %s." % arg)
			else:
				_print("Modèles : " + ", ".join(SKINS.keys()))
		"trouvailles":
			for entry in preload("res://scripts/curios.gd").LIST:
				Game.curios[entry.id] = true
			Game.save()
			_print("Toutes les trouvailles sont dans le carnet.")
		"armes":
			var n := clampi(int(arg) if arg.is_valid_int() else Weapons.MAX_LEVEL, 1, Weapons.MAX_LEVEL)
			for id in Weapons.LIST:
				Game.arms[id] = n
			Game.save()
			_print("Quatre armes au niveau %d." % n)
		"poisson":
			if Game.bag_full():
				_print("Le sac est plein.")
				return
			var i := randi() % FishDB.count()
			var size := maxf(0.1, float(words[2])) if words.size() > 2 and words[2].is_valid_float() else FishDB.roll_size()
			Game.add_fish(i, -1, maxi(1, roundi(FishDB.get_fish(i).cm * size)), maxi(0, ["normal", "shiny", "golden", "celestial"].find(arg)))
			_print("%s, %d cm." % [FishDB.get_fish(i).name, Game.bag.back().cm])
		"vitesse":
			Game.speed_cap = not Game.speed_cap
			_print("Limite de vitesse : %s." % ("remise (15,5 m/s)" if Game.speed_cap else "enlevée"))
		"fin":
			_toggle(false)
			_was_paused = false
			world.play_ending()
		_:
			_print("Commande inconnue. Tape « aide ».")
	Game.changed.emit()
