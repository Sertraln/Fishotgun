extends Room
## Salle visitable, avec une seule interface de jeu partagée par les bornes. À droite, le coin
## réservé : le portrait du Don, et la porte de son Bureau derrière un cordon que garde Lionel.

const LEFT := -8.1
const RIGHT := 21.0
const MIDDLE := (LEFT + RIGHT) / 2.0
const WIDE := RIGHT - LEFT
const PAINTING := Vector3(9.6, 3.15, -5.62)
## Porte du Bureau, au fond de sa niche ; le cordon la barre.
const DOOR := Vector3(13.6, 0, -5.7)
const ROPE_Z := -3.35
const REACH := 1.25
## Entre deux jeux.
const GAP := 5.2
## La caméra suit le lapin de gauche à droite, entre ces deux bornes.
const PAN := Vector2(0.6, 12.2)

enum { NOTHING = -1, EXIT = -2, CURIO = -3, PICTURE = -4, BOUNCER = -5, OFFICE = -6 }

var seats: Array[Vector3] = []
var near := NOTHING
var glow: Array[MeshInstance3D] = []
var age := 0.0
var light_step := -1
var lionel: Lionel
var office: Node3D
## Clin d'œil caché au fond de la salle (figurine de Manny, Grim Fandango).
var curio: Node3D
var curio_spot := Vector3.ZERO
var _flash := ""
var _flash_left := 0.0
var _rope: Array[MeshInstance3D] = []
var _barrier: StaticBody3D

func open(w: Node3D) -> void:
	world = w
	position = Vector3(0,145,0)
	_shell()
	_machine(Vector3(-GAP,0,-3.6),Color("ec6a2e"))
	_roulette(Vector3(0,0,-3.3))
	_race_board(Vector3(GAP,0,-3.6))
	_plant(Vector3(-7.3,0,4.75))
	_plant(Vector3(20.1,0,4.75))
	_plant(Vector3(20.2,0,-1.0))
	_hide_curio()
	_private_corner()
	_name_things()
	_hint_line()
	world.player.arrive(global_position+Vector3(0,.35,2.7),global_position+Vector3.FORWARD)
	_open_eye(Vector3(PAN.x,8.6,13.),Vector3(PAN.x,1.3,-.9),46)
	world.player.set_view(Vector3(-34.4,0,0))
	world.player.set_process_unhandled_input(false)


func _name_things() -> void:
	for one: Array in [["Machine à sous", Vector3(-GAP,2.,-3.6), Vector3(3.5,4.,1.9)], ["Table de roulette", Vector3(0,.6,-3.3), Vector3(3.5,1.2,2.)],
		["Course de poissons", Vector3(GAP,2.,-3.6), Vector3(3.4,4.,1.4)], ["Quelqu'un, de dos", PAINTING, Vector3(2.,2.8,.4)],
		["Porte fermée à clé" if not Game.office_open else "Porte du Bureau", DOOR+Vector3(0,1.7,0), Vector3(2.2,3.4,.4)],
		["Cordon rouge", Vector3(DOOR.x,.8,ROPE_Z), Vector3(2.7,1.1,.3)], [Lionel.TITLE, Vector3(16.1,1.5,-2.75), Vector3(1.8,3.,1.4)],
		["Banquette de velours", Vector3(18.9,.8,-4.8), Vector3(3.2,1.6,1.4)], ["Cigare oublié", Vector3(18.9,.5,-2.95), Vector3(1.2,1.,1.2)],
		["Plante verte", Vector3(-7.3,1.,4.75), Vector3(1.4,2.,1.4)], ["Plante verte", Vector3(20.1,1.,4.75), Vector3(1.4,2.,1.4)], ["Plante verte", Vector3(20.2,1.,-1.), Vector3(1.4,2.,1.4)],
		["Drôle de figurine", Vector3(20.,.9,.6), Vector3(1.2,1.8,1.2)], ["Sortie", Vector3(0,.1,5.55), Vector3(3.6,.2,1.)]]:
		_thing(one[0], one[1], one[2])


