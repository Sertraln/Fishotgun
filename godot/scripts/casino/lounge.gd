extends Node3D
## Salle visitable, avec une seule interface de jeu partagée par les bornes.
var world: Node3D
var hint: Label
var seats: Array[Vector3] = []
var near := -1
var glow: Array[MeshInstance3D] = []
var age := 0.0
var light_step := -1
var interact_key := ""
## Clin d'œil caché au fond de la salle (figurine de Manny, Grim Fandango).
var curio: Node3D
var curio_spot := Vector3.ZERO
var _flash := ""
var _flash_left := 0.0

func open(w: Node3D) -> void:
	world = w
	interact_key = Game.key_name("interact")
	position = Vector3(0,145,0)
	var wine := Color("742747")
	var gold := Color("ffbe5e")
	var dark := Color("392238")
	Props.part(self,"box",Vector3(0,-.17,0),Vector3(17,.34,13),wine)
	# Grand socle noir sous la salle : on ne voit plus le village par le bas de l'écran.
	Props.part(self,"box",Vector3(0,-1.2,0),Vector3(60,.4,60),Color.BLACK)
	Props.solid(self,Vector3(0,-.25,0),Vector3(17,.5,13))
	for s in [-1,1]:
		Props.solid(self,Vector3(8.1*s,3,0),Vector3(.6,6,14))
		Props.solid(self,Vector3(0,3,6.25*s),Vector3(17,6,.45))
		Props.part(self,"box",Vector3(8.12*s,2.4,0),Vector3(.5,4.8,13),dark)
		Props.part(self,"box",Vector3(8*s,3.7,0),Vector3(.42,.12,13),gold,true)
	Props.part(self,"box",Vector3(0,3,-6),Vector3(17,6,.4),dark)
	for x in 27:
		Props.part(self,"box",Vector3(-7.8+x*.6,2.9,-5.7),Vector3(.12,5.8,.075),wine)
	Props.label(self,"Casino Magouilles", Vector3(0,4.83,-5.32),.72,gold)
	# Guirlandes, chemin de velours et appliques en losange.
	for i in 45:
		var t := float(i)/44.
		var y := 5.85-.37*absf(sin(t*PI*3.))
		glow.append(Props.part(self,"ball",Vector3(15.7*(t-.5),y,-5.27),Vector3.ONE*.15,gold,true))
	for side in [-1,1]:
		for i in 4:
			var z := -4.+i*2.52
			Props.part(self,"box",Vector3(side*7.79,2.4,z),Vector3(.12,.95,.95),gold,true).rotation.x = PI/4
			Props.part(self,"box",Vector3(side*7.7,2.4,z),Vector3(.12,.69,.69),wine).rotation.x = PI/4
			glow.append(Props.part(self,"ball",Vector3(side*7.6,2.4,z),Vector3.ONE*.32,gold,true))
		Props.part(self,"box",Vector3(side*1.73,.038,1.55),Vector3(.09,.025,5.1),gold,true)
	Props.part(self,"box",Vector3(0,.028,1.55),Vector3(3.43,.028,5.1),Color("ad3558"))
	_machine(Vector3(-4.75,0,-3.6),Color("ed6165"))
	for side in [-1, 1]:
		_plant(Vector3(7.15 * side, 0, 5.55))
	_hide_curio()
	_roulette(Vector3(0,0,-3.3))
	_race_board(Vector3(4.75,0,-3.6))
	for j in 11:
		for i in 6:
			Props.part(self,"box",Vector3((j-5)*1.48,.014,5.-i*1.45),Vector3(.28,.02,.28),Color("bb5b57")).rotation.y=PI/4
	Props.part(self,"box",Vector3(0,.04,5.),Vector3(4.,.05,1.8),gold)
	Props.label(self,"SORTIE",Vector3(0,.1,5),.40,Color.WHITE).rotation.x = -PI/2
	var layer := CanvasLayer.new()
	add_child(layer)
	hint = Ink.label(layer,"",22,Ink.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -500
	hint.offset_right = 500
	hint.offset_top = -76
	hint.offset_bottom = -18
	Ink.stroke(hint,8)
	world.player.arrive(global_position+Vector3(0,.35,2.7),global_position+Vector3.FORWARD)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0,9.3,13.3)
	cam.look_at(global_position+Vector3(0,1.2,-.25))
	cam.fov = 49
	# Fond de nuit : plus de ciel bleu derrière la salle.
	var env: Environment = (world.get_node("WorldEnvironment") as WorldEnvironment).environment.duplicate()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0d0810")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = false
	cam.environment = env
	cam.make_current()
	world.player.pivot.rotation = Vector3(-.6,0,0)
	world.player.set_process_unhandled_input(false)
	Props.lamp(self,Vector3(0,5,1),Color("ffe3bc"),15,1.5)

