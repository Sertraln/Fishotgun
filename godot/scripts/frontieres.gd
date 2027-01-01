class_name Frontieres
extends Node3D
## Ce qui ferme les zones : un mur invisible tout autour de chacune (tools/bake_murs.gd), sous ses arches et en bas de ses
## rampes, levé quand elle s'ouvre (portes.gd, ou la commande « open »). Ceux de la Banquise, du volcan et de la Ruche se voient (muraille.gd), et le
## Désert n'en a pas : on y cuit (canicule.gd). Et un filet, pour qui passerait quand même : un lapin surpris dans une
## zone fermée revient là où il était juste avant.

const WALLS := "res://assets/models/murs.scn"
## Si loin du bord d'une zone fermée, on n'est plus contre le mur : on l'a traversé.
const DEEP := 1.5
## Au-dessus, ce sont les pièces (cavern.gd, den.gd).
const ROOMS := 120.0

var world: Node3D
var _walls: Node3D
var _open: Variant
## Dernier endroit permis où chacun a eu les pattes par terre, par joueur.
var _last := {}
var _quiet := 0.0
## La muraille de la Banquise : elle fond quand la zone s'ouvre. Celles du volcan et de la Ruche restent.
var _ice: Muraille
var _oven: Canicule


func plant(w: Node3D) -> void:
	name = "Frontieres"
	world = w
	w.add_child(self)
	_walls = load(WALLS).instantiate()
	add_child(_walls)
	for zone: int in Pays.WALLED + [Pays.GLACE]:
		_ice = Muraille.new(w, (_walls.get_node(Pays.NAMES[zone]).get_child(0) as CollisionShape3D).shape, zone)
	_ice.melt(Game.zone_open(Pays.GLACE))
	_oven = Canicule.new(w)
	add_child(_oven)


func _physics_process(delta: float) -> void:
	if Game.zones != _open:
		var id := Pays.NAMES[Pays.GLACE]
		if _open != null and _open.has(id) != Game.zones.has(id):
			_ice.melt(Game.zones.has(id), world.player.global_position)
		_open = Game.zones.duplicate()
		for body: StaticBody3D in _walls.get_children():
			body.collision_layer = 0 if _open.has(String(body.name)) or body.name == Pays.NAMES[Pays.DESERT] else 1 << 4
	_quiet -= delta
	var away: bool = world.preview or world.interior or world.cave or world.travelling
	for one: CharacterBody3D in world.players:
		var at := one.global_position
		var apart: bool = away or one.flying or one.riding or at.y > ROOMS
		var sand := not apart and not Game.zone_open(Pays.DESERT) and Pays.ward(at.x, at.z) == Pays.DESERT
		_oven.suffer(one, sand, _last.get(one.seat, one.spawn_point), delta)
		if apart:
			continue
		if _inside(at):
			_bring_back(one)
		elif one.is_on_floor() and not sand:
			_last[one.seat] = at
		for i in one.get_slide_collision_count():
			var wall := one.get_slide_collision(i).get_collider() as Node
			if wall and wall.get_parent() == _walls and _quiet <= 0.0:
				_quiet = 6.0
				world.hud.toast("Fermé par ici ! Il doit bien y avoir une grande porte quelque part.", one.seat)


## Vrai en pleine zone fermée ; le Désert se défend tout seul.
func _inside(at: Vector3) -> bool:
	return [Vector2.ZERO, Vector2(DEEP, 0), Vector2(-DEEP, 0), Vector2(0, DEEP), Vector2(0, -DEEP)].all(func(off: Vector2) -> bool:
		var ward := Pays.ward(at.x + off.x, at.z + off.y)
		return ward != Pays.DESERT and not Game.zone_open(ward))


func _bring_back(one: CharacterBody3D) -> void:
	var spot: Vector3 = _last.get(one.seat, one.spawn_point)
	# La zone où il était vient d'être fermée.
	if _inside(spot):
		spot = one.spawn_point
	one.stop_momentum()
	one.velocity = Vector3.ZERO
	one.global_position = spot + Vector3.UP * 0.1
	one.snap_camera()
