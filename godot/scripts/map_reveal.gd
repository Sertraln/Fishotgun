class_name MapReveal
extends Control
## Après la visite du FishoBus : la carte du coin de l'écran s'avance au milieu, le vent chasse ses nuages
## à partir du lapin. Les repères sont déjà dessous, les lacs en « ? » ; leurs noms éclosent tous ensemble.
## Elle retourne ensuite dans son coin.

const SIDE := Vector2(980, 520)

var _chart: Control


## « lakes » : ceux qu'on vient de voir. « focus » et « zoom » : ce que la carte montre.
func show_off(world: Node3D, lakes: Array, focus: Vector2, zoom: float) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = SIDE
	_chart = preload("res://scripts/lake_map.gd").new()
	_chart.parting = FishDB.SHROUDS.get(lakes[0], &"mist")
	add_child(_chart)
	Ink.place(_chart, 14, 14, SIDE.x - 28, SIDE.y - 28)
	WorldMap.logs(self, Rect2(Vector2.ZERO, SIDE))
	# Le voile d'abord : la carte garde ses nuages au moment où les lacs deviennent connus.
	_chart.zoom = zoom
	_chart.focus = focus
	# De loin, des noms plus petits : ils passeraient sous les nuages d'à côté.
	_chart.big = roundi(27.0 * minf(1.0, zoom))
	for lake: int in lakes:
		_chart.secret.append(FishDB.LAKES[lake][0])
	_chart.follow(world.player, null)
	var seen := get_viewport_rect().size
	var home := Transform2D(0.0, Vector2.ONE * 190.0 / SIDE.x, 0.0, Vector2(seen.x - 214, 9))
	var rest := Transform2D(0.0, Vector2((seen.x - SIDE.x) / 2.0, 34))
	await _slide(home, rest)
	Music.sfx("leaves")
	for lake: int in lakes:
		Game.discovered[lake] = true
	Game.save()
	await _chart.lift(_chart.parting)
	await _chart.bloom_names()


func leave() -> void:
	var seen := get_viewport_rect().size
	await _slide(get_transform(), Transform2D(0.0, Vector2.ONE * 190.0 / SIDE.x, 0.0, Vector2(seen.x - 214, 9)))
	queue_free()


func _slide(from: Transform2D, to: Transform2D) -> void:
	var go := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	go.tween_method(func(t: float):
		var now := from.interpolate_with(to, t)
		position = now.origin
		scale = now.get_scale(), 0.0, 1.0, 0.55 if Game.motion else 0.01)
	await go.finished
