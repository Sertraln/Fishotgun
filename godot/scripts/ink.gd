class_name Ink
extends RefCounted

const NAVY := Color("24544f")
const DARK := Color("423332")
const BLUE := Color("3e7167")
const PAPER := Color("fff4d8")
const GOLD := Color("ffc66a")
const RED := Color("fb8864")
const MINT := Color("a4e5be")
const MUTED := Color("a4c6ca")
## Encre et papiers du carnet : le reste de l'interface s'y accorde.
const INK := Color("38291f")
const RUST := Color("8f4015")
const CARD := Color("fbf3dc")
const FADED := Color("d8bf8a")
## Marge de papier autour d'un texte flottant : sur les côtés, puis en haut et en bas.
const TAG_PAD := Vector2(26, 11)
const LABEL := preload("res://assets/ui/carnet/label.png")
const SCRAP := preload("res://assets/ui/carnet/scrap.png")

static func box(color: Color, edge := DARK, width := 3, relief := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = edge
	s.set_border_width_all(mini(width,2))
	s.set_corner_radius_all(15)
	s.corner_radius_bottom_right = 20
	s.border_blend = true
	s.shadow_color = Color("38253173")
	s.shadow_size = 3 if relief > 0 else 0
	s.shadow_offset = Vector2(1, relief)
	return s

## Un nombre tel qu'on l'écrit partout : 950, 1K, 12,5K, 3,2M. Arrondi vers le bas, pour ne jamais annoncer plus qu'on n'a.
static func short(n: int) -> String:
	for step: Array in [[1000000000, "Md"], [1000000, "M"], [1000, "K"]]:
		if absi(n) >= step[0]:
			var whole: int = absi(n) / step[0]
			# Trois chiffres en tout.
			var fine := 100 if whole < 10 else 10 if whole < 100 else 1
			var copy := str(floorf(absi(n) * float(fine) / step[0]) / fine).trim_suffix(".0").replace(".", ",")
			return ("-" if n < 0 else "") + copy + step[1]
	return str(n)

static func label(parent: Node, copy: String, px := 22, color := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = copy
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func stroke(l: Label, width := 6) -> void:
	l.add_theme_color_override("font_outline_color", DARK)
	l.add_theme_constant_override("outline_size", width)

static func style(b: Button, color := PAPER, px := 23) -> void:
	b.add_theme_font_size_override("font_size", px)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, DARK)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_stylebox_override("normal", box(color))
	b.add_theme_stylebox_override("hover", box(MINT))
	b.add_theme_stylebox_override("pressed", box(RED, DARK, 3, 0))
	b.add_theme_stylebox_override("disabled", box(BLUE, DARK, 2, 0))
	b.add_theme_stylebox_override("focus", focus_box())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): Music.cue(430))

## Contour jaune vif du bouton sélectionné (manette ou Tab), bien visible sur le papier
## et sur les bordures marron des boutons.
static func focus_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = Color("ffe14d")
	s.set_border_width_all(4)
	s.set_corner_radius_all(17)
	s.set_expand_margin_all(3)
	return s

static func button(parent: Node, copy: String, cb: Callable, color := PAPER, px := 23) -> Button:
	var b := Button.new()
	b.text = copy
	b.custom_minimum_size = Vector2(0, 49)
	style(b, color, px)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## Commande : « [R]   Action », partout dans le jeu.
static func key(action: String, copy: String, pad := Pad.showing()) -> String:
	return "[%s]   %s" % [Game.key_name(action, pad), copy]

## Texture neuf cases teintée. Les bords se répètent au lieu de s'étirer : les pixels restent carrés.
static func worn(texture: Texture2D, tint: Color, margin: int) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = texture
	s.modulate_color = tint
	s.set_texture_margin_all(margin * 3.0)
	s.set_content_margin_all(2)
	# L'ombre de la texture déborde du bouton, à droite et en bas.
	s.expand_margin_right = 2 * 3.0
	s.expand_margin_bottom = 2 * 3.0
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return s

## Fiche de papier usé.
static func scrap(parent: Node, x: float, y: float, w: float, h: float, tint := CARD) -> Panel:
	var p := panel(parent, x, y, w, h)
	p.add_theme_stylebox_override("panel", worn(SCRAP, tint, 13))
	return p

