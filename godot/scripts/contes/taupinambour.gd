class_name Taupinambour
extends Conte
## La Mine : « les cloches qui ne sonnent pas ». Trois taupes coincées qu'on trouve à l'oreille, un code qui ne se lit que
## dans le reflet du Papier Alu, une cloche à repêcher au son, quatre cloches devant la porte violette, et la clé de la
## Grande Boîte. Dessous, tout est noir (echo.gd) : on entend, on tâte, et les scènes se passent de caméra.

const CHIEF := Vector2(8.6, 163.4)
const SMITH := Vector2(3.4, 165.4)
const GOSSIP := Vector2(12.2, 166.2)
## Où tape chaque taupe coincée, dans les galeries ; et où elle attend une fois remontée.
const LOST := [Vector2(-1.88, 230.18), Vector2(92.96, 218.36), Vector2(37.2, 244.26)]
const SAFE := [Vector2(5.4, 171.0), Vector2(8.6, 171.6), Vector2(11.8, 170.4)]
const DOOR := Vector2(-0.5, 170.85)
const SHORE := Vector2(105.6, 246)
const WALL := Vector2(8.6, 257.0)
## Au bord du Papier Alu : trois socles, et la pierre plate d'en face.
const SOCLES := [Vector2(-0.5, 226.6), Vector2(4.6, 221.6), Vector2(11.0, 219.4)]
const STONE := Vector2(29.4, 243.4)
const TINTS := [Color("e5534b"), Color("4b8fe5"), Color("f2c230")]
## Neuf cases chacun, une par bit, de haut en bas : ce qu'on voit sur la pierre, et ce qu'on voit dans l'eau.
const SHOWN := [0b010111010, 0b101010101, 0b111000111]
const CODE := [0b001010110, 0b110011001, 0b010101010]

var _faces: Array[ShaderMaterial] = []
var _dolls: Array[Node3D] = []
var _toc := 0.0
var _turn := 0
## Vrai pendant le quart de seconde où il faut tirer.
var listening := false


func _build() -> void:
	resident("taupe_chef", "Chef des taupes", CHIEF, Vector2(8, 158))
	resident("taupe_forge", "Forgeronne", SMITH, Vector2(6, 160))
	resident("taupe", "Une taupe", GOSSIP, Vector2(9, 160))
	_anvil()
	for i in 3:
		var one := Habitant.give(self, "taupe_dort" if i == 2 else "taupe", "Une taupe", SAFE[i], Vector2(8.5, 163), 0.95)
		only(one, func(): return noted("toc%d" % (i + 1)))
		spot("Toc%d" % (i + 1), under(LOST[i], 1.0), "Creuser", 3.4, _dig.bind(i), func(): return step() == 1 and not noted("toc%d" % (i + 1)))
	for i in 3:
		_socle(i)
	var slab := stand(STONE)
	Props.part(slab, "drum", Vector3(0, 0.08, 0), Vector3(2.4, 0.16, 2.0), Color("aab4c6"))
	# Un petit lapin gravé.
	for one: Array in [[0.0, 0.25, 0.5, 0.62], [0.0, -0.22, 0.36, 0.34], [-0.10, -0.58, 0.11, 0.44], [0.12, -0.56, 0.11, 0.44]]:
		Props.part(slab, "ball", Vector3(one[0], 0.165, one[1]), Vector3(one[2], 0.03, one[3]), Color("6b758e"))
	Props.inked(slab)
	spot("Reflet", slab.global_position + Vector3.UP, "Regarder l'eau", 2.4, func(): await play("mine.pierre_plate"), func(): return step() == 2 and noted("socle1") and noted("socle2") and noted("socle3"))
	spot("MurCode", under(WALL, 1.0), "Toucher le mur", 4.0, _wall, func(): return step() in [1, 2])
	spot("LacEtain", under(SHORE, 1.0), "Repêcher la cloche, à l'oreille", 4.0, _bell, func(): return step() == 3 and not noted("cloche"))
	spot("PorteViolette", under(DOOR, 1.0) , "Examiner la porte", 3.6, _purple, func(): return true)
	spot("GrandeBoite", under(WALL, 1.0), "Monter la clé, et tourner", 4.4, duel, func(): return step() >= 5 and not beaten(key))


## Un point des galeries, sous la montagne.
static func under(at_: Vector2, up := 0.0) -> Vector3:
	return Vector3(at_.x, Cavern.UP + up, at_.y)


