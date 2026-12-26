extends Node
## Manette : savoir si on joue à la manette et donner le focus aux menus.
## Dès qu'on touche la manette alors qu'un menu est ouvert sans bouton sélectionné,
## le premier bouton du menu le plus haut reçoit le focus (croix et A pour naviguer).

## Vrai si la dernière action venait de la manette.
var active := false
## La dernière manette touchée : les boutons écrits à l'écran sont dessinés comme les siens.
var last := 0
enum Kind { XBOX, SONY, NINTENDO }
var _kinds := {}
var _shown := 0
## Pour les tests automatiques : fait comme si une manette était branchée.
var forced := false


func connected() -> bool:
	return forced or not Input.get_connected_joypads().is_empty()


## Vrai si l'affichage doit montrer les boutons de la manette : la dernière
## entrée venait de la manette (clavier ou souris repassent en mode clavier).
func showing() -> bool:
	return forced or active


## La marque de cette manette : ce qui est écrit sur ses boutons en dépend.
func kind(device := last) -> Kind:
	if not _kinds.has(device):
		if not device in Input.get_connected_joypads():
			return Kind.XBOX
		var maker := int(Input.get_joy_info(device).get("vendor_id", 0))
		var called := Input.get_joy_name(device).to_lower()
		var says := func(words: Array) -> bool: return words.any(func(word): return word in called)
		_kinds[device] = Kind.SONY if maker == 0x054c or says.call(["ps3", "ps4", "ps5", "playstation", "dualsense", "dualshock", "sony"]) \
			else Kind.NINTENDO if maker == 0x057e or says.call(["nintendo", "switch", "joy-con", "joycon"]) else Kind.XBOX
	return _kinds[device]


func _set_active(on: bool) -> void:
	if active == on:
		return
	active = on
	# Les textes d'aide (HUD, invites, carnet...) changent de boutons tout de suite.
	Game.changed.emit.call_deferred()


## Vrai si c'est nous qui avons caché le curseur (on le rend à la souris).
var hid_cursor := false
var hands: PadHands


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hands = PadHands.new()
	add_child(hands)
	# La main (tools/souris.gd) au-dessus d'un bouton ; elle clique du bout du doigt.
	Input.set_custom_mouse_cursor(preload("res://assets/ui/souris_clic.png"), Input.CURSOR_POINTING_HAND, Vector2(11, 1))
	Input.set_custom_mouse_cursor(preload("res://assets/ui/souris_tire.png"), Input.CURSOR_DRAG, Vector2(20, 20))
	# Manette branchée ou débranchée : les textes d'aide changent de boutons.
	Input.joy_connection_changed.connect(func(id, _on):
		_kinds.erase(id)
		Game.changed.emit.call_deferred())


## À la manette, le curseur de souris n'a rien à faire à l'écran.
func _process(_delta: float) -> void:
	if active and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		hid_cursor = true
	elif not active and hid_cursor:
		hid_cursor = false
		if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		# Les touches écrites à l'écran sont celles de P1 : la manette d'un autre n'y change rien.
		if Party.seat_of(event) == 0:
			if last != event.device:
				last = event.device
				if active and kind(last) != kind(_shown):
					Game.changed.emit.call_deferred()
				_shown = last
			_set_active(true)
		var owner := get_viewport().gui_get_focus_owner()
		if owner == null or not owner.is_visible_in_tree() or (owner is BaseButton and owner.disabled):
			var first := first_button()
			if first:
				first.grab_focus()
				# Le premier appui sert seulement à sélectionner : il n'active pas le bouton.
				if event is InputEventJoypadButton:
					get_viewport().set_input_as_handled()
	elif event is InputEventMouse and event.device == PadHands.HAND:
		return
	elif event is InputEventKey or event is InputEventMouseButton \
			or (event is InputEventMouseMotion and event.relative.length() > 4.0):
		_set_active(false)


## Premier bouton utilisable du calque d'interface le plus haut.
func first_button() -> BaseButton:
	var best: BaseButton = null
	var best_layer := -1000000
	for node in get_tree().root.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if not b.is_visible_in_tree() or b.disabled or b.focus_mode == Control.FOCUS_NONE:
			continue
		var layer := 0
		var canvas := b.get_canvas_layer_node()
		if canvas:
			layer = canvas.layer
		if layer > best_layer:
			best = b
			best_layer = layer
	return best


## Bouton de manette appuyé (A, B, X, Y) ou -1.
static func face_button(event: InputEvent) -> int:
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
		return event.button_index
	return -1
