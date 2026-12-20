extends Node2D
## Nénuphars hors de la zone de visée.
var time := 0.
const LEAVES := [Vector3(.013,.18,63),Vector3(.08,.095,47),Vector3(.09,.226,30),Vector3(.037,.299,21),
	Vector3(.986,.76,50),Vector3(.924,.869,41),Vector3(.992,.916,64),Vector3(.888,.965,23),
	Vector3(.055,.91,40),Vector3(.014,.83,19),Vector3(.96,.119,42),Vector3(.9,.062,24)]

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _draw() -> void:
	var area := get_viewport_rect().size
	for i in LEAVES.size():
		var v: Vector3 = LEAVES[i]
		var point := Vector2(v.x,v.y)*area+Vector2(2.*cos(time+i),3.*sin(time+i))
		var angle := i*1.73+.06*sin(time+i)
		var shape := PackedVector2Array([Vector2.ZERO])
		for j in 40:
			shape.append(Vector2.from_angle(.23+j*(TAU-.46)/39.)*v.z*(1.+.025*sin(j*1.11)))
		draw_set_transform(point+Vector2(7,15),angle,Vector2(1.,.87))
		draw_colored_polygon(shape,Color("103c5266"))
		draw_set_transform(point,angle,Vector2(1.,.87))
		draw_colored_polygon(shape,[Color("67ab62"),Color("88c970"),Color("468d64")][i%3])
		draw_arc(Vector2.ZERO,v.z-2.,.34,3.51,30,Color("c4e67e"),2.8,true)
		for j in 7:
			draw_line(Vector2.ZERO,Vector2.from_angle(.52+j*.82)*v.z*.78,Color("def49c60"),1.8,true)
		if i in [1,5,8]:
			for j in 9:
				var a := TAU*j/9.+.15*sin(time)
				draw_set_transform(point+Vector2.from_angle(a)*12.,a,Vector2(1.,.52))
				draw_circle(Vector2.ZERO,14.,Color("ffb9c9") if j%2 else Color("fff5df"),true,-1,true)
			draw_set_transform(point)
			draw_circle(Vector2.ZERO,8.,Color("ffbb3c"),true,-1,true)