func _anvil() -> void:
	var made := stand(SMITH + Vector2(0.5, -1.15))
	Props.part(made, "drum", Vector3(0, 0.25, 0), Vector3(0.6, 0.5, 0.6), Color("8a5a38"))
	Props.part(made, "box", Vector3(0, 0.62, 0), Vector3(0.86, 0.26, 0.42), Color("5c6378"))
	Props.part(made, "ball", Vector3(0.5, 0.66, 0), Vector3(0.5, 0.18, 0.28), Color("5c6378"))
	Props.inked(made)
	Props.pillar(made, Vector3.ZERO, 0.45, 0.8)


func _socle(i: int) -> void:
	var post := stand(SOCLES[i], Props.toward(SOCLES[i], STONE))
	var rock := Color("8a94ab")
	Props.part(post, "box", Vector3(0, 0.18, 0), Vector3(2.7, 0.36, 1.2), rock.darkened(0.2))
	Props.part(post, "box", Vector3(0, 1.62, 0.12), Vector3(2.5, 2.6, 0.7), rock)
	Props.part(post, "box", Vector3(0, 3.0, 0.12), Vector3(1.3, 0.24, 0.9), TINTS[i].darkened(0.15))
	Props.inked(post)
	Props.solid(post, Vector3(0, 1.5, 0.1), Vector3(2.6, 3.0, 0.9))
	var face_ := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.2, 2.2)
	face_.mesh = sheet
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/cases.gdshader")
	paint.set_shader_parameter("tint", TINTS[i])
	face_.material_override = paint
	post.add_child(face_)
	face_.position = Vector3(0, 1.66, -0.25)
	face_.rotation.y = PI
	_faces.append(paint)
	var doll := Node3D.new()
	post.add_child(doll)
	doll.position = Vector3(0, 3.12, 0.12)
	Tresors.put(doll, ["statuette_rouge", "statuette_bleue", "statuette_jaune"][i])
	_dolls.append(doll)
	spot("Socle%d" % (i + 1), post.global_position + Vector3.UP, "Poser la statue", 3.0, _set_doll.bind(i), func(): return step() == 2 and not noted("socle%d" % (i + 1)))


func _set_doll(i: int) -> void:
	note("socle%d" % (i + 1))
	Music.sfx("stone")
	await wait(0.3)
	await play("mine.socle")


## Le décor de l'histoire, dans le noir des galeries (galeries.gd l'appelle en bâtissant la salle).
static func furnish(decor: Node3D) -> void:
	var now := Conte.at("mine")
	if now < 3:
		# Le mur des anciens ferme l'accès à la boîte.
		var rock := Color("8a94ab")
		for i in 15:
			var x := -3.6 + 1.8 * (i % 5)
			Props.part(decor, "box", Vector3(WALL.x + x, 0.75 + 1.45 * int(i / 5.0), WALL.y + 1.6 + 0.12 * (i % 3)), Vector3(1.72, 1.38, 0.9), rock.darkened(0.08 * (i % 3)))
		for g in 3:
			for c in 9:
				Props.part(decor, "box", Vector3(WALL.x - 2.2 + 1.75 * g + 0.42 * (c % 3), 2.6 - 0.42 * int(c / 3.0), WALL.y + 1.08), Vector3(0.36, 0.36, 0.12), Color("3d4456"))
		Props.solid(decor, Vector3(WALL.x, 2.0, WALL.y + 1.7), Vector3(9.0, 4.6, 1.0))
	for i in 3:
		if now >= 1 and not Game.story.has("mine.toc%d" % (i + 1)):
			for k in 9:
				var a := k * 2.4
				var lump := MeshInstance3D.new()
				lump.mesh = Props.rock(k + i * 9)
				lump.material_override = Props.stone(Color("78839c"))
				decor.add_child(lump)
				lump.position = Vector3(LOST[i].x + 0.55 * cos(a) * sqrt(k), 0.3 + 0.12 * (k % 3), LOST[i].y + 0.55 * sin(a) * sqrt(k))
				lump.scale = Vector3.ONE * (0.7 + 0.12 * (k % 4))


