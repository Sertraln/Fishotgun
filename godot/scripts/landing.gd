extends Control
## La prise reste réservée tant que le joueur ne l'a pas récupérée.
signal closed

var rarity := 0
var mutation := 0
var accent := Ink.PAPER
var elapsed := 0.0
var stage: Control
var fish: TextureRect
var collect: Button
var finished := false
var reveal := 0.6
var decor: Control
var gathering := false

func open() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var index := Game.pending_index()
	var info := FishDB.get_fish(index)
	var lake := int(Game.pending.lake)
	rarity = info.rarity
	accent = [Ink.MINT, Ink.GOLD, Color("de9aff")][rarity]
	reveal = [0.48, 0.82, 1.18][rarity] if Game.motion else 0.12
	var dusk := ColorRect.new()
	add_child(dusk)
	dusk.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dusk.color = Color("031627c8")
	stage = Control.new()
	add_child(stage)
	stage.size = Vector2(820,630)
	stage.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	decor = Control.new()
	stage.add_child(decor)
	decor.draw.connect(_stars)
	var tag: String = ["ABONDANT","DISCRET","INSAISISSABLE"][rarity]
	mutation = Game.pending.mut
	if mutation > 0:
		tag = "%s   /   %s" % [FishDB.MUTATIONS[mutation].name.to_upper(), tag]
		accent = FishDB.MUTATIONS[mutation].color
	var heading := Ink.label(stage,tag,29,accent,HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(heading,0,24,820,44)
	Ink.stroke(heading)
	fish = Ink.sticker(stage, FishDB.image_path(index),244,42,332)
	fish.pivot_offset = Vector2(166,166)
	if mutation > 0:
		var coat := ShaderMaterial.new()
		coat.shader = preload("res://shaders/fish_skin.gdshader")
		coat.set_shader_parameter("skin", mutation)
		fish.material = coat
		var glints := Glints.over(fish, mutation, Vector2(166,166), Vector2(150,86), 24.0, 9)
		glints.create_tween().tween_callback(glints.burst).set_delay(reveal)
	var nameplate := Ink.label(stage, info.name,44,Ink.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(nameplate,0,363,820,62)
	Ink.stroke(nameplate,10)
	var cm := int(Game.pending.cm)
	var size := cm / float(info.cm)
	var where := "%s   •   %s   •   %d \ue000" % [Game.lake_name(lake),BagBar.size_text(cm),Game.price(Game.pending)]
	var sub := Ink.label(stage,where,22,accent,HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(sub,0,433,820,40)
	Ink.stroke(sub)
	var extra: Array[String] = []
	if mutation > 0:
		extra.append("Valeur x%s" % str(FishDB.MUTATIONS[mutation].value).trim_suffix(".0").replace(".", ","))
	if size >= 1.75:
		extra.append(("Taille x%.1f !" % size).replace(".", ","))
	if not Game.unlocked[index]:
		extra.append("Nouvelle espèce")
	elif cm > int(Game.best.get(info.id, 0)):
		extra.append("Record battu")
	if Game.lake_count(lake) == 0:
		extra.append("Première prise du lac")
	if (Game.catches + 1) % 3 == 0:
		extra.append("+1 \ue002")
	var unlock := Ink.label(stage,"   •   ".join(extra),18,Ink.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(unlock,0,476,820,33)
	Ink.stroke(unlock)
	collect = Ink.button(stage,"Récupérer",_take,Ink.GOLD,27)
	Ink.place(collect,255,533,310,64)
	collect.hide()
	for l in [nameplate,sub,unlock]:
		l.modulate.a = 0.0
		l.create_tween().tween_property(l,"modulate:a",1.0,0.16).set_delay(reveal*0.68)
	Music.sfx("catch")
	Music.cue([425,525,650][rarity],1.7)
	var tw := create_tween()
	tw.tween_interval(reveal)
	tw.tween_callback(func():
		collect.show()
		collect.grab_focus()
		Ink.pop(collect)
		Music.cue([620,790,1030][rarity],1.34))

func _process(delta: float) -> void:
	elapsed += delta
	var t := minf(1.0,elapsed/reveal)
	var rise := 1.0 - t
	fish.position = Vector2(244,42)
	if Game.motion:
		var settle := maxf(0.0,elapsed-reveal)
		var spring := sin(settle*26.0)*exp(-settle*7.0)
		fish.scale = Vector2(1.0+spring*0.19,1.0-spring*0.19)
		match rarity:
			0: # Saut hors de l'eau, puis rebond.
				fish.position.y += rise*rise*310 - sin(PI*t)*84
				fish.rotation = -rise*0.53
			1: # Traversée en arc, pirouette et pluie d'étoiles.
				fish.position += Vector2(-650*rise*rise, -sin(PI*t)*92)
				fish.rotation = -TAU*rise*rise
			2: # Apparition dans une éclipse à deux anneaux.
				fish.scale *= 0.1+0.9*t+sin(PI*t)*0.27
				fish.rotation = 0.4*rise*sin(t*TAU)
				fish.modulate = Color("181043").lerp(Color.WHITE,smoothstep(0.52,0.9,t))
		fish.position.y += 6*sin(elapsed*2.6)
	if elapsed >= reveal and not gathering:
		gathering = true
		if Game.motion:
			_burst()
	decor.queue_redraw()


func _burst() -> void:
	for i in 12 + rarity * 8:
		var chip := Polygon2D.new()
		chip.polygon = PackedVector2Array([Vector2(-3,-8),Vector2(4,-5),Vector2(3,8),Vector2(-3,6)])
		chip.color = [Ink.PAPER,accent,Ink.GOLD][i%3]
		chip.position = Vector2(410,215)
		decor.add_child(chip)
		var angle := TAU*i/float(12+rarity*8)
		var finish := chip.position + Vector2.from_angle(angle)*Vector2(340,181)*randf_range(0.67,1.23)
		var tw := chip.create_tween().set_parallel()
		tw.tween_property(chip,"position",finish,0.56).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(chip,"rotation",angle+TAU,0.59)
		tw.tween_property(chip,"scale",Vector2.ZERO,0.27).set_delay(0.36)
		tw.chain().tween_callback(chip.queue_free)

func _stars() -> void:
	var center := Vector2(410,211)
	var t := minf(1.0,elapsed/reveal)
	var cycle := elapsed if Game.motion else 0.0
	var card := PackedVector2Array([Vector2(95,99),Vector2(287,86),Vector2(304,90),Vector2(710,78),Vector2(720,184),Vector2(715,204),Vector2(728,326),Vector2(589,337),Vector2(303,330),Vector2(102,343)])
	decor.draw_set_transform(Vector2(4,9))
	decor.draw_colored_polygon(card,Color("946141"))
	decor.draw_set_transform(Vector2.ZERO)
	decor.draw_colored_polygon(card,Color("fff1cb"))
	decor.draw_dashed_line(Vector2(121,118),Vector2(688,95),Color("c69d6e"),2,9)
	decor.draw_dashed_line(Vector2(121,323),Vector2(703,311),Color("c69d6e"),2,9)
	for side in [-1,1]:
		decor.draw_set_transform(Vector2(410+side*287,103),side*.46)
		decor.draw_rect(Rect2(-62,-17,124,34),Color("e1b06dc8"))
		for j in 6:
			decor.draw_line(Vector2(-46+j*17,-17),Vector2(-58+j*17,17),Color("ffffff56"),5)
	decor.draw_set_transform(Vector2.ZERO)
	var rays: int = [12,20,30][rarity]
	for i in rays:
		var ray := Vector2.from_angle(TAU*i/rays+cycle*0.09)
		var side := ray.orthogonal()
		var reach := (191.0+25.0*sin(i*8.4+cycle*2.0))*t
		var point := center + ray*reach*Vector2(1.45,0.67)
		decor.draw_colored_polygon(PackedVector2Array([center, point+side*7,point+ray*31,point-side*7]),Color(accent,0.18))
		if rarity > 0 and i%2 == 0:
			var r := 4.0+5.0*absf(sin(cycle*3.+i))
			decor.draw_line(point-Vector2.UP*r,point+Vector2.UP*r,Ink.RED,3)
			decor.draw_line(point-Vector2.LEFT*r,point+Vector2.LEFT*r,accent,3)
	if rarity == 2:
		for i in 2:
			decor.draw_set_transform(center, sin(cycle)*0.25 + i*0.5-0.25, Vector2(1.7,0.8))
			decor.draw_arc(Vector2.ZERO, 150*t, cycle+i*PI, cycle+i*PI+5.5, 96, accent, 2, true)

func _take() -> void:
	if finished:
		return
	finished = true
	collect.disabled = true
	if Game.motion:
		stage.pivot_offset = Vector2(410,230)
		var leave := create_tween().set_parallel()
		leave.tween_property(stage,"position:y",stage.position.y-110,0.21).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		leave.tween_property(stage,"scale",Vector2.ONE*0.7,0.21)
		leave.tween_property(stage,"modulate:a",0.,0.15).set_delay(0.06)
		await leave.finished
	Game.collect()
	Music.cue(870)
	closed.emit()
	queue_free()