## Les murs capitonnés, le damier, les rideaux et les lustres.
func _shell() -> void:
	# Grand socle noir sous la salle : on ne voit plus le village par le bas de l'écran.
	Props.part(self,"box",Vector3(0,-1.2,0),Vector3(80,.4,60),Color.BLACK)
	Props.solid(self,Vector3(MIDDLE,-.25,0),Vector3(WIDE+1.,.5,13))
	_clad(Vector3(MIDDLE,0,0),Vector2(WIDE,13),Vector3(-PI/2,0,0),"damier",Color("6b3f8c"),2.6)
	Props.part(self,"box",Vector3(MIDDLE,-.17,6.4),Vector3(WIDE+.5,.33,.2),GOLD)
	for s in [-1,1]:
		var x: float = LEFT if s < 0 else RIGHT
		Props.solid(self,Vector3(x+.3*s,3,0),Vector3(.6,6,14))
		Props.solid(self,Vector3(MIDDLE,3,6.25*s),Vector3(WIDE,6,.45))
		_clad(Vector3(x,2.9,0),Vector2(13,5.8),Vector3(0,-PI/2*s,0),"capiton",Color("7a47ab"),1.9)
		Props.part(self,"box",Vector3(x+.3*s,2.9,0),Vector3(.58,5.8,13),PLUM)
		Props.part(self,"box",Vector3(x,.3,0),Vector3(.2,.6,13),PLUM)
		Props.part(self,"box",Vector3(x,.64,0),Vector3(.26,.1,13),GOLD,true)
		Props.part(self,"box",Vector3(x+.25*s,5.85,0),Vector3(.8,.2,13),GOLD)
		for i in 3:
			_sconce(Vector3(x-.12*s,3.3,-3.4+i*3.3),s)
		_drape(Vector3(x-.75*s,0,-5.55),1.2,5.9)
	_clad(Vector3(MIDDLE,3,-5.8),Vector2(WIDE,6),Vector3.ZERO,"capiton",Color("7a47ab"),1.9)
	Props.part(self,"box",Vector3(MIDDLE,3,-6.1),Vector3(WIDE,6,.5),PLUM)
	Props.part(self,"box",Vector3(MIDDLE,.3,-5.75),Vector3(WIDE,.6,.2),PLUM)
	Props.part(self,"box",Vector3(MIDDLE,.64,-5.75),Vector3(WIDE,.1,.26),GOLD,true)
	Props.part(self,"box",Vector3(MIDDLE,5.95,-5.6),Vector3(WIDE,.24,.8),GOLD)
	# Cantonnière en festons, avec un gland doré à chaque attache.
	var swags := 18
	for i in swags:
		var x := LEFT+(i+.5)*WIDE/swags
		Props.part(self,"ball",Vector3(x,5.82,-5.42),Vector3(WIDE/swags*1.08,1.15,.3),VELVET if i%2 else Color("5d3580"))
		Props.part(self,"ball",Vector3(x+WIDE/swags/2.,5.42,-5.25),Vector3(.13,.36,.13),GOLD,true)
	Props.label(self,"Casino Magouilles",Vector3(0,4.72,-5.32),.66,GOLD)
	for i in 41:
		var t := float(i)/40.
		glow.append(Props.part(self,"ball",Vector3(9.2*(t-.5),4.24-.16*absf(sin(t*PI*5.)),-5.4),Vector3.ONE*.13,GOLD,true))
	# Le chemin violet bordé d'or, de l'entrée à la roulette.
	Props.part(self,"box",Vector3(0,.012,1.9),Vector3(3.6,.028,6.2),GOLD)
	Props.part(self,"box",Vector3(0,.02,1.9),Vector3(3.36,.03,6.2),Color("5b2c86"))
	for i in 5:
		Props.part(self,"box",Vector3(0,.03,-.6+i*1.18),Vector3(.42,.022,.42),Color("e0782f")).rotation.y=PI/4
	Props.part(self,"box",Vector3(0,.04,5.55),Vector3(3.6,.05,1.),Color("e0782f"))
	Props.label(self,"SORTIE",Vector3(0,.1,5.55),.40,Color.WHITE).rotation.x = -PI/2
	for x: float in [-GAP,GAP,18.9]:
		glow.append_array(_chandelier(Vector3(x,5.35,-1.2),1.35))
	_smoke(Vector3(MIDDLE,3.2,-2.5),Vector3(WIDE*.45,1.4,2.2),16)
	for x: float in [0.,13.]:
		Props.lamp(self,Vector3(x,5.4,1.4),Color("ffd9a8"),13,1.2)


