class_name Byzzance
extends Conte
## La Ruche : « la grève ». Le miel déborde dans les rues ; on porte les messages entre les ouvrières et la Reine, on
## ramène cinq pancartes, on lit la dernière ligne du contrat, et tout le monde tire sur la vanne. Puis le Saumon Laqué.

const SQUARE := Vector2(-160, -16)
const THRONE := Vector2(-166.6, -26.6)
const UNION := Vector2(-156.4, -20.6)
const PUMP := Vector2(-177.6, 51.4)
const VALVE := Vector2(-180.2, 55.4)
const ASHORE := Vector2(0.35, 0.94)
const LETTERS := ["r", "e", "p", "o", "s"]
## Où dort chaque porteuse, et sa place devant le palais.
const BEDS := [Vector2(-134, -64), Vector2(-199, -52), Vector2(-150, 16), Vector2(-210, -34), Vector2(-178, -86)]
const ROW := [Vector2(-166.4, -12.6), Vector2(-163.6, -10.8), Vector2(-160.6, -9.8), Vector2(-157.4, -10.0), Vector2(-154.4, -11.2)]
## Le miel dans les rues : place et rayon.
const PUDDLES := [Vector3(-161, -17, 3.9), Vector3(-150, -21, 3.0), Vector3(-176, -20, 3.2), Vector3(-162, -5, 2.4), Vector3(-143, -31, 2.4)]

var _bees: Array[Habitant] = []
var _wheel: Node3D
var _pulls := 0
var _drops: Array[Node3D] = []


func _build() -> void:
	resident("reine", "Reine", THRONE, SQUARE)
	resident("deleguee", "Déléguée", UNION, SQUARE + Vector2(0, 4))
	for i in 5:
		var one := resident("ouvriere", "Une ouvrière", BEDS[i], BEDS[i] + Vector2(2.0 * cos(i * 2.0), 2.0 * sin(i * 2.0)), 0.92)
		_bees.append(one)
		placard(one, LETTERS[i].to_upper())
	var pools := Node3D.new()
	add_child(pools)
	for one: Vector3 in PUDDLES:
		_puddle(pools, one)
	only(pools, func(): return step() < 5)
	# La vanne tourne le dos au lac, où son tuyau plonge ; son volant tourne autour de son axe.
	var post := stand(VALVE, Props.toward(VALVE, VALVE + ASHORE))
	var made: Node3D = load("res://assets/models/vanne_miel.glb").instantiate()
	Toon.apply(made)
	for view: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		var paint := view.get_active_material(0) as ShaderMaterial
		if paint.shader == Toon._shader:
			paint.next_pass = Toon.line()
	post.add_child(made)
	_wheel = Node3D.new()
	_wheel.name = "Volant"
	post.add_child(_wheel)
	_wheel.position = Vector3(0, 1.38, 0)
	made.find_child("Volant*", true, false).reparent(_wheel)
	Props.pillar(post, Vector3.ZERO, 0.8, 2.0)
	var front := post.to_global(Vector3(0, 1.0, -1.0))
	spot("Vanne", front, "Tirer sur la vanne", 3.4, _pull, func(): return step() == 4)
	spot("Sirop", front, "Regarder ce qui brille", 3.4, duel, func(): return step() >= 5 and not beaten(key))


## Sa pancarte : une planche, et une seule lettre.
static func placard(one: Node3D, letter: String) -> void:
	var pole := Node3D.new()
	pole.name = "Pancarte"
	one.add_child(pole)
	pole.position = Vector3(-0.62, 0.55, -0.30)
	pole.rotation.z = 0.10
	Props.part(pole, "drum", Vector3(0, 0.85, 0), Vector3(0.08, 1.9, 0.08), Color("8a5a38"))
	Props.part(pole, "box", Vector3(0, 2.05, 0), Vector3(1.05, 0.95, 0.09), Color("fff4d8"))
	Props.inked(pole)
	for s: float in [-1.0, 1.0]:
		var ink := Props.label(pole, letter, Vector3(0, 2.05, 0.055 * s), 0.78, Color("7a2430"))
		ink.rotation.y = 0.0 if s > 0.0 else PI
		ink.double_sided = false
		ink.outline_size = 0


