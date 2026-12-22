extends Control
## Carte orientée au nord. L'atlas couvre 341 m, centrés sur l'origine du monde.
const ATLAS := preload("res://assets/ui/atlas.png")
const SHOP := Vector2(-28, -10)
var player_pos := Vector2.ZERO
var facing := Vector2.UP
var points: Array = []
var pin: Node3D
var mini := false
var scale_m := 1.0
var center := Vector2.ZERO
## Rotation de la minimap : la direction de la caméra pointe vers le haut.
var spin := 0.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func follow(player: CharacterBody3D, destination: Node3D) -> void:
	player_pos = flat(player.global_position)
	facing = flat(-player.pivot.global_basis.z).normalized()
	spin = 0.0
	var cam := get_viewport().get_camera_3d()
	if mini and cam:
		var ahead := flat(-cam.global_basis.z)
		if ahead.length() > 0.01:
			spin = Vector2.UP.angle() - ahead.angle()
	pin = destination
	queue_redraw()

func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func plot(p: Vector2) -> Vector2:
	return ((p - center) * scale_m).rotated(spin) + size * 0.5

func caption(copy: String, p: Vector2, px: int, color: Color) -> void:
	var font := get_theme_default_font()
	var half := font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2
	if mini:
		p.x = clampf(p.x, half + 5, size.x - half - 5)
	var pos := p - Vector2(half, -px * 0.33)
	draw_string_outline(font, pos, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Ink.DARK)
	draw_string(font, pos, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _draw() -> void:
	center = player_pos if mini else Vector2.ZERO
	scale_m = 2.15 if mini else size.x / 341.0
	draw_rect(Rect2(Vector2.ZERO, size), Color("4f9862"))
	if spin != 0.0:
		draw_set_transform_matrix(Transform2D(spin, size * 0.5) * Transform2D(0.0, -size * 0.5))
	draw_texture_rect(ATLAS, Rect2((Vector2(-170.5,-170.5) - center) * scale_m + size * 0.5, Vector2.ONE * 341 * scale_m), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for point in points:
		var dot := plot(flat(point.global_position))
		draw_circle(dot, 6, Ink.NAVY)
		draw_circle(dot, 3.8, FishDB.TINTS[point.zone])
	for i in FishDB.LAKES.size():
		var lake: Array = FishDB.LAKES[i]
		var at := plot(lake[2])
		if mini and (at.distance_to(size/2) < 33 or not Rect2(Vector2.ZERO,size).grow(-12).has_point(at)):
			continue
		caption(lake[0], at, 13 if mini else 14, Ink.GOLD if Game.trophies.has(str(i)) else Ink.PAPER)
	for site in get_tree().get_nodes_in_group("interactable"):
		if site is BusStop or site is CasinoBuilding:
			var loc := plot(flat(site.global_position))
			if not Rect2(Vector2.ZERO,size).has_point(loc):
				continue
			var is_bus := site is BusStop
			draw_circle(loc,9,Ink.DARK)
			draw_circle(loc,7,Ink.MINT if is_bus else Ink.RED)
			caption("B" if is_bus else "C",loc,12,Ink.PAPER)
	var shop := plot(SHOP)
	draw_rect(Rect2(shop-Vector2(7,6), Vector2(14,13)), Ink.DARK)
	draw_rect(Rect2(shop-Vector2(5,5), Vector2(10,10)), Ink.GOLD)
	draw_colored_polygon(PackedVector2Array([shop+Vector2(-10,-3), shop+Vector2(0,-12), shop+Vector2(10,-3)]), Ink.RED)
	if not mini or (shop.distance_to(size/2) > 42 and Rect2(Vector2.ZERO,size).has_point(shop)):
		caption("Boutique", shop - Vector2(0,20), 13, Ink.GOLD)
	if is_instance_valid(pin):
		var marker := plot(flat(pin.global_position))
		var inset := Vector2(13,13)
		marker = marker.clamp(inset, size-inset)
		draw_circle(marker,10,Ink.DARK,false,5,true)
		draw_circle(marker,10,Ink.GOLD,false,3,true)
	_bunny(plot(player_pos))
	if mini:
		var north := size * 0.5 + Vector2.UP.rotated(spin) * (minf(size.x, size.y) * 0.5 - 14)
		caption("N", north, 16, Ink.PAPER)

func _bunny(p: Vector2) -> void:
	var heading := facing.rotated(spin)
	var nose := p + heading * 26
	var base := p + heading * 16
	var side := heading.orthogonal() * 6
	draw_colored_polygon(PackedVector2Array([nose,base-side,base+side]), Ink.GOLD)
	draw_polyline(PackedVector2Array([base-side,nose,base+side,base-side]), Ink.DARK, 2, true)
	for sign_x in [-1,1]:
		var start := p + Vector2(sign_x * 3,-4)
		var end := p + Vector2(sign_x * 6,-15)
		for j in 3:
			var width: float = [10.0,6.0,2.4][j]
			var color: Color = [Ink.DARK, Color.WHITE, Ink.RED][j]
			draw_line(start,end,color,width,true)
			draw_circle(end,width/2,color,true,-1,true)
	draw_circle(p,11,Ink.DARK,true,-1,true)
	draw_circle(p,8.5,Color.WHITE,true,-1,true)
	for x in [-4,4]:
		draw_circle(p+Vector2(x,-1),1.6,Ink.DARK,true,-1,true)
	draw_circle(p+Vector2(0,2),1.5,Ink.RED)
