class_name CasinoBuilding
extends Interactable

## Où il est posé dans le village.
const SPOT := Vector3(-12, 0, -23)

const BERRY := Color("933653")
const VELVET := Color("522b4a")
const GOLD := Color("ffbf55")
const MINT := Color("59efd4")
const ROSE := Color("ff6995")
var bulbs: Array[MeshInstance3D] = []
var pulse := 0.0
var step := -1
## Battants de la porte, montés sur leurs gonds (gauche, droite).
var doors: Array[Node3D] = []

func _ready() -> void:
	prompt = "[E]   Entrer"
	radius = 3.45
	super._ready()
	# Le centre de l'interaction est la porte, la salle se prolonge derrière.
	get_child(0).position.z = 1.65
	Props.solid(self,Vector3(0,2,-2.62),Vector3(10.3,4.2,5.25))
	Props.part(self,"box",Vector3(0,1.98,-2.7),Vector3(10.4,4.,5.4),BERRY)
	for y in [.23,3.54,4.02]:
		Props.part(self,"box",Vector3(0,y,-2.64),Vector3(10.8,.22,5.6),GOLD)
	for side in [-1,1]:
		var x: float = side*4.35
		Props.part(self,"drum",Vector3(x,2.4,-.54),Vector3(2.,4.8,2.),VELVET)
		Props.pillar(self,Vector3(x,0,-.54),1.,4.8)
		for y in [.32,3.8,4.22,4.66]:
			Props.part(self,"drum",Vector3(x,y,-.54),Vector3(2.16,.13,2.16),GOLD,true)
		for j in 3:
			Props.part(self,"box",Vector3(x+.39*(j-1),2.,.49),Vector3(.13,2.86-absf(j-1)*.52,.13),MINT,true)
		Props.part(self,"ball",Vector3(x,4.94,-.54),Vector3(1.92,1.06,1.92),ROSE,true)
		Props.part(self,"box",Vector3(x,5.78,-.54),Vector3(.64,.64,.64),GOLD,true).rotation.z = PI/4
		for j in 3:
			var pillar: float = side*(1.9+j*.45)
			Props.part(self,"box",Vector3(pillar,1.8,.14),Vector3(.23,3.5,.32),VELVET)
			Props.part(self,"box",Vector3(pillar,1.87,.32),Vector3(.08,3.24,.05),ROSE,true)
		# Battant monté sur un gond côté extérieur, pour pouvoir s'ouvrir vers la rue.
		var hinge := Node3D.new()
		add_child(hinge)
		hinge.position = Vector3(1.41*side,0,.07)
		Props.part(hinge,"box",Vector3(-.69*side,1.47,0),Vector3(1.38,2.85,.13),Color("27364a"))
		Props.part(hinge,"box",Vector3(-1.25*side,1.36,.11),Vector3(.09,.8,.1),GOLD,true)
		doors.append(hinge)
		Props.lamp(self,Vector3(x,2.,1.5),Color("ff809e"),6.,1.5)
	# Derrière les battants, le noir du couloir.
	Props.part(self,"box",Vector3(0,1.47,0),Vector3(2.76,2.85,.006),Color.BLACK,true)
	Props.part(self,"box",Vector3(0,.055,1.75),Vector3(3.4,.09,3.5),GOLD)
	Props.part(self,"box",Vector3(0,.118,1.75),Vector3(3.15,.06,3.5),Color("cf3659"))
	Props.part(self,"box",Vector3(0,3.35,.8),Vector3(7.5,.45,2.25),VELVET)
	Props.part(self,"box",Vector3(0,3.62,.8),Vector3(7.64,.12,2.32),MINT,true)
	for side in [-1,1]:
		for i in 4:
			var foot := Vector3(side*1.91,.02,.65+i*.93)
			Props.pillar(self,foot,.16,1.)
			Props.part(self,"drum",foot+Vector3.UP*.43,Vector3(.09,.86,.09),GOLD)
			Props.part(self,"drum",foot+Vector3.UP*.055,Vector3(.36,.11,.36),VELVET)
			bulbs.append(Props.part(self,"ball",foot+Vector3.UP*.88,Vector3.ONE*.28,GOLD,true))
	for j in 22:
		bulbs.append(Props.part(self,"ball",Vector3(-3.52+.335*j,3.36,1.95),Vector3.ONE*.2,GOLD,true))
	for i in 3:
		Props.part(self,"ball",Vector3(0,5.06,.18+i*.105),Vector3(8.42-i*.34,3.38-i*.31,.58),[GOLD,ROSE,VELVET][i],true)
	Props.label(self,"CASINO",Vector3(0,5.36,.74),1.02,GOLD)
	Props.label(self,"Magouilles",Vector3(0,4.48,.76),.47,MINT)
	for i in 34:
		var a := i*TAU/34.
		bulbs.append(Props.part(self,"ball",Vector3(3.97*cos(a),5.06+1.5*sin(a),.54),Vector3.ONE*.16,Color.WHITE,true))
	for i in 3:
		Props.part(self,"box",Vector3((i-1)*.95,6.85-absf(i-1)*.34,.3),Vector3.ONE*.69,GOLD,true).rotation.z = PI/4
	Props.lamp(self,Vector3(0,3,2.),Color("ffb55e"),6.,2.)

## Les deux battants s'ouvrent vers l'extérieur, restent ouverts « hold » secondes puis claquent.
func swing_doors(hold := 0.9) -> void:
	var tw := create_tween().set_parallel()
	for i in doors.size():
		var side := -1.0 if i == 0 else 1.0
		tw.tween_property(doors[i], "rotation:y", 1.45 * side, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.chain()
	for door in doors:
		tw.tween_property(door, "rotation:y", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(Music.sfx.bind("slam"))


func _process(delta: float) -> void:
	pulse += delta
	var next := int(pulse*5.0) if Game.motion else 0
	if step == next:
		return
	step = next
	for i in bulbs.size():
		bulbs[i].material_override = Props.material([Color("fff7c0"),GOLD,Color("d7604f"),Color("fff7c0")][(i+step)%4],true)