## Pose un texte flottant sur une petite étiquette de papier, à sa largeur.
static func tag(l: Label) -> void:
	l.add_theme_color_override("font_color", INK)
	l.add_theme_constant_override("outline_size", 0)
	var back := Control.new()
	back.show_behind_parent = true
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.add_child(back)
	var paper := worn(LABEL, CARD, 5)
	l.draw.connect(back.queue_redraw)
	back.draw.connect(func():
		if l.text.is_empty():
			return
		var px := l.get_theme_font_size("font_size")
		var font := l.get_theme_font("font")
		var wide := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var from := (l.size.x - wide) * 0.5 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0
		# À la manette, la pastille du bouton se place à gauche du texte.
		var badge := l.get_node_or_null("PadBadge") as Panel
		var before := TAG_PAD.x + (badge.size.x + 10.0 if badge and badge.visible else 0.0)
		var tall := font.get_height(px)
		back.draw_style_box(paper, Rect2(from - before, -TAG_PAD.y, wide + before + TAG_PAD.x, tall + TAG_PAD.y * 2.0)))

## Les boutons deviennent des étiquettes usées, avec leurs couleurs d'origine un peu passées.
static func wear(root: Node) -> void:
	for b: Button in root.find_children("*", "Button", true, false):
		for state in ["normal", "hover", "pressed", "disabled"]:
			var flat := b.get_theme_stylebox(state) as StyleBoxFlat
			if flat:
				b.add_theme_stylebox_override(state, worn(LABEL, flat.bg_color.lerp(FADED, 0.14), 5))

## Bulle de dialogue et étiquette du nom, les mêmes pour tous les personnages.
static func bubble() -> StyleBoxFlat:
	var s := box(PAPER, Color("d9a969"), 2, 5)
	s.set_corner_radius_all(51)
	s.corner_radius_top_left = 25
	return s

static func name_tag(parent: Node) -> Label:
	var tag := panel(parent, 31, -25, 192, 47, GOLD)
	tag.rotation_degrees = -4
	var l := label(tag, "", 21, DARK, HORIZONTAL_ALIGNMENT_CENTER)
	place(l, 0, 9, 192, 28)
	return l

## Écrit le nom : l'étiquette s'élargit pour qu'il ne dépasse jamais.
static func name_it(l: Label, copy: String) -> void:
	l.text = copy
	var wide := maxf(192.0, l.get_theme_font("font").get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 48.0)
	l.size.x = wide
	(l.get_parent() as Control).size.x = wide

static func place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)

static func panel(parent: Node, x: float, y: float, w: float, h: float, color := NAVY, border := DARK) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", box(color, border))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	place(p, x, y, w, h)
	return p