## Applique : un losange d'or, un cœur orange.
func _sconce(p: Vector3, side: float) -> void:
	Props.part(self,"box",p,Vector3(.1,.72,.72),GOLD,true).rotation.x = PI/4
	Props.part(self,"box",p-Vector3(.05*side,0,0),Vector3(.1,.52,.52),Color("e0782f")).rotation.x = PI/4
	glow.append(Props.part(self,"ball",p-Vector3(.14*side,0,0),Vector3.ONE*.26,GOLD,true))


# --- Le coin réservé --------------------------------------------------------------

func _private_corner() -> void:
	_portrait(PAINTING,1.12)
	Props.lamp(self,PAINTING+Vector3(0,1.6,1.6),Color("ffd48a"),4.5,1.7)
	# La petite lampe à tableau, au-dessus du cadre.
	Props.part(self,"drum",PAINTING+Vector3(0,1.62,.42),Vector3(.16,.95,.16),GOLD,true).rotation.z = PI/2
	Props.part(self,"box",PAINTING+Vector3(0,1.62,.2),Vector3(.08,.08,.45),GOLD)
	# Un cordon tient le lapin à distance : sous le cadre, il passait derrière.
	Props.solid(self,Vector3(PAINTING.x,1,-5.05),Vector3(3.5,2,1.3))
	for s in [-1,1]:
		_post(Vector3(PAINTING.x+1.55*s,0,-4.62))
	for i in 25:
		var t := i/24.
		Props.part(self,"ball",Vector3(PAINTING.x+lerpf(-1.5,1.5,t),1.06-.3*sin(t*PI),-4.62),Vector3.ONE*.15,Color("d3283d"))
	# Une niche : deux colonnes, un rideau de chaque côté, la double porte au fond.
	for s in [-1,1]:
		var x: float = DOOR.x+1.75*s
		Props.solid(self,Vector3(x,3,-4.75),Vector3(.8,6,2.2))
		Props.part(self,"box",Vector3(x,2.9,-4.85),Vector3(.72,5.8,1.9),PLUM)
		Props.part(self,"drum",Vector3(x,2.75,-3.85),Vector3(.62,5.1,.62),Color("5d3580"))
		for y in [.16,5.2]:
			Props.part(self,"drum",Vector3(x,y,-3.85),Vector3(.86,.32,.86),GOLD)
		Props.part(self,"drum",Vector3(x,.42,-3.85),Vector3(.72,.12,.72),GOLD,true)
		_drape(Vector3(DOOR.x+1.12*s,0,-4.5),.5,4.7,Color("7c2f63"))
		Props.part(self,"box",DOOR+Vector3(.52*s,1.65,.05),Vector3(1.02,3.3,.14),Color("3c2130"))
		for y in [.95,2.35]:
			Props.part(self,"box",DOOR+Vector3(.52*s,y,.13),Vector3(.72,1.1,.05),Color("5b3144"))
			Props.part(self,"box",DOOR+Vector3(.52*s,y,.12),Vector3(.8,1.18,.04),GOLD)
		Props.part(self,"ball",DOOR+Vector3(.12*s,1.62,.22),Vector3.ONE*.15,GOLD,true)
		_post(Vector3(DOOR.x+REACH*s,0,ROPE_Z))
	Props.part(self,"box",Vector3(DOOR.x,5.15,-4.05),Vector3(4.3,.62,.5),PLUM)
	Props.part(self,"box",Vector3(DOOR.x,4.8,-4.),Vector3(4.4,.1,.62),GOLD,true)
	Props.label(self,"BUREAU",Vector3(DOOR.x,5.15,-3.76),.44,GOLD)
	Props.label(self,"PRIVÉ",DOOR+Vector3(0,3.62,.2),.26,Color("ffe2b0"))
	Props.part(self,"box",Vector3(DOOR.x,.014,-3.1),Vector3(2.3,.03,5.),GOLD)
	Props.part(self,"box",Vector3(DOOR.x,.022,-3.1),Vector3(2.1,.032,5.),Color("8d2b3f"))
	for i in 30:
		_rope.append(Props.part(self,"ball",Vector3.ZERO,Vector3.ONE*.17,Color("d3283d")))
	_hang(1. if Game.office_open else 0.)
	if not Game.office_open:
		_barrier = Props.solid(self,Vector3(DOOR.x,1,ROPE_Z),Vector3(2.9,2,.3))
	lionel = Lionel.new()
	lionel.plant(self,world,Vector3(16.1,0,-2.75),PI+.12)
	lionel.unhook = _unhook
	lionel.listen()
	Props.pillar(self,lionel.position,.95,3.)
	Props.lamp(self,Vector3(14.6,3.6,-.4),Color("ffb878"),6.5,1.5)
	# On sait dès l'entrée qu'il y a quelque chose à droite.
	Props.label(self,"Salon privé →",Vector3(PAINTING.x-.35,5.2,-5.2),.46,Color("ff9ec4"))
	_sofa(Vector3(18.9,0,-4.35))
	Props.lamp(self,Vector3(18.9,3.2,-1.6),Color("ffc98a"),6.,1.4)


