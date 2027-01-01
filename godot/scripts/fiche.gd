class_name Fiche
extends CanvasLayer
## La fiche de la boîte à disquettes, écrite par Maman : un titre par ligne, la première lettre en grand et en rouge.
## Chaque disquette vue fait réapparaître la sienne. « faded » : après la mauvaise fin, il ne reste que les grandes lettres.


static func read(host: Node, shown: int, faded := false) -> void:
	var made := Fiche.new()
	made.name = "Fiche"
	made.layer = 44
	host.add_child(made)
	await made._write(shown, faded)
	made.queue_free()


func _write(shown: int, faded: bool) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.06, 0.0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	create_tween().tween_property(shade, "color:a", 0.66, 0.4)
	var room := get_viewport().get_visible_rect().size
	var card := Ink.scrap(self, room.x / 2.0 - 250, room.y / 2.0 - 265, 500, 440, Color("fdf3d8"))
	card.rotation = -0.02
	card.pivot_offset = Vector2(250, 220)
	Ink.place(Ink.label(card, "Pour mes petits", 22, Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 20, 500, 32)
	for i in 6:
		var y := 72.0 + 56.0 * i
		Ink.label(card, str(i + 1), 18, Color("b7a47c")).position = Vector2(40, y + 12)
		var rule := ColorRect.new()
		rule.color = Color("d9c79c")
		card.add_child(rule)
		Ink.place(rule, 72, y + 44, 390, 3)
		# La sixième ligne vient avec la cinquième : un point d'exclamation, et rien d'autre.
		if i >= shown and not (i == 5 and shown == 5):
			continue
		var copy := Textes.field("disquettes.titres", "titre_%d" % (i + 1))
		var big := Ink.label(card, copy.left(1), 40, Color("d8322a"))
		big.position = Vector2(78, y - 8)
		var rest := Ink.label(card, copy.substr(1), 25, Color("4a3a5a"))
		rest.position = Vector2(80 + big.get_theme_font("font").get_string_size(copy.left(1), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x, y + 6)
		if faded:
			create_tween().tween_property(rest, "modulate:a", 0.06, 2.4).set_delay(0.5)
		elif i >= shown - 1:
			# La nouvelle ligne s'écrit devant nous.
			for one: Label in [big, rest]:
				one.modulate.a = 0.0
				create_tween().tween_property(one, "modulate:a", 1.0, 0.35).set_delay(0.7 + (0.5 if i == 5 else 0.0) + (0.25 if one == rest else 0.0))
			if i < 5:
				get_tree().create_timer(0.7).timeout.connect(Music.foley.bind("plume", -4.0, 1.0))
	Ink.pop(card)
	await Dialogue.linger()
