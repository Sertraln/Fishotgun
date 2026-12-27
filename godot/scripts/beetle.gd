class_name Beetle
extends Node3D
## Scarabert, le scarabée explorateur, sur la rive sud de la Grande Mâchoire, près du pont.
## Contre des poissons, il cède sa pioche volcanique, puis réveille le gué du volcan.
## L'avancement est dans Game.quest et Game.given ; modèles : tools/scarabee.py.

const SPOT := Volcano.BEETLE
const TITLE := "Scarabert"
## Le bleu de sa carapace, éclairci pour se lire sur le papier.
const TINT := Color("8fa2ff")
const PITCH := 0.7
const LOOK := preload("res://assets/models/scarabee.glb")
const PICKAXE := preload("res://assets/models/pioche_volcanique.glb")

var world: Node3D
var _head: Node3D
var _body: Node3D
var _pick: Node3D
var _clock := 0.0
var _talking := false
var _actor: Attention
var _look := Vector3.ZERO
var _lids: Array[MeshInstance3D] = []


func plant(w: Node3D) -> void:
	name = "Beetle"
	world = w
	w.add_child(self)
	w._place_on_ground(self, SPOT.x, SPOT.y)
	rotation.y = PI
	var look := LOOK.instantiate()
	add_child(look)
	Toon.apply(look)
	Toon.as_character(look)
	Toon.outline(look)
	_head = look.find_child("Tete", true, false)
	_body = look.find_child("Corps", true, false)
	add_child(Toon.blob_shadow(1.2))
	get_child(-1).position.y = 0.04
	Props.pillar(self, Vector3.ZERO, 0.45, 1.8)
	_sew_lids()
	_actor = Attention.give(self, w, 2.85, func(look: Vector3): _look = look, _wear, "Beetle")
	var talk := Interactable.new()
	talk.name = "Talk"
	talk.prompt = "[E]   Parler à %s" % TITLE
	talk.radius = 3.4
	add_child(talk)
	talk.interacted.connect(func(_by): talk_to())
	_plant_rock()
	Game.changed.connect(refresh)
	refresh()


## Des paupières qui se ferment : ses yeux sont sculptés d'un bloc avec sa tête.
func _sew_lids() -> void:
	for side: float in [-1.0, 1.0]:
		var lid := MeshInstance3D.new()
		lid.mesh = SphereMesh.new()
		lid.mesh.radial_segments = 16
		lid.mesh.rings = 8
		lid.material_override = Props.material(Color("5361a6"))
		_head.add_child(lid)
		lid.position = Vector3(0.225 * side, 0.375, -0.5)
		lid.rotation.y = -0.42 * side
		lid.scale = Vector3(0.29, 0.3, 0.13)
		lid.hide()
		_lids.append(lid)


func _wear(look: String) -> void:
	for lid in _lids:
		lid.visible = look == "blink"


## La pioche, plantée dans un rocher à côté de lui tant qu'il ne l'a pas donnée.
func _plant_rock() -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = Props.rock(5)
	rock.material_override = Props.material(Color("82727a"))
	world.add_child(rock)
	rock.name = "PickaxeRock"
	world._place_on_ground(rock, SPOT.x + 2.3, SPOT.y - 0.5, 0.2)
	rock.scale = Vector3(1.05, 0.72, 0.9)
	Props.hull(world, rock)
	_pick = pickaxe()
	world.add_child(_pick)
	_pick.name = "Pickaxe"
	# Le fer mord la pierre, le manche en l'air.
	_pick.global_position = rock.global_position + Vector3(0.62, 1.98, 0.35)
	_pick.rotation = Vector3(0.12, 0.0, PI - 0.42)
	_pick.scale = Vector3.ONE * 1.15


static func pickaxe(inked := true) -> Node3D:
	var made := PICKAXE.instantiate() as Node3D
	Toon.apply(made)
	if inked:
		Toon.outline(made)
		return made
	for mi: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		_plain(mi)
	made.rotation.z = -0.6
	return made