## Un poteau doré à boule.
func _post(p: Vector3) -> void:
	Props.pillar(self,p,.2,1.3)
	Props.part(self,"drum",p+Vector3.UP*.06,Vector3(.6,.12,.6),GOLD)
	Props.part(self,"drum",p+Vector3.UP*.6,Vector3(.13,1.1,.13),GOLD)
	Props.part(self,"drum",p+Vector3.UP*1.08,Vector3(.24,.12,.24),GOLD,true)
	Props.part(self,"ball",p+Vector3.UP*1.27,Vector3.ONE*.28,GOLD,true)


## Le cordon : tendu d'un poteau à l'autre (0), ou pendu au poteau de gauche (1).
func _hang(open_by: float) -> void:
	var from := Vector3(DOOR.x-REACH,1.06,ROPE_Z)
	var to := Vector3(DOOR.x+REACH,1.06,ROPE_Z)
	for i in _rope.size():
		var t := float(i)/(_rope.size()-1)
		var taut := from.lerp(to,t)+Vector3.DOWN*.42*sin(t*PI)
		var loose := from+Vector3(.1+.1*sin(t*PI),-.98*t,.14)
		_rope[i].position = taut.lerp(loose,open_by)
	# L'agrafe dorée, au bout.
	_rope[-1].material_override = Props.material(GOLD,true)


## Lionel décroche le cordon : la caméra s'approche, le passage est libre.
func _unhook() -> void:
	busy = true
	var close := _approach(Vector3(DOOR.x-.6,3.4,3.6),Vector3(DOOR.x+.5,1.7,-4),46,.9)
	await get_tree().create_timer(1.).timeout
	await lionel.grab(to_global(Vector3(DOOR.x+REACH,1.15,ROPE_Z)),.6).finished
	Music.sfx("lever")
	lionel.gesture("D","croises",.7)
	await create_tween().tween_method(_hang,0.,1.,.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).finished
	Music.sfx("catch")
	Game.office_open = true
	Game.save()
	Game.changed.emit()
	if _barrier:
		_barrier.queue_free()
	await get_tree().create_timer(.7).timeout
	eye.make_current()
	close.queue_free()
	busy = false