## Une flaque épouse le sol, au bord épais et rond ; son miel est celui des ruches (shaders/miel_vif.gdshader).
func _puddle(under: Node3D, one: Vector3) -> void:
	const RINGS := [0.0, 0.4, 0.7, 0.82, 0.90, 0.96, 1.0]
	const AROUND := 36
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Elle dort : la sorte 0,5 du miel.
	skin.set_color(Color(0.5, 0.0, 0.0))
	for q: float in RINGS:
		for i in AROUND + 1:
			var a := TAU * i / AROUND
			var r := one.z * q * (1.0 + 0.10 * sin(3.0 * a + one.x) + 0.06 * sin(5.0 * a + one.y))
			var p := Vector2(one.x + cos(a) * r, one.y + sin(a) * r)
			skin.set_uv(p)
			skin.set_smooth_group(0)
			skin.add_vertex(Vector3(p.x, world.ground_height(p.x, p.y) + (0.17 * sqrt(1.0 - pow(q, 5.0)) if q < 1.0 else -0.05), p.y))
	for k in RINGS.size() - 1:
		for i in AROUND:
			var a := k * (AROUND + 1) + i
			var b := a + AROUND + 1
			for id: int in [a, b, b + 1, a, b + 1, a + 1]:
				skin.add_index(id)
	skin.generate_normals()
	var pool := MeshInstance3D.new()
	pool.mesh = skin.commit()
	pool.material_override = ShaderMaterial.new()
	pool.material_override.shader = Toon.ALIVE["miel"]
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.extra_cull_margin = 16.0
	pool.visibility_range_end = 110.0
	under.add_child(pool)
	# Une bulle gonfle dessus. Son propre nœud la garde hors du lot.
	var drop := Node3D.new()
	drop.name = "Bulle"
	under.get_parent().add_child(drop)
	_drops.append(Props.part(drop, "ball", Vector3(one.x + 0.6, world.ground_height(one.x + 0.6, one.y + 0.5) + 0.14, one.y + 0.5), Vector3.ONE * 0.5, Color("ffd257")))
	only(drop, func(): return step() < 5)


## Dans le miel, on marche deux fois moins vite.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if Game.motion and step() < 5:
		for i in _drops.size():
			_drops[i].scale = Vector3.ONE * 0.5 * maxf(0.05, sin(fmod(now * 0.6 + i * 0.37, 1.0) * PI))
	# Pendant un combat, c'est lui qui dit à quelle vitesse on marche.
	for one in world.players if not world.travelling else []:
		var q := Vector2(one.global_position.x, one.global_position.z)
		var stuck: bool = step() < 5 and absf(one.global_position.y - Pays.FLOOR[Pays.RUCHE]) < 3.0 and PUDDLES.any(func(p): return q.distance_to(Vector2(p.x, p.y)) < p.z)
		if stuck != (one.mire < 1.0):
			one.mire = 0.5 if stuck else 1.0


func _arrange() -> void:
	var over := beaten(key)
	var pump := step() == 4
	folk["Reine"].place(true, PUMP + Vector2(-3.4, -2.6) if pump else THRONE, PUMP if pump else SQUARE)
	folk["Déléguée"].place(true, PUMP + Vector2(2.4, -3.0) if pump else UNION, PUMP if pump else SQUARE + Vector2(0, 4))
	for i in _bees.size():
		var home := noted(LETTERS[i])
		_bees[i].place(home or step() == 2, PUMP + Vector2(-5.0 + 2.2 * i, -5.2 - 0.5 * (i % 2)) if pump and i < 3 else ROW[i] if home else BEDS[i], PUMP if pump and i < 3 else SQUARE if home else BEDS[i] + Vector2(1, 1))
		_bees[i].get_node("Pancarte").visible = not over
		_bees[i].rotation.z = 0.0 if home else 0.35