## En vignette, le contour mangerait tout. Il est porté par la matière commune : on en prend une copie.
static func _plain(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var plain := mi.get_active_material(s).duplicate()
		plain.next_pass = null
		mi.set_surface_override_material(s, plain)


## Sa tête seule, pour les parchemins de quête.
static func head(root: Node3D) -> void:
	var look := LOOK.instantiate()
	root.add_child(look)
	Toon.apply(look)
	Toon.outline(look)
	var top := look.find_child("Tete", true, false) as MeshInstance3D
	root.set_meta("focus", top.transform * top.get_aabb())


func refresh() -> void:
	_pick.visible = not Game.has_pickaxe()


func _process(delta: float) -> void:
	_clock += delta
	# Il respire ; le reste vient d'Attention.
	_body.scale.y = 1.0 + 0.018 * sin(_clock * 2.4)
	_head.position.y = 1.08 + 0.02 * sin(_clock * 2.4 - 0.5)
	_head.rotation = _look + Vector3(0, 0, 0.03 * sin(_clock * 1.3))


## « 2 Poissons-pierre et 1 Koï Magma ».
static func wish(left: Dictionary) -> String:
	var parts: PackedStringArray = []
	for id: String in left:
		var title: String = FishDB.get_fish(FishDB.index_of(id)).name
		if left[id] > 1:
			title = title.replace("Poisson-", "Poissons-")
		parts.append("%d %s" % [left[id], title])
	return " et ".join(parts)


func talk_to() -> void:
	if _talking or Dialogue.active or Transition.busy or world.travelling:
		return
	# Il va donner sa pioche, ou réveiller les pierres : de grandes scènes.
	if Game.quest_slots() and world.held_up():
		return
	_talking = true
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	match Game.quest:
		0: await _meet()
		Game.QUEST_DONE: await _say(["Les pierres tiennent bon ! Saute de l'une à l'autre, le volcan est au bout.", "Moi, je surveille d'ici. Quelqu'un doit bien prendre des notes."])
		_: await _collect()
	_step_back()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_controls_enabled(true)
	_talking = false


## Le gros plan s'ouvre à la première réplique et reste jusqu'à la fin, ou jusqu'à la prochaine scène.
func _step_in() -> void:
	world.hud.set_overlay_visible(false)
	_actor.converse()


func _step_back() -> void:
	_actor.release()
	world.hud.set_overlay_visible(true)


func _say(lines: PackedStringArray) -> void:
	_step_in()
	await Dialogue.say(TITLE, lines, PITCH)


func _meet() -> void:
	await _say([
		"Halte-là, l'oreillard ! Scarabert, explorateur. Six pattes, zéro vertige.",
		"Je dois atteindre ce volcan. Hélas, l'eau bout, et ma carapace n'est pas garantie contre la cuisson.",
		"Pêche-moi dans ce lac %s. Je te donnerai ma pioche volcanique, celle qui est plantée là." % wish(Game.QUESTS[1])])
	if await Dialogue.ask(TITLE, "Marché conclu ?", ["Marché conclu !", "Plus tard"], PITCH) != 0:
		return
	Game.quest = 1
	Game.save()
	await _say(["Parfait ! Lance ta ligne d'ici. Les Poissons-pierre pullulent, la Koï est plus discrète."])


func _collect() -> void:
	var slots := Game.quest_slots()
	_step_in()
	if slots.is_empty():
		var lines: PackedStringArray = ["Il me manque encore %s. Tout ça nage dans ce lac !" % wish(Game.quest_left())]
		if Game.quest == 2:
			lines = ["Le Cœlacanthe d'Obsidienne ! Il dort dans la grotte, tout au bout du chemin noir, au sud-ouest du lac."]
			lines.append("Il se fait prier : reste devant l'étang, il finira par passer." if Game.cave_open else "L'entrée est bouchée par des éboulis. Ta pioche n'en fera qu'une bouchée.")
		await _say(lines)
		return
	var offer := {}
	for i in slots:
		offer[Game.bag[i].id] = offer.get(Game.bag[i].id, 0) + 1
	if await Dialogue.ask(TITLE, "Je vois %s dans ton sac… C'est pour moi ?" % wish(offer), ["Tiens, cadeau !", "Pas touche"], PITCH) != 0:
		return
	var ford: Ford = world.get_node("Ford")
	ford.waiting = Game.quest == 2
	var complete := Game.hand_over()
	Music.sfx("coins")
	if not complete:
		ford.waiting = false
		await _say(["Merci bien ! Il me manque encore %s." % wish(Game.quest_left())])
	elif Game.quest == 2:
		await _reward()
	else:
		await _wake(ford)


func _reward() -> void:
	await _say(["Quelles bêtes splendides ! Chose promise, chose due : à toi la pioche."])
	_step_back()
	await Obtained.show_off(world, "Pioche volcanique", "Elle fend la roche de lave comme du beurre.", func(root: Node3D): root.add_child(pickaxe()))
	world.player.set_controls_enabled(false)
	await _say([
		"Suis le chemin noir jusqu'au bout, au sud-ouest du lac. Une grotte y est bouchée par des éboulis.",
		"Un Cœlacanthe d'Obsidienne y dort depuis des millions d'années. Apporte-le-moi, et je te montrerai comment marcher jusqu'au volcan !"])


func _wake(ford: Ford) -> void:
	await _say([
		"Le Cœlacanthe d'Obsidienne… Soixante millions d'années, et pas une ride !",
		"Les anciens le rendaient au lac pour réveiller les pierres. Recule un peu, et accroche-toi à tes oreilles."])
	_step_back()
	await _offer_back()
	await ford.awaken()
	world.player.set_controls_enabled(false)
	await _say(["Ha ! Voilà ton chemin. Saute bien au milieu, et ne regarde pas l'eau : elle, elle te regarde."])


## Le cœlacanthe retourne au lac, en cloche.
func _offer_back() -> void:
	var fish := FishSprite.make("coelacanthe_obsidienne", 1.8)
	world.add_child(fish)
	var from := global_position + Vector3.UP * 2.2
	var to := Vector3(SPOT.x + 9.0, Volcano.LEVEL, SPOT.y - 4.0)
	var arc := func(t: float):
		fish.global_position = from.lerp(to, t) + Vector3.UP * 3.4 * sin(t * PI)
		fish.rotation.z = -t * 5.0
	arc.call(0.0)
	Music.sfx("jump")
	await create_tween().tween_method(arc, 0.0, 1.0, 1.0).finished
	Splash.burst(world, to, 1.6)
	Music.sfx("splash")
	fish.queue_free()
	await get_tree().create_timer(0.5).timeout
