extends CanvasLayer
## Console de triche cachée. S'ouvre avec le code ↑ ↑ ↓ ↓ ← → ← → B A
## (ou Ctrl + Maj + V). « help » liste les commandes.

const CODE := [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]
const HELP := """Commandes :
  fishodex            complète le Fishodex
  scales <n>          donne n \ue000 (10000 par défaut)
  ammo <n>            donne n munitions (100 par défaut)
  specials <n>        donne n munitions spéciales
  day / night         midi ou 22 h
  time <h>            règle l'heure (0 à 24)
  model <nom>         rabbit, old_rabbit, shopkeeper, old_shopkeeper
  finds               débloque toutes les trouvailles
  weather <rain|sun>  lance une averse ou ramène le soleil
  speed               enlève la limite de vitesse du bhop
  speed reset         remet la vitesse normale
  quest <n>           quête du scarabée : 0 à 3 (2 = pioche, 3 = gué)
  weapons <n>         toutes les armes au niveau n (1 à 7)
  fish <mutation> <taille>  normal, shiny, golden ou celestial ; taille en multiple (3 = x3)
  bait                essaie la nouvelle pêche, ou revient à la normale ; bait 1 à 5 impose la rareté
  ending              lance la scène de fin
  help                cette liste      •      Échap pour fermer"""
## Commandes, et les mots que Tab propose après chacune.
const COMMANDS := {
	"help": [], "fishodex": [], "scales": [], "ammo": [], "specials": [], "day": [], "night": [], "time": [],
	"model": ["rabbit", "old_rabbit", "shopkeeper", "old_shopkeeper"],
	"finds": [], "weather": ["rain", "sun"], "speed": ["reset"], "quest": [], "weapons": [],
	"fish": ["normal", "shiny", "golden", "celestial"], "bait": ["1", "2", "3", "4", "5"], "ending": [],
}
## Lignes gardées à l'écran : la liste de « help » entière, plus la commande tapée.
const LINES := 19

var world: Node3D
var panel: PanelContainer
var log_label: Label
var field: LineEdit
var hint: Label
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
	field.placeholder_text = "> commande (help pour la liste)"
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
	_print("Console de triche. Tape « help ».")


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
		var rest := words[1] if words.size() > 1 else ""
		if words.size() > 2 or (rest != "" and text.ends_with(" ")):
			return []
		return COMMANDS.get(start, []).filter(func(k: String): return k.begins_with(rest)).map(func(k): return start + " " + k)
	var found := COMMANDS.keys().filter(func(c: String): return c.begins_with(start))
	if found.is_empty():
		found = COMMANDS.keys().filter(func(c: String): return start in c)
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
			field.text = found[0] + ("" if " " in found[0] else " ")
			field.caret_column = field.text.length()
			_suggest(field.text)


func _print(line: String) -> void:
	var lines := (log_label.text + "\n" + line).split("\n")
	log_label.text = "\n".join(lines.slice(maxi(0, lines.size() - LINES)))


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
		"help":
			_print(HELP)
		"fishodex":
			for i in FishDB.count():
				if not Game.unlocked[i]:
					Game.unlocked[i] = true
					Game.totals[FishDB.get_fish(i).id] = maxi(1, int(Game.totals.get(FishDB.get_fish(i).id, 0)))
			_print("Fishodex complet (%d/%d)." % [FishDB.count(), FishDB.count()])
		"scales":
			var n := int(arg) if arg.is_valid_int() else 10000
			Game.scales = maxi(0, Game.scales + n)
			_print("+%d \ue000 (total %d)." % [n, Game.scales])
		"ammo":
			Game.ammo += int(arg) if arg.is_valid_int() else 100
			_print("Munitions : %d." % Game.ammo)
		"specials":
			Game.specials += int(arg) if arg.is_valid_int() else 20
			_print("Munitions spéciales : %d." % Game.specials)
		"weather":
			if arg == "rain":
				Game.set_weather("pluie", -1.0, float(words[2]) if words.size() > 2 and words[2].is_valid_float() else 2.5)
				_print("Averse pour %.1f h de jeu." % Game.rain_hours)
			elif arg == "sun":
				Game.set_weather("beau")
				_print("Le soleil revient.")
			else:
				_print("Usage : weather rain [heures]  ou  weather sun")
		"day":
			Game.time_of_day = 12.0
			_print("Il est midi.")
		"night":
			Game.time_of_day = 22.0
			_print("Il est 22 h.")
		"time":
			if arg.is_valid_float():
				Game.time_of_day = fposmod(float(arg), 24.0)
				_print("Il est %02d h %02d." % [int(Game.time_of_day), int(fmod(Game.time_of_day, 1.0) * 60.0)])
			else:
				_print("Usage : time 18.5")
		"model":
			if arg in COMMANDS.model:
				Game.skin = arg
				_print("Modèle : %s." % arg)
			else:
				_print("Modèles : " + ", ".join(COMMANDS.model))
		"finds":
			for entry in preload("res://scripts/curios.gd").LIST:
				Game.curios[entry.id] = true
			_print("Toutes les trouvailles sont dans le carnet.")
		"quest":
			if arg.is_valid_int():
				Game.quest = clampi(int(arg), 0, Game.QUEST_DONE)
				Game.given = {}
				_print("Quête du scarabée : étape %d." % Game.quest)
			else:
				_print("Usage : quest 2")
		"weapons":
			var n := clampi(int(arg) if arg.is_valid_int() else Weapons.MAX_LEVEL, 1, Weapons.MAX_LEVEL)
			for id in Weapons.LIST:
				Game.arms[id] = n
			_print("Quatre armes au niveau %d." % n)
		"fish":
			if Game.bag_full():
				_print("Le sac est plein.")
				return
			var i := randi() % FishDB.count()
			var size := maxf(0.1, float(words[2])) if words.size() > 2 and words[2].is_valid_float() else FishDB.roll_size()
			Game.add_fish(i, -1, maxi(1, roundi(FishDB.get_fish(i).cm * size)), maxi(0, ["normal", "shiny", "golden", "celestial"].find(arg)))
			_print("%s, %d cm." % [FishDB.get_fish(i).name, Game.bag.back().cm])
		"speed":
			if arg == "reset":
				Game.speed_cap = true
				world.player.stop_momentum()
				_print("Vitesse normale (15,5 m/s au plus en enchaînant les sauts).")
			elif arg == "":
				Game.speed_cap = false
				_print("Limite de vitesse enlevée. « speed reset » pour la remettre.")
			else:
				_print("Usage : speed  ou  speed reset")
		"bait":
			BaitHunt.forced = int(arg) - 1 if arg in COMMANDS.bait else -1
			Game.new_fishing = BaitHunt.forced >= 0 or not Game.new_fishing
			_print("Pêche normale." if not Game.new_fishing else "Va au bord de l'eau et appuie sur %s%s." % [Game.key_name("interact"), " : que du %s" % BaitHunt.RANKS[BaitHunt.forced].name.to_lower() if BaitHunt.forced >= 0 else ""])
		"ending":
			_toggle(false)
			_was_paused = false
			world.play_ending()
			return
		_:
			_print("Commande inconnue. Tape « help ».")
	# Tout ce que la console change est gardé pour la partie suivante.
	Game.save()
