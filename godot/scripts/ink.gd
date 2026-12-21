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

static func pop(c: Control) -> void:
	if not Game.motion:
		return
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * 0.91
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
