extends Node2D
## Une couronne de jets, puis des gouttes balistiques et deux ondes.
var age := 0.
var phase := randf()*TAU
var drops: Array[Vector3] = []

func _ready() -> void:
	for i in 26:
		var dir := Vector2.from_angle(phase+TAU*i/26.)
		var v := randf_range(70.,235.)
		drops.append(Vector3(dir.x*v,dir.y*v*.55-randf_range(110,275),randf_range(2.,6.)))

func _process(delta: float) -> void:
	age += delta
	if age >= .83:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var foam := Color("f6fff4")
	var aqua := Color("6ae5ee")
	for j in 2:
		var p := clampf((age-j*.105)/.71,0.,1.)
		if p <= 0. or p >= 1.:
			continue
		draw_set_transform(Vector2.ZERO,0.,Vector2(1.,.62))
		var radius: float = 9.+114.*(1.-pow(1.-p,2.))
		draw_arc(Vector2.ZERO,radius,0.,TAU,72,Color("1a819d",.46*(1.-p)),9.*(1.-p),true)
		draw_arc(Vector2.ZERO,radius+2.,0.,TAU,72,Color(foam,.86*(1.-p)),4.*(1.-p),true)
		for i in 7:
			var a := i*TAU/7.+phase+p*.21
			draw_arc(Vector2.ZERO,radius*.83,a,a+.34,10,Color(foam,.84*(1.-p)),3.,true)
	draw_set_transform(Vector2.ZERO)
	if not Game.motion:
		return
	var rise := sin(PI*minf(1.,age/.35))
	if rise > .01:
		for i in 13:
			var dir := Vector2.from_angle(i*TAU/13.+phase)*Vector2(1.,.58)
			var base := dir*(14.+age*98.)
			var tip := base+dir*rise*34.+Vector2.UP*rise*(38.+18.*cos(i*13.4))
			var span := Vector2(9.,0.)*rise
			draw_colored_polygon(PackedVector2Array([base-span,tip,base+span]),Color(aqua,.83))
			draw_line(base-span,tip,foam,2.7,true)
			draw_circle(tip,3.8*rise,foam,true,-1,true)
	for v in drops:
		var r := v.z*(1.-smoothstep(.19,.62,age))
		if r < .1: continue
		var point := Vector2(v.x,v.y+age*510.)*age
		draw_circle(point,r+1.,Color("319fbd"),true,-1,true)
		draw_circle(point,r,aqua,true,-1,true)
		draw_circle(point-Vector2.ONE*r*.34,r*.61,foam,true,-1,true)
