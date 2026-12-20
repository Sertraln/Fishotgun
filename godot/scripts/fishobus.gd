extends Node3D
## Le même véhicule embarque le joueur et traverse la carte au-dessus des arbres.
const AQUA := Color("40bebe")
const CREAM := Color("fff0b6")
const CORAL := Color("fb7959")
const INK := Color("285366")
var hull: Node3D
var fin: Node3D
var cam: Camera3D
var clock := 0.0
var bubbles: Array[Node3D] = []
var flight := 0.0
var start: Vector3
var end: Vector3
var passenger: CharacterBody3D

func _ready() -> void:
	hull = Node3D.new()
	add_child(hull)
	Props.part(hull,"ball",Vector3.ZERO,Vector3(5.3,2.4,2.0),AQUA)
	Props.part(hull,"ball",Vector3(0,-.48,.06),Vector3(4.84,1.58,2.),CREAM)
	Props.part(hull,"box",Vector3(-.25,.25,0),Vector3(3.2,1.32,1.82),AQUA)
	Props.part(hull,"ball",Vector3(-.24,1.,0),Vector3(4.1,.55,2.16),CORAL)
	Props.part(hull,"box",Vector3(-.23,-.27,.99),Vector3(3.5,.12,.07),CORAL)
	for i in 4:
		var p := Vector3(-1.48+i*.8,.36,.95)
		Props.part(hull,"box",p,Vector3(.73,.89,.14),CREAM)
		Props.part(hull,"box",p+Vector3(0,0,.08),Vector3(.60,.74,.08),INK)
		Props.part(hull,"box",p+Vector3(-.17,.20,.13),Vector3(.10,.23,.02),Color("a7f4eb")).rotation.z = -.48
	for x in [-1.34,1.05]:
		Props.part(hull,"drum",Vector3(x,-.97,.65),Vector3(.88,.4,.88),INK).rotation.x = PI/2
		Props.part(hull,"ball",Vector3(x,-.97,.88),Vector3(.54,.54,.11),Color("ffc45a"))
	fin = Node3D.new()
	hull.add_child(fin)
	fin.position = Vector3(-2.28,0,0)
	for side in [-1,1]:
		Props.part(fin,"ball",Vector3(-.41,.4*side,0),Vector3(.68,1.58,.44),CORAL).rotation.z = side*-.69
		Props.part(hull,"ball",Vector3(1.88,.34,.65*side),Vector3(.56,.64,.41),CREAM)
		Props.part(hull,"ball",Vector3(1.99,.36,.82*side),Vector3(.29,.4,.22),Color("352e47"))
		Props.part(hull,"ball",Vector3(2.04,.45,.93*side),Vector3.ONE*.099,Color.WHITE,true)
	Props.part(hull,"ball",Vector3(2.43,-.23,.25),Vector3(.56,.21,1.08),CORAL)
	Props.part(hull,"box",Vector3(-.19,1.38,0),Vector3(2.37,.55,.31),INK)
	Props.label(hull,"FishoBus",Vector3(-.19,1.4,.17),.34,CREAM)
	for i in 25:
		var bead := Props.part(self,"ball",Vector3.ZERO,Vector3.ONE*.2,Color("98fff572"),true)
		Props.part(bead,"ball",Vector3(-.16,.22,.35),Vector3.ONE*.21,Color("ffffffdd"),true)
		bubbles.append(bead)
	cam = Camera3D.new()
	cam.fov = 46
	add_child(cam)
	cam.make_current()

func _process(delta: float) -> void:
	clock += delta
	hull.position.y = .12*sin(clock*3.2)
	fin.rotation.y = sin(clock*6.)*.73
	for i in bubbles.size():
		var t := fmod(i*.163 + clock*.57,1.0)
		bubbles[i].position = Vector3(-2.42-t*2.7+sin(i*4.+t),t*3.-1.4+sin(i),cos(i*8.)*.85)
		bubbles[i].scale = Vector3.ONE*(.08+.31*sin(PI*t))
	cam.position = Vector3(3.5,2.35+flight*3.,9.4+flight*5.)
	cam.look_at(global_position+Vector3(1.33,-.83,0))

func trip(world: Node3D, stop: BusStop) -> void:
	passenger = world.player
	var here := stop.global_position + Vector3(-2.2,2.42,1.45)
	position = here + Vector3(-10,3,0)
	cam.top_level = true
	cam.global_position = here + Vector3(3.5,2.4,9.4)
	cam.look_at(here)
	cam.top_level = false
	Music.sfx("bus")
	var tween := create_tween().set_parallel()
	tween.tween_property(self,"position",here,.92).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(hull,"rotation:z",0.,.92).from(-.28)
	await tween.finished
	var routes: Array[BusStop] = []
	var names := PackedStringArray()
	for s in world.bus_stops:
		if s != stop:
			routes.append(s)
			names.append(s.stop_name)
	names.append("Je reste ici")
	var choice := await Dialogue.ask("FishoBus","Bloup ! On va où, grandes oreilles ?",names,1.2)
	if choice >= 0 and choice < routes.size():
		var arrival := routes[choice]
		start = here
		end = arrival.global_position+Vector3(-2.2,2.42,1.45)
		passenger.set_physics_process(false)
		passenger.hide()
		Music.sfx("bus")
		var ride := create_tween()
		ride.tween_method(_sail,0.,1.,3.3 if Game.motion else 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await ride.finished
		passenger.arrive(arrival.arrival_point(),arrival.global_position)
		passenger.show()
		passenger.set_physics_process(true)
		world.hud.toast("Arrêt   •   " + arrival.stop_name)
		Music.sfx("coins")
	passenger.camera.make_current()
	await create_tween().tween_property(self,"position",position+Vector3(11,5,0),.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished

func _sail(t: float) -> void:
	flight = sin(t*PI)
	position = start.lerp(end,t)+Vector3.UP*(flight*24.)
	passenger.global_position = position
	hull.rotation.z = .15*sin(TAU*t)