func _machine(p: Vector3, color: Color) -> void:
	seats.append(p+Vector3(0,0,1.95))
	Props.solid(self,p+Vector3.UP*2.,Vector3(3.25,4,1.92))
	var gold := Color("ffbd48")
	Props.part(self,"box",p+Vector3(0,1.75,0),Vector3(3.3,3.5,1.45),color)
	Props.part(self,"box",p+Vector3(0,2.30,.72),Vector3(3.12,1.31,.2),gold,true)
	Props.part(self,"box",p+Vector3(0,1.28,.97),Vector3(3.28,.35,.73),Color("482739"))
	Props.part(self,"drum",p+Vector3(0,1.52,1.1),Vector3(.68,.18,.52),Color("ff4e50"),true)
	Props.label(self,"7 7 7",p+Vector3(0,3.41,.84),.55,gold)
	for i in 3:
		var at := p+Vector3(.97*(i-1),2.3,.87)
		Props.part(self,"box",at,Vector3(.9,1.1,.12),Color("fff4d6"),true)
		var symbol := Sprite3D.new()
		symbol.texture = load(FishDB.image_path([0,8,4][i]))
		symbol.pixel_size = .85/symbol.texture.get_width()
		symbol.position = at+Vector3.BACK*.08
		add_child(symbol)
	for j in 10:
		glow.append(Props.part(self,"ball",p+Vector3(-1.43+j*.315,3.82,.81),Vector3.ONE*.17,gold,true))
	Props.lamp(self,p+Vector3(0,2,2.),color,5.,1.9)

## Table de roulette : tapis vert, roue dorée et croupier absent (il est en pause).
func _roulette(p: Vector3) -> void:
	seats.append(p+Vector3(0,0,1.95))
	Props.solid(self,p+Vector3.UP*.5,Vector3(3.4,1.,1.9))
	var gold := Color("ffbd48")
	Props.part(self,"box",p+Vector3(0,.45,0),Vector3(3.4,.9,1.9),Color("5a2b2b"))
	Props.part(self,"box",p+Vector3(0,.93,0),Vector3(3.3,.06,1.8),Color("2f8a5a"))
	Props.part(self,"box",p+Vector3(0,.92,0),Vector3(3.5,.05,2.0),gold,true)
	Props.part(self,"drum",p+Vector3(-.9,1.02,0),Vector3(1.25,.14,1.25),Color("6e3b2d"))
	for i in 12:
		var a := i*TAU/12.
		Props.part(self,"box",p+Vector3(-.9+.5*cos(a),1.1,.5*sin(a)),Vector3(.16,.03,.12),[Color("c8343f"),Color("2a2230")][i%2],true).rotation.y = -a
	Props.part(self,"drum",p+Vector3(-.9,1.12,0),Vector3(.5,.1,.5),gold,true)
	Props.part(self,"ball",p+Vector3(-.62,1.14,.25),Vector3.ONE*.09,Color.WHITE,true)
	for i in 3:
		for k in 4:
			Props.part(self,"box",p+Vector3(.15+k*.36,.97,-.45+i*.4),Vector3(.3,.02,.32),[Color("c8343f"),Color("2a2230")][(i+k)%2],true)
	Props.label(self,"ROULETTE",p+Vector3(0,2.3,0),.5,gold)
	for j in 8:
		glow.append(Props.part(self,"ball",p+Vector3(-1.5+j*.43,1.85,-.2),Vector3.ONE*.15,gold,true))
	Props.lamp(self,p+Vector3(0,2.2,1.5),Color("7dffb0"),5.,1.6)

## Tableau de la course de poissons : quatre couloirs d'eau sur un grand panneau.
func _race_board(p: Vector3) -> void:
	seats.append(p+Vector3(0,0,1.95))
	Props.solid(self,p+Vector3.UP*2.,Vector3(3.25,4,1.2))
	var gold := Color("ffbd48")
	Props.part(self,"box",p+Vector3(0,1.9,0),Vector3(3.3,3.8,.8),Color("8e64bb"))
	Props.part(self,"box",p+Vector3(0,2.2,.42),Vector3(2.9,2.0,.06),Color("2f7fa4"),true)
	for i in 4:
		Props.part(self,"box",p+Vector3(0,1.45+i*.5,.46),Vector3(2.8,.03,.03),Color(1,1,1,.6),true)
		var fish := Sprite3D.new()
		fish.texture = load(FishDB.image_path([0,3,2,11][i]))
		fish.pixel_size = .4/fish.texture.get_width()
		fish.position = p+Vector3(-1.1+.55*i,1.45+i*.5+.22,.5)
		add_child(fish)
	Props.part(self,"box",p+Vector3(1.2,2.2,.47),Vector3(.05,2.,.03),Color.WHITE,true)
	Props.label(self,"COURSE DE POISSONS",p+Vector3(0,3.55,.45),.34,gold)
	Props.part(self,"box",p+Vector3(0,.55,.75),Vector3(2.4,.9,.7),Color("482739"))
	for j in 10:
		glow.append(Props.part(self,"ball",p+Vector3(-1.43+j*.315,3.86,.45),Vector3.ONE*.17,gold,true))
	Props.lamp(self,p+Vector3(0,2,2.),Color("8e64bb"),5.,1.9)