func _process(delta: float) -> void:
	var down: bool = world.cave != null and world.cave.has_meta("ahead")
	if down and step() == 1 and not world.travelling:
		# Trois coups, un silence : plus c'est fort, plus c'est près.
		_toc -= delta
		if _toc <= 0.0:
			_turn += 1
			_toc = 0.28 if _turn % 3 else 1.3
			var ear: Vector3 = world.player.global_position
			var near := INF
			for i in 3:
				if not noted("toc%d" % (i + 1)):
					near = minf(near, under(LOST[i]).distance_to(ear))
			if near < 90.0:
				Music.foley("jeton", lerpf(2.0, -34.0, pow(near / 90.0, 0.6)), 0.55)
	if step() == 2 and world.player:
		# Le vrai code n'est dans l'eau que pour qui se tient sur la pierre.
		var stone := Vector3(STONE.x, 0, STONE.y)
		var there: bool = world.players.any(func(one): return ((one.global_position - stone) * Vector3(1, 0, 1)).length() < 2.6)
		for i in 3:
			_faces[i].set_shader_parameter("secret", mirrored(CODE[i]) if there else SHOWN[i])


## L'eau retourne tout de haut en bas : on retourne d'avance, pour que le reflet se lise à l'endroit.
static func mirrored(bits: int) -> int:
	return (bits & 0b111) << 6 | bits & 0b111000 | bits >> 6


func _arrange() -> void:
	for i in 3:
		var set_ := noted("socle%d" % (i + 1)) or step() > 2
		_dolls[i].visible = set_
		_faces[i].set_shader_parameter("shown", SHOWN[i] if set_ else 0)
		if step() != 2:
			_faces[i].set_shader_parameter("secret", SHOWN[i] if set_ else 0)


func _again(id: String) -> void:
	var line := Textes.any(id)
	await _speak(line.get_slice(" | ", 0), [line.get_slice(" | ", 1)])


func talk(who: Habitant) -> void:
	if who.title == "Une taupe":
		folk["Une taupe"] = who
	match step():
		0:
			await play("mine.arrivee")
			await play("mine.demande")
			reach(1)
		1:
			if found(key) < 3:
				await play("mine.cherche")
				return
			await play("mine.statuettes")
			await hand("statuettes")
			reach(2)
		2: await play("mine.miroir_rappel")
		3:
			if not noted("suite"):
				note("suite")
				await play("mine.boite_ouverte")
			elif not noted("cloche"):
				await play("mine.cloches_rappel")
			elif not noted("commande"):
				await play("mine.livraison")
				note("commande")
			else:
				await play("mine.livraison_rappel")
		4:
			await play("mine.livre")
			await fade(func(): Music.sfx("anvil"))
			await play("mine.cle")
			await hand("cle_sardine")
			reach(5)
		_:
			if not beaten(key):
				await play("mine.cle_rappel")
			else:
				await _again("mine.apres" if who.title == "Chef des taupes" else "mine.forge_apres" if who.title == "Forgeronne" else "mine.taupe_apres")


func _dig(i: int) -> void:
	await _speak("", Textes.lines("mine.eboulis"))
	for k in 3:
		Music.sfx("stone")
		await wait(0.35)
	await play("mine.sortie_%d" % (found(key) + 1))
	note("toc%d" % (i + 1))
	if found(key) == 3:
		world.hud.toast(Textes.field("conte.mine.1.pret", "indice"))


func _wall() -> void:
	await play("mine.mur")
	if step() < 2:
		return
	world.hud.set_overlay_visible(false)
	if await MurCode.read(world, CODE):
		Music.sfx("rumble")
		await play("mine.mur_ouvert")
		reach(3)
	else:
		await play("mine.mur_faux")


## À l'oreille : trois tics, et l'on tire au quatrième, celui qui ne sonne pas. Deux fois de suite.
func _bell() -> void:
	var seat: String = world.player._on("interact")
	var won := 0
	var tries := 0
	while won < 2 and tries < 12:
		tries += 1
		world.hud.toast(Textes.one("mine.tics"))
		await wait(1.1)
		var pace := 0.62
		for k in 3:
			Music.foley("jeton", -6.0, 0.8 + 0.12 * k)
			await wait(pace)
		# Le quatrième tic est muet : on a un quart de seconde de chaque côté.
		var late := -0.26
		var hit := INF
		var start := Time.get_ticks_msec()
		listening = true
		while late < 0.40:
			late = (Time.get_ticks_msec() - start) / 1000.0
			if Input.is_action_just_pressed(seat):
				hit = late
				break
			await get_tree().process_frame
		listening = false
		if hit <= 0.30:
			won += 1
			Music.sfx("splash")
			Music.perfect(won)
		else:
			Music.sfx("water")
		await wait(0.5)
	if won < 2:
		return
	note("cloche")
	await play("mine.cloche_repechee")
	await hand("cloche")


func _purple() -> void:
	if step() == 3 and noted("commande"):
		await play("mine.porte_poser")
		note("livree")
		reach(4)
	else:
		await play("mine.porte_violette")
