class_name MapReveal
extends Control
## Après la visite du FishoBus : la carte du coin de l'écran s'avance au milieu, le vent chasse ses nuages
## à partir du lapin, puis les noms des lacs s'écrivent l'un après l'autre. Elle retourne ensuite dans son coin.

const SIDE := Vector2(980, 520)

var _chart: Control


## « lakes » : ceux qu'on vient de voir. « focus » et « zoom » : ce que la carte montre.
func show_off(world: Node3D, lakes: Array, focus: Vector2, zoom: float) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = SIDE
	_chart = preload("res://scripts/lake_map.gd").new()
	add_child(_chart)
	Ink.place(_chart, 14, 14, SIDE.x - 28, SIDE.y - 28)
	WorldMap.logs(self, Rect2(Vector2.ZERO, SIDE))
	# Le voile d'abord : la carte garde ses nuages au moment où les lacs deviennent connus.
	_chart.zoom = zoom
	_chart.focus = focus
	_chart.big = 27
	for lake: int in lakes:
		_chart.letters[FishDB.LAKES[lake][0]] = 0
	_chart.follow(world.player, null)
	var seen := get_viewport_rect().size
	var home := Transform2D(0.0, Vector2.ONE * 190.0 / SIDE.x, 0.0, Vector2(seen.x - 214, 9))
	var rest := Transform2D(0.0, Vector2((seen.x - SIDE.x) / 2.0, 34))
	await _slide(home, rest)
	Music.sfx("leaves")
	var region: StringName = "veil" if FishDB.CLOUDED in lakes else "mist"
	for lake: int in lakes:
		Game.discovered[lake] = true
	Game.save()
	await _chart.lift(region)
	for lake: int in lakes:
		var copy: String = FishDB.LAKES[lake][0]
		for i in copy.length():
			_chart.letters[copy] = i + 1
			_chart.queue_redraw()
			Music.cue(520 + i * 34, 1.2)
			await get_tree().create_timer(0.055 if Game.motion else 0.001, false).timeout
		Music.sfx("catch")
		await get_tree().create_timer(0.3 if Game.motion else 0.001, false).timeout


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