## Banquette de velours et table basse, où quelqu'un a oublié son cigare.
func _sofa(p: Vector3) -> void:
	# Un tapis rond, puis la banquette dos au mur du fond.
	Props.part(self,"drum",p+Vector3(0,.012,1.3),Vector3(5.,.024,3.6),GOLD)
	Props.part(self,"drum",p+Vector3(0,.02,1.3),Vector3(4.76,.03,3.36),Color("5b2c86"))
	var seat := Node3D.new()
	add_child(seat)
	seat.position = p
	seat.rotation.y = PI/2
	Props.solid(seat,Vector3(.45,.5,0),Vector3(1.3,1.,3.))
	Props.part(seat,"box",Vector3(.4,.34,0),Vector3(1.2,.46,2.9),Color("8d2b3f"))
	Props.part(seat,"box",Vector3(.98,.95,0),Vector3(.34,1.3,2.9),Color("7a2438"))
	for i in 3:
		Props.part(seat,"ball",Vector3(.32,.6,(i-1)*.92),Vector3(1.05,.34,.96),Color("a8364c"))
		Props.part(seat,"ball",Vector3(.8,1.08,(i-1)*.92),Vector3(.34,.96,.96),Color("a8364c"))
	for s in [-1,1]:
		Props.part(seat,"drum",Vector3(.42,.62,1.5*s),Vector3(.44,1.2,.44),Color("8d2b3f")).rotation.z = PI/2
		Props.part(seat,"ball",Vector3(-.2,.62,1.5*s),Vector3(.1,.38,.38),GOLD,true)
	var table := Vector3(-1.4,0,0)
	Props.pillar(seat,table,.5,.6)
	Props.part(seat,"drum",table+Vector3.UP*.3,Vector3(.16,.6,.16),GOLD)
	Props.part(seat,"drum",table+Vector3.UP*.04,Vector3(.6,.08,.6),GOLD)
	Props.part(seat,"drum",table+Vector3.UP*.62,Vector3(1.1,.08,1.1),PLUM)
	Props.part(seat,"drum",table+Vector3.UP*.6,Vector3(1.18,.05,1.18),GOLD,true)
	Props.part(seat,"drum",table+Vector3(.18,.69,.1),Vector3(.32,.07,.32),Color("d9d2ea"))
	Props.part(seat,"drum",table+Vector3(.32,.76,.16),Vector3(.07,.34,.07),Color("6b4027")).rotation = Vector3(0,.4,1.2)
	Props.part(seat,"ball",table+Vector3(.47,.82,.1),Vector3.ONE*.08,Color("ff7b2e"),true)
	for i in 4:
		var card := Props.part(seat,"box",table+Vector3(-.3+.13*i,.672+.004*i,-.14+.05*i),Vector3(.16,.012,.24),Color("fff4d6"))
		card.rotation.y = .3-.25*i
	_smoke(p+Vector3(0,1.3,1.),Vector3(.12,.5,.12),7,.55)


# --- Le tableau -------------------------------------------------------------------

func examine_painting() -> void:
	var front := PAINTING+Vector3(0,-.66,0)
	# On le laisse regarder ; une seule bulle, sous le cadre.
	await examine("Le tableau",["Un personnage en haut-de-forme, de dos, seul devant la lune. Il cache quelque chose derrière lui."],[
		[front+Vector3(0,.15,5.7),front,42.],
		[front+Vector3(0,.05,5.),front+Vector3(0,.04,0),42.]],2.2)


func _enter_office() -> void:
	busy = true
	world.player.set_controls_enabled(false)
	await Transition.play(func():
		office = preload("res://scripts/casino/office.gd").new()
		add_child(office)
		office.open(world,self))
	world.player.set_controls_enabled(true)


## Appelée par le Bureau quand on en ressort.
func back_from_office() -> void:
	world.player.set_controls_enabled(false)
	await Transition.play(func():
		office.queue_free()
		office = null
		eye.make_current()
		world.player.arrive(global_position+Vector3(DOOR.x,.35,-2.3),global_position+Vector3(DOOR.x,0,5))
		world.player.set_view(Vector3(-34.4,0,0)))
	world.player.set_controls_enabled(true)
	busy = false