## Plante en pot dans un coin de l'entrée.
func _plant(p: Vector3) -> void:
	Props.solid(self, p + Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.9))
	Props.part(self, "drum", p + Vector3(0, 0.32, 0), Vector3(0.78, 0.64, 0.78), Color("b5653a"))
	Props.part(self, "drum", p + Vector3(0, 0.66, 0), Vector3(0.86, 0.08, 0.86), Color("8e4a2a"))
	Props.part(self, "drum", p + Vector3(0, 0.68, 0), Vector3(0.7, 0.04, 0.7), Color("4a3020"))
	var leaf := Color("3f8a4a")
	var light := Color("5fae5a")
	Props.part(self, "ball", p + Vector3(0, 1.25, 0), Vector3(0.95, 1.0, 0.95), leaf)
	for i in 5:
		var a := i * TAU / 5.0
		Props.part(self, "ball", p + Vector3(cos(a) * 0.32, 1.0 + (i % 2) * 0.35, sin(a) * 0.32), Vector3(0.55, 0.6, 0.55), light if i % 2 else leaf)
	Props.part(self, "ball", p + Vector3(0, 1.8, 0), Vector3(0.55, 0.6, 0.55), light)


func _hide_curio() -> void:
	var curios := world.get_node_or_null("Curios")
	var entry: Dictionary = preload("res://scripts/curios.gd").entry_of("soucis")
	if curios == null or entry.is_empty():
		return
	curio_spot = entry.pos
	curio = Node3D.new()
	add_child(curio)
	curio.position = curio_spot
	# Face à la caméra, caché derrière la plante de droite.
	curio.rotation.y = 0.0
	curio.scale = Vector3.ONE * 1.3
	var look := Node3D.new()
	look.name = "Look"
	curio.add_child(look)
	curios._build_soucis(look)


func _examine_curio() -> void:
	var curios := world.get_node_or_null("Curios")
	var entry: Dictionary = preload("res://scripts/curios.gd").entry_of("soucis")
	var first := not Game.curios.has("soucis")
	curios._found(entry, curio.get_node("Look"))
	# Le HUD est caché dans la salle : on affiche la trouvaille dans la ligne d'aide.
	_flash = ("Clin d'œil : %s  (%d/%d)" % [entry.name, Game.curios.size(), preload("res://scripts/curios.gd").LIST.size()]) if first else entry.name
	_flash_left = 2.5


func _process(delta: float) -> void:
	if not world:
		return
	age += delta
	hint.visible = not world.fishing
	var step := int(age*4) if Game.motion else 0
	if step != light_step:
		light_step = step
		for i in glow.size():
			glow[i].material_override = Props.material(Color("fff7c0") if (i+step)%3 else Color("ffaa5f"),true)
	near = -1
	var here := to_local(world.player.global_position)
	for i in seats.size():
		if here.distance_to(seats[i]) < 2.26:
			near = i
	if here.z > 4:
		near = -2
	if curio and Vector2(here.x - curio_spot.x, here.z - curio_spot.z).length() < 1.8:
		near = -3
	interact_key = Game.key_name("interact")
	_flash_left -= delta
	if _flash_left > 0.0:
		Ink.button_prompt(hint, _flash)
		return
	if near == -3:
		Ink.button_prompt(hint, "[E]   Examiner")
		return
	var copy: String = ("[E]   " + ["Jouer à la machine","Jouer à la roulette","Parier sur la course"][near]) if near>=0 else "[E]   Sortir" if near == -2 else "Approche-toi d’une machine    •    %s pour sortir" % Game.key_name("back")
	Ink.button_prompt(hint, copy)

func _unhandled_input(event: InputEvent) -> void:
	if not world or world.fishing or Transition.busy:
		return
	if event.is_action_pressed("pause") or (event.is_action_pressed("interact") and near==-2):
		get_viewport().set_input_as_handled()
		world.player.set_process_unhandled_input(true)
		world._leave_casino()
	elif event.is_action_pressed("interact") and near == -3:
		get_viewport().set_input_as_handled()
		_examine_curio()
	elif event.is_action_pressed("interact") and near>=0:
		get_viewport().set_input_as_handled()
		world._play_slots(near)
