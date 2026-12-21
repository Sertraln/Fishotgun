extends Node3D
## Le même véhicule embarque le joueur et traverse la carte au-dessus des arbres.
## Modèle d'après les rendus de face et de profil de l'équipe (Assets/Fishobus) :
## un bus jaune posé sur un poisson, tête et queue crème, châssis brun, trois
## roues de chaque côté et une rangée de fenêtres en arche.
## Couleurs reprises du pixel art du Fishobus (assets/textures/fish/fishobus.png).
const YELLOW := Color("e3a03f")
const YELLOW_LIGHT := Color("f8bf4e")
const YELLOW_DARK := Color("be772b")
const FISH := Color("f1d3a8")
const FISH_DARK := Color("d9b18a")
const WOOD := Color("b87630")
const GLASS := Color("a2efd2")
const TYRE := Color("2b2530")
const BASE := -1.0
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
	# Châssis brun aux coins arrondis.
	Props.part(hull,"box",Vector3(-.12,BASE+.5,0),Vector3(3.5,.9,1.36),WOOD)
	for x in [-1.86,1.62]:
		Props.part(hull,"drum",Vector3(x,BASE+.5,0),Vector3(.42,1.36,.9),WOOD).rotation.x = PI/2
	# Cabine jaune, plus large en haut, toit arrondi.
	Props.part(hull,"box",Vector3(-.15,BASE+1.05,0),Vector3(3.84,.9,1.38),YELLOW)
	Props.part(hull,"box",Vector3(-.15,BASE+1.72,0),Vector3(3.9,.62,1.52),YELLOW_LIGHT)
	Props.part(hull,"ball",Vector3(-.15,BASE+2.02,0),Vector3(4.1,.42,1.56),YELLOW_LIGHT)
	Props.part(hull,"box",Vector3(-.15,BASE+.6,0),Vector3(3.62,.08,1.46),YELLOW_DARK)
	# Fenêtres en arche sur les deux flancs.
	for side in [-1,1]:
		for i in 5:
			var p := Vector3(-1.55+i*.66,BASE+1.5,.77*side)
			if side == 1 and i == 4:
				continue
			Props.part(hull,"box",p,Vector3(.46,.42,.05),GLASS)
			Props.part(hull,"ball",p+Vector3(0,.2,0),Vector3(.46,.34,.05),GLASS)
			Props.part(hull,"box",p+Vector3(-.12,.06,.02*side),Vector3(.06,.22,.02),Color.WHITE,true).rotation.z = -.5
		# Trois roues noires.
		for x in [-1.48,-.1,1.4]:
			Props.part(hull,"drum",Vector3(x,BASE+.02,.62*side),Vector3(.4,.16,.4),TYRE).rotation.x = PI/2
			Props.part(hull,"drum",Vector3(x,BASE+.02,.71*side),Vector3(.18,.03,.18),FISH_DARK).rotation.x = PI/2
	# Porte côté trottoir, près de l'avant.
	Props.part(hull,"box",Vector3(1.09,BASE+1.2,.77),Vector3(.5,1.15,.05),YELLOW_DARK)
	Props.part(hull,"ball",Vector3(1.09,BASE+1.68,.79),Vector3(.26,.26,.04),GLASS)
	# Pare-brise en deux arches, comme le rendu de face.
	for z in [-.3,.3]:
		Props.part(hull,"box",Vector3(1.79,BASE+1.45,z),Vector3(.05,.62,.46),GLASS)
		Props.part(hull,"ball",Vector3(1.79,BASE+1.76,z),Vector3(.05,.4,.46),GLASS)
	# Tête de poisson à l'avant, avec ses yeux.
	Props.part(hull,"ball",Vector3(2.05,BASE+.45,0),Vector3(1.7,.92,1.34),FISH)
	Props.part(hull,"ball",Vector3(1.75,BASE+.62,0),Vector3(.9,.55,1.42),FISH_DARK)
	Props.part(hull,"ball",Vector3(2.85,BASE+.3,0),Vector3(.18,.1,.42),Color("c9604f"))
	for side in [-1,1]:
		Props.part(hull,"ball",Vector3(2.38,BASE+.58,.52*side),Vector3(.38,.3,.2),Color.WHITE,true)
		Props.part(hull,"ball",Vector3(2.44,BASE+.58,.6*side),Vector3(.17,.17,.08),Color("352e47"))
		Props.part(hull,"ball",Vector3(2.47,BASE+.63,.64*side),Vector3.ONE*.06,Color.WHITE,true)
	# Queue en deux lobes à l'arrière, qui bat pendant le trajet.
	fin = Node3D.new()
	hull.add_child(fin)
	fin.position = Vector3(-2.15,BASE+.45,0)
	Props.part(fin,"ball",Vector3(-.55,.38,0),Vector3(1.15,.5,.22),FISH).rotation.z = -.55
	Props.part(fin,"ball",Vector3(-.6,-.08,0),Vector3(1.2,.42,.22),FISH).rotation.z = .12
	Props.label(hull,"FishoBus",Vector3(-.25,BASE+1.02,.8),.3,Color("fff4d8"))
	var back := Props.label(hull,"FishoBus",Vector3(-.25,BASE+1.02,-.8),.3,Color("fff4d8"))
	back.rotation.y = PI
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