# --- Les jeux ---------------------------------------------------------------------

func _machine(p: Vector3, color: Color) -> void:
	seats.append(p+Vector3(0,0,1.95))
	Props.solid(self,p+Vector3.UP*2.,Vector3(3.25,4,1.92))
	var gold := Color("ffbd48")
	Props.part(self,"box",p+Vector3(0,.12,.05),Vector3(3.5,.24,1.7),gold)
	Props.part(self,"box",p+Vector3(0,1.75,0),Vector3(3.3,3.5,1.45),color)
	for side in [-1,1]:
		Props.part(self,"drum",p+Vector3(1.68*side,1.75,.62),Vector3(.2,3.5,.2),gold)
	Props.part(self,"box",p+Vector3(0,2.30,.72),Vector3(3.12,1.31,.2),gold,true)
	Props.part(self,"box",p+Vector3(0,1.28,.97),Vector3(3.28,.35,.73),PLUM)
	Props.part(self,"drum",p+Vector3(0,1.52,1.1),Vector3(.68,.18,.52),Color("ff4e50"),true)
	Props.label(self,"7 7 7",p+Vector3(0,3.41,.84),.55,gold)
	for i in 3:
		var at := p+Vector3(.97*(i-1),2.3,.87)
		Props.part(self,"box",at,Vector3(.9,1.1,.12),Color("fff4d6"),true)
		var symbol := Sprite3D.new()
		symbol.texture = load(FishDB.image_path([0,8,4][i]))
		symbol.pixel_size = .85/symbol.texture.get_width()
		symbol.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		symbol.position = at+Vector3.BACK*.08
		add_child(symbol)
	for j in 10:
		glow.append(Props.part(self,"ball",p+Vector3(-1.43+j*.315,3.82,.81),Vector3.ONE*.17,gold,true))
	Props.lamp(self,p+Vector3(0,2,2.),color,5.,1.9)

## Table de roulette : tapis violet, roue dorée et croupier absent (il est en pause).
func _roulette(p: Vector3) -> void:
	seats.append(p+Vector3(0,0,1.95))
	Props.solid(self,p+Vector3.UP*.5,Vector3(3.4,1.,1.9))
	var gold := Color("ffbd48")
	Props.part(self,"box",p+Vector3(0,.45,0),Vector3(3.4,.9,1.9),PLUM)
	Props.part(self,"box",p+Vector3(0,.93,0),Vector3(3.3,.06,1.8),Color("6a3aa0"))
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
	Props.lamp(self,p+Vector3(0,2.2,1.5),Color("c79bff"),5.,1.6)

## Tableau de la course de poissons : quatre couloirs d'eau sur un grand panneau.
func _race_board(p: Vector3) -> void:
	seats.append(p+Vector3(0,0,1.95))
	Props.solid(self,p+Vector3.UP*2.,Vector3(3.25,4,1.2))
	var gold := Color("ffbd48")
	Props.part(self,"box",p+Vector3(0,1.9,0),Vector3(3.3,3.8,.8),Color("5d3589"))
	Props.part(self,"box",p+Vector3(0,2.2,.42),Vector3(2.9,2.0,.06),Color("2f7fa4"),true)
	for i in 4:
		Props.part(self,"box",p+Vector3(0,1.45+i*.5,.46),Vector3(2.8,.03,.03),Color(1,1,1,.6),true)
		var fish := Sprite3D.new()
		fish.texture = load(FishDB.image_path([0,3,2,11][i]))
		fish.pixel_size = .4/fish.texture.get_width()
		fish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fish.position = p+Vector3(-1.1+.55*i,1.45+i*.5+.22,.5)
		add_child(fish)
	Props.part(self,"box",p+Vector3(1.2,2.2,.47),Vector3(.05,2.,.03),Color.WHITE,true)
	Props.label(self,"COURSE DE POISSONS",p+Vector3(0,3.55,.45),.34,gold)
	Props.part(self,"box",p+Vector3(0,.55,.75),Vector3(2.4,.9,.7),PLUM)
	for j in 10:
		glow.append(Props.part(self,"ball",p+Vector3(-1.43+j*.315,3.86,.45),Vector3.ONE*.17,gold,true))
	Props.lamp(self,p+Vector3(0,2,2.),Color("8e64bb"),5.,1.9)