static func sticker(parent: Node, path: String, x: float, y: float, side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture = load(path)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	place(rect, x, y, side, side)
	return rect

enum Look { STICKER, PRINT }

## Couleurs de rareté des poissons : contour de l'autocollant, liseré, encre de la fiche.
const RARITY_TINTS := {
	FishDB.Rarity.ABONDANTS: [Color("fffdf6"), Color("9e7a52"), Color("24544f")],
	FishDB.Rarity.DISCRETS: [Color("ffcb2e"), Color("8f5c0c"), Color("8a5a06")],
	FishDB.Rarity.INSAISISSABLES: [Color("b873f2"), Color("5a2d8c"), Color("6d35a8")],
	FishDB.Rarity.INESPERES: [Color("ff9a3d"), Color("8a3a0c"), Color("a8480e")],
	FishDB.Rarity.IMPOSSIBLES: [Color("ff6fb5"), Color("8c1f58"), Color("b02a70")],
}

## Les mêmes trois, pour un boss.
const BOSS := [Color("ffd35e"), Color("7a1f3c"), Color("9a2a2a")]

## Image découpée posée sur le papier : autocollant, ou silhouette imprimée à l'encre.
static func cutout(image: CanvasItem, side: float, look: Look, pad := 1.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/cutout.gdshader")
	m.set_shader_parameter("look", look)
	m.set_shader_parameter("side", side)
	m.set_shader_parameter("pad", pad)
	image.material = m

## Autocollant d'un poisson, bordé à la couleur de sa rareté, avec sa mutation.
static func fish_sticker(image: CanvasItem, index: int, side: float, pad := 1.0, mut := 0) -> void:
	cutout(image, side, Look.STICKER, pad)
	var tints: Array = BOSS if FishDB.is_boss(index) else RARITY_TINTS[FishDB.get_fish(index).rarity]
	image.material.set_shader_parameter("paper", tints[0])
	image.material.set_shader_parameter("rim", tints[1])
	image.material.set_shader_parameter("skin", mut)
	image.material.set_shader_parameter("border", clampf(side * 0.045, 2.0, 4.0))

## Une prise du sac : son autocollant et ses éclats.
static func catch_icon(parent: Node, fish: Dictionary, x: float, y: float, side: float) -> TextureRect:
	var index := FishDB.index_of(fish.id)
	var image := sticker(parent, FishDB.image_path(index), x, y, side)
	fish_sticker(image, index, side, 1.12, fish.mut)
	if fish.mut > 0:
		Glints.over(image, fish.mut, Vector2.ONE * side * 0.5, Vector2(0.42, 0.26) * side, side * 0.11, 2)
	return image

static func pop(c: Control) -> void:
	if not Game.motion:
		return
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * 0.91
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Couleurs des boutons de la manette (les mêmes que le QTE de la pêche).
const PAD_COLORS := {JOY_BUTTON_A: Color("5fc25a"), JOY_BUTTON_B: Color("e5534b"), JOY_BUTTON_X: Color("4b8fe5"), JOY_BUTTON_Y: Color("f2c230")}
## Les quatre signes de la PlayStation, tracés à leur couleur sur un bouton sombre.
const SONY_COLORS := {JOY_BUTTON_A: Color("9db8ff"), JOY_BUTTON_B: Color("ff8a80"), JOY_BUTTON_X: Color("f4a6d7"), JOY_BUTTON_Y: Color("6fe3b4")}


## Le bouton A, B, X ou Y, dessiné comme sur cette manette (Pad.Kind).
static func pad_badge(side: float, face: int, kind: int) -> Panel:
	var badge := Panel.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", StyleBoxFlat.new())
	badge.draw.connect(func():
		var button: int = badge.get_meta("face")
		var maker: int = badge.get_meta("kind")
		var wide := badge.size.x
		var mid := badge.size / 2.0
		if maker == Pad.Kind.SONY:
			var r := wide * 0.24
			var tint: Color = SONY_COLORS[button]
			var line := maxf(2.0, wide * 0.09)
			match button:
				JOY_BUTTON_A:
					badge.draw_line(mid - Vector2(r, r), mid + Vector2(r, r), tint, line, true)
					badge.draw_line(mid - Vector2(r, -r), mid + Vector2(r, -r), tint, line, true)
				JOY_BUTTON_B:
					badge.draw_arc(mid, r * 1.12, 0.0, TAU, 24, tint, line, true)
				JOY_BUTTON_X:
					badge.draw_rect(Rect2(mid - Vector2(r, r), Vector2(r, r) * 2.0), tint, false, line)
				JOY_BUTTON_Y:
					var top := mid + Vector2(0, -r * 1.2)
					badge.draw_polyline([top, mid + Vector2(r * 1.15, r * 0.8), mid + Vector2(-r * 1.15, r * 0.8), top, mid + Vector2(r * 1.15, r * 0.8)], tint, line, true)
			return
		var font := badge.get_theme_font("font", "Label")
		var px := roundi(wide * 0.70)
		var letter := Game.pad_word({JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y"}[button], maker)
		var at := mid + Vector2(-font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0, (font.get_ascent(px) - font.get_descent(px)) / 2.0)
		badge.draw_string_outline(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, DARK)
		badge.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px))
	set_badge(badge, side, face, kind)
	return badge


static func set_badge(badge: Panel, side: float, face: int, kind: int) -> void:
	badge.set_meta("face", face)
	badge.set_meta("kind", kind)
	badge.custom_minimum_size = Vector2(side, side)
	badge.size = Vector2(side, side)
	var disc := badge.get_theme_stylebox("panel") as StyleBoxFlat
	disc.bg_color = PAD_COLORS[face] if kind == Pad.Kind.XBOX else Color("3b3d4c")
	disc.set_border_width_all(3)
	disc.border_color = DARK
	disc.set_corner_radius_all(roundi(side / 2.0))
	badge.queue_redraw()


## Une phrase avec un bouton dedans : « Appuyez sur (X) pour rejoindre ».
static func press_line(parent: Node, before: String, face: int, after: String, px := 22, kind := Pad.kind(), color := PAPER) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", roundi(px * 0.45))
	parent.add_child(row)
	for copy: String in [before, after]:
		if copy == after:
			var badge := pad_badge(px * 1.45, face, kind)
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(badge)
		if copy == "":
			continue
		var l := label(row, copy, px, color)
		if color == PAPER:
			stroke(l, 8)
	return row


## Ligne d'aide : « [E] » devient la touche entre crochets, ou la pastille du bouton de manette.
static func button_prompt(l: Label, copy: String, action := "interact", pad := Pad.showing(), device := Pad.last) -> void:
	var badge := l.get_node_or_null("PadBadge") as Panel
	var face := Game.pad_face(action)
	if not pad or face < 0 or not copy.contains("[E]"):
		l.text = copy.replace("[E]", "[%s]" % Game.key_name(action, pad))
		if badge:
			badge.hide()
		return
	var text := copy.replace("[E]", "").strip_edges()
	l.text = text
	var px := l.get_theme_font_size("font_size")
	var side := roundi(px * 1.35)
	if badge == null:
		badge = pad_badge(side, face, Pad.kind(device))
		badge.name = "PadBadge"
		l.add_child(badge)
	set_badge(badge, side, face, Pad.kind(device))
	# La pastille se place juste à gauche du texte (centré ou non).
	var width := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var start := 0.0
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		start = (l.size.x - width) * 0.5
	badge.position = Vector2(start - side - 10, (l.size.y - side) * 0.5)
	badge.show()


const SHARP := 2

## Petite vignette 3D : build(model) remplit le modèle, la caméra se cadre toute seule.
## L'image est faite plus grande que sa place, et lissée : nette même en plein écran.
static func model_view(build: Callable, side := Vector2i(100, 100), view_dir := Vector3(0.9, 0.6, 1.3)) -> TextureRect:
	var box := TextureRect.new()
	box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.size = side
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Une image transparente garde ses couleurs déjà mélangées : sans ce mode, ses bords sont sales.
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	box.material = blend
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = side * SHARP
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	box.add_child(view)
	box.texture = view.get_texture()
	var model := Node3D.new()
	view.add_child(model)
	build.call(model)
	var bounds := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.is_in_group("effet"):
			continue
		var b: AABB = (mi as MeshInstance3D).get_transform() * (mi as MeshInstance3D).get_aabb()
		var p: Node = mi.get_parent()
		while p != model and p is Node3D:
			b = (p as Node3D).transform * b
			p = p.get_parent()
		bounds = b if first else bounds.merge(b)
		first = false
	# « focus » : ce que la vignette cadre, quand le reste peut en sortir.
	bounds = model.get_meta("focus", bounds)
	var center := bounds.get_center()
	var radius := maxf(bounds.size.length() * 0.5, 0.3)
	var cam := Camera3D.new()
	# Une vue de l'interface, en pixels fins : shaders/line.gdshader la reconnaît à ce calque qui lui manque.
	cam.cull_mask &= ~(1 << 19)
	view.add_child(cam)
	cam.fov = 35
	# Une vignette large se cadre au plus juste, en largeur ou en hauteur.
	if side.x > side.y:
		radius = maxf(bounds.size.y, bounds.size.x * side.y / side.x) * 0.58
	# « marge » : l'air laissé autour d'un modèle qui bouge.
	radius *= model.get_meta("marge", 1.0)
	cam.look_at_from_position(center + view_dir.normalized() * radius / tan(deg_to_rad(17.0)) * 1.05, center, Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	view.add_child(env)
	return box

## Le même personnage que dans le jeu, en buste dans un médaillon à sa couleur.
static func medal(build: Callable, side: int, tint: Color) -> TextureRect:
	var box := model_view(build, Vector2i(side, side), Vector3(0.22, 0.12, -1.0))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/medal.gdshader")
	paint.set_shader_parameter("tint", tint)
	box.material = paint
	return box