func talk(who: Habitant) -> void:
	match who.title:
		"Reine": await _queen()
		"Déléguée": await _union()
		_: await _bee(who)


func _again(id: String) -> void:
	var line := Textes.any(id)
	await _speak(line.get_slice(" | ", 0), [line.get_slice(" | ", 1)])


func _union() -> void:
	match step():
		0:
			await play("ruche.arrivee")
			await play("ruche.message_1")
			reach(1)
		1:
			if not noted("message"):
				await play("ruche.message_1")
				return
			var said := await ask("Déléguée", "ruche.porter_2")
			if said == 0:
				await play("ruche.reponse_2")
				reach(2)
			elif said > 0:
				await play("ruche.mauvais_ton")
		2:
			if found(key) < 5:
				await play("ruche.cherche")
			else:
				await _spell()
		3: await play("ruche.loupe_rappel")
		4: await play("ruche.vanne_rappel")
		_:
			if beaten(key):
				await _again("ruche.apres")
			else:
				await play("ruche.pret")


## Les lettres, l'une après l'autre. Un mot faux ne coûte rien.
func _spell() -> void:
	var left := ["P", "O", "S", "E", "R"]
	var word := ""
	while left.size() > 1:
		face("Déléguée")
		var said := await Dialogue.ask("Déléguée", Textes.question("ruche.pancartes") + ("   « %s »" % word if word else ""), PackedStringArray(left), folk["Déléguée"].pitch)
		if said < 0:
			return
		word += left.pop_at(said)
	word += left[0]
	if word != "REPOS":
		await play("ruche.mot_faux", {"mot": word})
		return
	await play("ruche.mot_juste")
	reach(3)


func _queen() -> void:
	match step():
		0: await play("ruche.reine_avant")
		1:
			if noted("message"):
				await play("ruche.reponse_1")
				return
			var said := await ask("Reine", "ruche.porter_1")
			if said == 1:
				await play("ruche.reponse_1")
				note("message")
			elif said >= 0:
				await play("ruche.trop_poli" if said == 0 else "ruche.trop_direct")
		2: await play("ruche.reine_seule")
		3:
			if not noted("loupe"):
				await play("ruche.loupe_rappel")
				return
			await play("ruche.contrat")
			await fade(func(): folk["Reine"].place(true, UNION + Vector2(-2.6, 1.0), UNION))
			await play("ruche.excuses")
			await fade()
			reach(4)
		4: await play("ruche.vanne_3")
		_: await _again("ruche.reine_apres") if beaten(key) else await play("ruche.pret")


func _bee(who: Habitant) -> void:
	var i := _bees.find(who)
	folk["Une ouvrière"] = who
	if not noted(LETTERS[i]):
		await _speak("Une ouvrière", [Textes.one("ruche.ouvriere", {}, i)])
		await fade(func(): note(LETTERS[i]))
	else:
		await play("ruche.ouvriere_apres")


func _pull() -> void:
	_pulls += 1
	Music.sfx("lever")
	var go := create_tween()
	go.tween_property(_wheel, "rotation:z", _wheel.rotation.z - (0.25 if _pulls < 5 else TAU), 0.5 if _pulls < 5 else 1.4).set_trans(Tween.TRANS_BACK)
	await go.finished
	folk["Une ouvrière"] = _bees[0]
	await play("ruche.vanne_%d" % mini(_pulls, 5))
	if _pulls >= 5:
		await fade(func(): reach(5))


func _landed(id: String, lake: int) -> void:
	if step() == 3 and lake == Pays.CARAMEL and id == "poisson_loupe" and not noted("loupe"):
		note("loupe")