## Plante en pot dans un coin de l'entrée.
func _plant(p: Vector3) -> void:
	Props.solid(self, p + Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 0.9))
	var pot: Node3D = preload("res://assets/models/plante_en_pot.glb").instantiate()
	add_child(pot)
	pot.position = p
	pot.rotation.y = p.x
	Toon.apply(pot)


func _hide_curio() -> void:
	var curios := world.get_node_or_null("Curios")
	var entry: Dictionary = preload("res://scripts/curios.gd").entry_of("soucis")
	if curios == null or entry.is_empty():
		return
	curio_spot = entry.pos
	curio = Node3D.new()
	add_child(curio)
	# Sur son petit socle, bien dégagé, à côté de la plante du salon.
	Props.pillar(self,curio_spot,.55,.5)
	Props.part(self,"drum",curio_spot+Vector3.UP*.2,Vector3(1.05,.4,1.05),PLUM)
	Props.part(self,"drum",curio_spot+Vector3.UP*.4,Vector3(1.15,.06,1.15),GOLD,true)
	curio.position = curio_spot+Vector3.UP*.43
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
	var step := int(age*4) if Game.motion else 0
	if step != light_step:
		light_step = step
		for i in glow.size():
			glow[i].material_override = Props.material(Color("fff7c0") if (i+step)%3 else Color("ffaa5f"),true)
	hint.visible = not (world.fishing or busy or lionel.talking or Dialogue.active)
	if not office:
		_hover(not hint.visible)
	else:
		_tip.hide()
	var here := to_local(world.player.global_position)
	near = _nearest(here)
	eye.position.x = lerpf(eye.position.x,clampf(here.x,PAN.x,PAN.y),1.-exp(-4.*delta))
	_flash_left -= delta
	if _flash_left > 0.0:
		Ink.button_prompt(hint, _flash)
		return
	Ink.button_prompt(hint, "[E]   Jouer" if near >= 0 else {
		EXIT: "[E]   Sortir", CURIO: "[E]   Examiner", PICTURE: "[E]   Examiner le tableau",
		BOUNCER: "[E]   Parler à " + Lionel.TITLE, OFFICE: "[E]   Entrer dans le Bureau"}.get(near, ""))


func idle() -> bool:
	return office.idle() if office else not (busy or lionel.talking)


## Ce que le lapin a sous la main : un jeu (son rang), ou l'un des autres lieux.
func _nearest(here: Vector3) -> int:
	var flat := Vector2(here.x, here.z)
	if curio and flat.distance_to(Vector2(curio_spot.x, curio_spot.z)) < 1.8:
		return CURIO
	if here.z > 4:
		return EXIT
	if Game.office_open and absf(here.x - DOOR.x) < 1.3 and here.z < ROPE_Z - 0.2:
		return OFFICE
	if flat.distance_to(Vector2(lionel.position.x, lionel.position.z)) < 2.9 or (not Game.office_open and absf(here.x - DOOR.x) < 1.3 and here.z < ROPE_Z + 1.4):
		return BOUNCER
	if flat.distance_to(Vector2(PAINTING.x, PAINTING.z)) < 2.4:
		return PICTURE
	for i in seats.size():
		if here.distance_to(seats[i]) < 2.26:
			return i
	return NOTHING


func _unhandled_input(event: InputEvent) -> void:
	if not world or world.fishing or Transition.busy or busy or lionel.talking or Dialogue.active:
		return
	if not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	if near == EXIT:
		world.player.set_process_unhandled_input(true)
		world.leave_room()
		return
	match near:
		NOTHING: pass
		CURIO: _examine_curio()
		PICTURE: examine_painting()
		BOUNCER: lionel.talk_to()
		OFFICE: _enter_office()
		_: world._play_slots(near)
