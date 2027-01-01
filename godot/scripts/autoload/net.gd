extends Node
## Le multi en ligne : un joueur héberge (P1), les autres le rejoignent avec un code, d'ordinateur à ordinateur.
## On joue tous dans la partie de P1 : ses zones, son histoire, sa bourse et ses armes sont à tout le monde (Game.COMMON).
## Chacun garde son sac, ses appâts et sa pêche. Seul P1 enregistre l'avancée : la partie des autres ne bouge pas.
##
## Le code cache l'adresse de P1 et sa porte. Trois façons d'entrer, de la plus simple à la moins simple :
## 1. sur le même réseau, on trouve P1 en l'appelant à la cantonade ;
## 2. la box de P1 ouvre une porte à la demande (UPnP) : le code suffit ;
## 3. sinon, celui qui rejoint reçoit un code de retour, que P1 tape à son tour : les deux jeux s'envoient des paquets en
##    même temps, et chaque box croit que c'est la sienne qui a appelé l'autre.
## Pour savoir comment on nous voit du dehors, on le demande à un serveur STUN public : il ne reçoit rien d'autre.
## shortcut: derrière une box « symétrique » ou une adresse partagée (4G, certains campus), rien de tout ça ne passe ;
## il faudrait un relais (Steam par exemple) quand le jeu sera distribué.

signal changed
signal failed(why: String)
## On n'arrive pas à entrer tout seul : ce code est à donner à P1.
signal stuck(back: String)
signal started

const VERSION := 6
const PORT := 24816
## Si la porte est prise, on essaie les suivantes.
const DOORS := 8
## Là où P1 écoute ceux du même réseau.
const CALL_PORT := 24815
const HAIL := "fishotgun "
## Sans I, L, O ni U : rien ne se confond quand on dicte le code.
const LETTERS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const SIGNS := 11
## Brouille le code : sinon les parties d'une même maison commenceraient toutes pareil.
const SALT := 0x2a5b7c3e91b4d
## Au bout de ce temps, on donne le code de retour ; et on renonce pour de bon après celui-là (secondes).
const PATIENCE := 6.0
const GIVE_UP := 240.0
const STUN := [["stun.cloudflare.com", 3478], ["stun.l.google.com", 19302]]
const AWAY := "ailleurs"

## Tous les joueurs, P1 d'abord : peer, name, hero, chosen (son histoire a déjà son lapin), ready, scene
## (ce qu'il regarde avec d'autres).
var team: Array[Dictionary] = []
var code := ""
## Ce que P1 doit savoir de son code : « internet » s'il marche partout, « retour » si un ami du dehors aura besoin d'un
## code de retour, « maison » s'il ne marche que sur le même réseau.
var reach := ""
var playing := false
## Où en est chacun, par numéro de connexion : at, yaw, speed, air, place, fishing.
var moves := {}
## Ce que chacun porte : fish, gun, skin.
var loads := {}
## La souris de chacun au choix du lapin, en part d'écran.
var cursors := {}

var _door := PORT
var _ear: PacketPeerUDP
var _upnp: UPNP
var _thread: Thread
## Le numéro de la tentative en cours : ce qui revient trop tard est ignoré.
var _try := 0
## Les tests ne sortent pas de la machine : ni box, ni serveur STUN.
var ask_box := true
## Vers qui P1 envoie des paquets pour que sa box le laisse entrer : [adresse, porte, jusqu'à quand].
var _knocks := []
var _beat := 0.0
var _awake := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, VERSION, _myself()))
	multiplayer.server_disconnected.connect(_stop.bind("P1 a fermé la partie."))
	multiplayer.peer_disconnected.connect(_gone)


func _exit_tree() -> void:
	leave()
	if _thread:
		# Le jeu se ferme pendant qu'on parlait à la box : on ne laisse pas la porte ouverte derrière nous.
		var late: Dictionary = _thread.wait_to_finish()
		if late.box:
			late.box.delete_port_mapping(_door, "UDP")


func on() -> bool:
	return not team.is_empty()


func hosting() -> bool:
	return on() and multiplayer.is_server()


## Ma place dans l'équipe, de 0 à 3.
func seat() -> int:
	return maxi(0, team.find_custom(func(one): return one.peer == multiplayer.get_unique_id())) if on() else 0


func _myself() -> Dictionary:
	return {"peer": multiplayer.get_unique_id(), "name": Game.pseudo, "hero": Kin.hero(), "chosen": Game.started(), "ready": false, "scene": ""}


# --- Ouvrir, rejoindre, partir -------------------------------------------------------------

## Ouvre la partie. Trois secondes au plus, le temps de parler à la box.
func host() -> void:
	leave()
	var attempt := _try
	_door = _free_door(PORT)
	if _door < 0:
		failed.emit("Impossible d'ouvrir la partie : toutes les portes sont prises.")
		return
	var found := await _look_around(_door, true)
	if attempt != _try:
		if found.box:
			found.box.delete_port_mapping(_door, "UDP")
		return
	var peer := ENetMultiplayerPeer.new()
	# Une place de plus que l'équipe : au cinquième, on répond que c'est complet.
	if peer.create_server(_door, Party.MOST) != OK:
		failed.emit("Impossible d'ouvrir la partie.")
		return
	_upnp = found.box
	reach = found.reach
	code = encode(found.address, found.port)
	multiplayer.multiplayer_peer = peer
	team = [_myself()]
	_ear = PacketPeerUDP.new()
	if _ear.bind(CALL_PORT) != OK:
		_ear = null
	changed.emit()


static func _free_door(from: int) -> int:
	for i in DOORS:
		var probe := PacketPeerUDP.new()
		if probe.bind(from + i) == OK:
			probe.close()
			return from + i
	return -1


## Comment on nous voit du dehors, et si la box nous ouvre une porte : {address, port, reach, box}.
func _look_around(door: int, open: bool) -> Dictionary:
	if not ask_box:
		return {"address": _home_address(), "port": door, "reach": "maison", "box": null}
	if _thread:
		_thread.wait_to_finish()
	_thread = Thread.new()
	_thread.start(_scout.bind(door, open, _home_address()))
	while _thread.is_alive():
		await get_tree().process_frame
	var found: Dictionary = _thread.wait_to_finish()
	_thread = null
	return found


## Lent, donc à part : l'image ne doit pas se figer.
static func _scout(door: int, open: bool, home: String) -> Dictionary:
	var made := {"address": home, "port": door, "reach": "maison", "box": null}
	var seen := []
	var voice := PacketPeerUDP.new()
	if voice.bind(door) == OK:
		for one: Array in STUN:
			var said := _ask_stun(voice, one[0], one[1])
			if said:
				seen.append(said)
		voice.close()
	if seen:
		made.address = seen[0][0]
		made.port = seen[0][1]
		# Une porte différente pour chacun : cette box-là ne se laisse pas prendre à revers.
		made.reach = "retour" if seen.all(func(one): return one == seen[0]) else "maison"
	if open:
		var box := UPNP.new()
		if box.discover(600, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and box.get_gateway() and box.get_gateway().is_valid_gateway():
			if box.add_port_mapping(door, door, "Fishotgun", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
				made.box = box
				var address := box.query_external_address()
				# Certains fournisseurs mettent plusieurs maisons derrière une même adresse : la box ouvre, mais rien n'arrive.
				if address.is_valid_ip_address() and not _private(address):
					made.address = address
					made.port = door
					made.reach = "internet"
	return made


static func stun_request() -> PackedByteArray:
	var ask := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xa4, 0x42])
	for i in 12:
		ask.append(randi() & 255)
	return ask


static func _ask_stun(voice: PacketPeerUDP, name_: String, port: int) -> Array:
	var address := IP.resolve_hostname(name_, IP.TYPE_IPV4)
	if address == "":
		return []
	var ask := stun_request()
	for again in 2:
		voice.set_dest_address(address, port)
		voice.put_packet(ask)
		var end := Time.get_ticks_msec() + 500
		while Time.get_ticks_msec() < end:
			while voice.get_available_packet_count() > 0:
				var said := read_stun(voice.get_packet(), ask)
				if said:
					return said
			OS.delay_msec(10)
	return []


## La réponse du serveur STUN : [notre adresse vue du dehors, notre porte], ou rien (RFC 5389).
static func read_stun(said: PackedByteArray, ask: PackedByteArray) -> Array:
	if said.size() < 20 or said[0] != 1 or said[1] != 1 or said.slice(4, 20) != ask.slice(4, 20):
		return []
	var at := 20
	while at + 4 <= said.size():
		var kind := said[at] << 8 | said[at + 1]
		var long := said[at + 2] << 8 | said[at + 3]
		if kind == 0x20 and long >= 8 and at + 12 <= said.size() and said[at + 5] == 1:
			var parts := range(4).map(func(i): return str(said[at + 8 + i] ^ ask[4 + i]))
			return [".".join(parts), (said[at + 6] << 8 | said[at + 7]) ^ 0x2112]
		at += 4 + long + (4 - long % 4) % 4
	return []


func join(typed: String) -> void:
	leave()
	var where := decode(typed)
	if where.is_empty() or where[2] != 0:
		failed.emit("Ce code n'existe pas. Vérifie chaque lettre." if where.is_empty() else "C'est un code de retour : il se tape sur la page de P1.")
		return
	var attempt := _try
	code = tidy(typed)
	# D'abord à la cantonade : à la maison, l'adresse du dehors ne mène souvent nulle part.
	var near := await _hail(attempt)
	if attempt != _try:
		return
	var door := _free_door(PORT + DOORS)
	var mine := {}
	if near:
		where = near
	else:
		mine = await _look_around(door, false)
		if attempt != _try:
			return
	var begun := Time.get_ticks_msec()
	var told := false
	while attempt == _try and not on():
		var peer := ENetMultiplayerPeer.new()
		if peer.create_client(where[0], where[1], 0, 0, 0, maxi(0, door)) != OK:
			_stop("Impossible de joindre cette partie.")
			return
		multiplayer.multiplayer_peer = peer
		var since := Time.get_ticks_msec()
		# Déjà en ligne, on laisse à P1 le temps de nous donner une place.
		while attempt == _try and not on() and Time.get_ticks_msec() - since < PATIENCE * (2000.0 if peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED else 1000.0):
			await get_tree().process_frame
		if attempt != _try or on():
			return
		if mine.get("reach", "maison") != "retour":
			_stop("Personne ne répond. P1 est-il toujours sur sa page ?" if near or not ask_box else "Personne ne répond, et ta box ne permet pas de passer autrement. Essayez l'un chez l'autre, ou que P1 soit celui qui rejoint.")
			return
		if not told:
			told = true
			stuck.emit(encode(mine.address, mine.port, 1))
		if Time.get_ticks_msec() - begun > GIVE_UP * 1000.0:
			_stop("Personne ne répond. P1 a-t-il bien tapé ton code de retour ?")
			return
		peer.close()


## Appelle P1 sur cette machine et sur le réseau de la maison ; [adresse, porte], ou rien.
func _hail(attempt: int) -> Array:
	var voice := PacketPeerUDP.new()
	voice.set_broadcast_enabled(true)
	voice.bind(0)
	for to: String in ["127.0.0.1", "255.255.255.255"]:
		voice.set_dest_address(to, CALL_PORT)
		voice.put_packet((HAIL + code).to_utf8_buffer())
	var end := Time.get_ticks_msec() + 900
	while Time.get_ticks_msec() < end and attempt == _try:
		await get_tree().process_frame
		if voice.get_available_packet_count() > 0:
			var said := voice.get_packet().get_string_from_utf8()
			if said.begins_with(HAIL) and int(said.trim_prefix(HAIL)) in range(PORT, PORT + DOORS):
				return [voice.get_packet_ip(), int(said.trim_prefix(HAIL))]
	return []


## P1 tape le code de retour d'un ami resté dehors : on frappe chez lui pendant qu'il frappe chez nous.
func let_in(typed: String) -> bool:
	var where := decode(typed)
	if not hosting() or where.is_empty() or where[2] != 1:
		return false
	_knocks.append([where[0], where[1], Time.get_ticks_msec() + 45000])
	return true


func leave() -> void:
	_try += 1
	_knocks.clear()
	_in_step = false
	if _upnp:
		_upnp.delete_port_mapping(_door, "UDP")
		_upnp = null
	if _ear:
		_ear.close()
		_ear = null
	var had := on()
	sync()
	_agreed = {}
	team.clear()
	scene = ""
	moves.clear()
	loads.clear()
	cursors.clear()
	playing = false
	code = ""
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if had:
		changed.emit()


func _stop(why: String) -> void:
	leave()
	failed.emit(why)


func _gone(peer: int) -> void:
	moves.erase(peer)
	loads.erase(peer)
	cursors.erase(peer)
	if hosting() and team.any(func(one): return one.peer == peer):
		team = team.filter(func(one): return one.peer != peer)
		_share()


func _process(delta: float) -> void:
	_since -= delta
	if _since <= 0.0:
		_since = EVERY
		sync()
	if hosting() and reach == "retour":
		var out := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
		# La box oublie une porte qui ne sert pas : un petit signe de temps en temps.
		_awake -= delta
		if _awake <= 0.0:
			_awake = 20.0
			out.socket_send(STUN[0][0], STUN[0][1], stun_request())
		_beat -= delta
		if _beat <= 0.0:
			_beat = 0.3
			_knocks = _knocks.filter(func(one): return one[2] > Time.get_ticks_msec())
			for one: Array in _knocks:
				out.socket_send(one[0], one[1], HAIL.to_utf8_buffer())
	while _ear and _ear.get_available_packet_count() > 0:
		if _ear.get_packet().get_string_from_utf8() == HAIL + code:
			_ear.set_dest_address(_ear.get_packet_ip(), _ear.get_packet_port())
			_ear.put_packet((HAIL + str(_door)).to_utf8_buffer())


# --- L'équipe --------------------------------------------------------------------------------

## Je change quelque chose à ma ligne : mon nom, mon lapin, « prêt ».
func tell(what: Dictionary) -> void:
	if not on():
		return
	if hosting():
		_apply(1, what)
	else:
		_change.rpc_id(1, what)


## P1 lance : ceux qui arrivent après entrent directement.
func start() -> void:
	if hosting():
		playing = true
		_share()
		_begin.rpc()


## Deux joueurs dont l'histoire est déjà commencée ont le même lapin.
func clash() -> bool:
	var taken := team.filter(func(one): return one.chosen).map(func(one): return one.hero)
	return taken.any(func(hero): return taken.count(hero) > 1)


func _share() -> void:
	_roster.rpc(team, playing)
	changed.emit()


func _apply(peer: int, what: Dictionary) -> void:
	for one in team:
		if one.peer == peer:
			one.merge(_clean(what), true)
	_share()


## Ce qui vient d'ailleurs n'est cru que s'il a la bonne forme.
static func _clean(what: Dictionary) -> Dictionary:
	var kept := {}
	if what.get("name") is String:
		kept.name = (what.name as String).strip_edges().left(14)
	if what.get("hero") is int:
		kept.hero = clampi(what.hero, 0, 3)
	if what.get("scene") is String:
		kept.scene = (what.scene as String).left(24)
	for key in ["chosen", "ready"]:
		if what.get(key) is bool:
			kept[key] = what[key]
	return kept


@rpc("any_peer", "reliable")
func _hello(version: int, who: Dictionary) -> void:
	if not hosting():
		return
	var peer := multiplayer.get_remote_sender_id()
	var why := "Vous n'avez pas la même version du jeu." if version != VERSION else "La partie est complète." if team.size() >= Party.MOST else ""
	if why:
		_refuse.rpc_id(peer, why)
		return
	if team.any(func(one): return one.peer == peer):
		return
	var one := {"peer": peer, "name": "", "hero": 0, "chosen": false, "ready": false, "scene": ""}
	one.merge(_clean(who), true)
	# C'est l'histoire de P1 qu'on joue : si elle est commencée, on y entre directement, avec un lapin à soi.
	one.chosen = team[0].chosen
	var taken := team.map(func(other): return other.hero)
	if one.hero in taken:
		one.hero = range(4).filter(func(h): return not h in taken)[0]
	team.append(one)
	_share()


@rpc("authority", "reliable")
func _refuse(why: String) -> void:
	_stop(why)


@rpc("any_peer", "reliable")
func _change(what: Dictionary) -> void:
	if hosting():
		_apply(multiplayer.get_remote_sender_id(), what)


@rpc("authority", "reliable")
func _roster(all: Array, begun: bool) -> void:
	team.assign(all)
	playing = begun
	changed.emit()


@rpc("authority", "call_local", "reliable")
func _begin() -> void:
	started.emit()


## Le lapin de chacun est choisi : tous ceux qui attendaient devant le panier continuent leur histoire.
signal settled

@rpc("any_peer", "call_local", "reliable")
func settle() -> void:
	settled.emit()


# --- La partie de P1 -------------------------------------------------------------------------

## Tous les combien on se dit ce qui a changé (secondes).
const EVERY := 0.2
var _since := 0.0
## L'avancée telle qu'on se l'est dite la dernière fois : ce qui en diffère reste à dire.
var _agreed := {}


## J'entre dans la partie de P1 : j'attends qu'il me dise où il en est. Faux s'il est parti entre-temps.
func follow() -> bool:
	_ask.rpc_id(1)
	while on() and not Game.guest:
		await get_tree().process_frame
	return on()


## Dit aux autres ce qui a changé ici. Pendant une scène vécue ensemble, on attend la fin : chacun y reçoit la même chose
## de son côté, et l'apprendre trop tôt la ferait sauter à ceux qui la regardent.
func sync() -> void:
	if not on() or scene or not (hosting() or Game.guest) or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var now := Game.common()
	if _agreed.is_empty():
		_agreed = now
		return
	var news := Common.diff(_agreed, now)
	_agreed = now
	if news and hosting():
		_news.rpc(news)
	elif news:
		_news.rpc_id(1, news)


@rpc("any_peer", "reliable")
func _ask() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not hosting() or not team.any(func(one): return one.peer == peer):
		return
	sync()
	# Au milieu d'une scène, le dernier état dit : la suite arrivera avec les autres nouvelles.
	_state.rpc_id(peer, _agreed if _agreed else Game.common(), Game.day)


@rpc("authority", "reliable")
func _state(all: Dictionary, today: int) -> void:
	if Game.guest:
		return
	var mine := seat()
	# Sur une partie vierge : une clé qui manque ou de travers y reste à sa valeur de départ.
	var blank: Node = Game.get_script().new()
	var clean: Dictionary = blank.common()
	blank.free()
	clean.scales = 0
	Common.merge(clean, all)
	Party.give(0, team[mine].hero)
	Game.visit(clean, maxi(1, today))
	_agreed = clean
	if team[0].chosen:
		tell({"chosen": true})


@rpc("any_peer", "reliable")
func _news(news: Dictionary) -> void:
	var from := multiplayer.get_remote_sender_id()
	if hosting():
		if not team.any(func(one): return one.peer == from):
			return
	elif from != 1 or not Game.guest:
		return
	if _agreed.is_empty():
		_agreed = Game.common()
	# Des deux côtés : ce que je n'ai pas encore dit reste à dire.
	Common.merge(_agreed, news)
	var now := Game.common()
	Common.merge(now, news)
	Game.follow_common(now)
	if hosting():
		Game.save_soon()
		for one in team:
			if not one.peer in [1, from]:
				_news.rpc_id(one.peer, news)


# --- Une scène ensemble ----------------------------------------------------------------------

## La scène que je regarde avec d'autres : « intro », ou « lance:12 » quand le joueur 12 l'a lancée.
## Un seul fait avancer : celui qui l'a lancée, sinon le premier de l'équipe. Les pages (répliques, choix, titres) sont
## comptées pareil chez tous ; ceux qui suivent tournent la leur dès que la sienne est tournée.
var scene := ""
var page := -1
## La dernière page tournée par celui qui mène, et ses réponses, par page.
var passed := -1
var answers := {}
## Celui qui mène passe la scène.
signal cut
## Quelqu'un lance une scène qui nous concerne peut-être aussi.
signal called(what: String)


func enter(what: String) -> void:
	if not on():
		return
	scene = what
	page = -1
	passed = -1
	answers.clear()
	tell({"scene": what})


## J'ouvre une scène et j'y appelle ceux qui ne l'ont pas encore vue.
func invite(what: String) -> void:
	if on():
		enter("%s:%d" % [what, multiplayer.get_unique_id()])
		_call.rpc(scene)


## Attend que tous ceux qui commencent leur histoire soient là, pour la vivre en même temps.
func gather(what: String, limit := 45.0) -> void:
	enter(what)
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while scene and Time.get_ticks_msec() < end and missing():
		await get_tree().process_frame


## Celui qu'on attend encore, comme « P2 ».
func missing() -> String:
	var late := team.find_custom(func(one): return not one.chosen and one.scene != scene)
	return "P%d" % (late + 1) if late >= 0 else ""


func part() -> void:
	if scene:
		scene = ""
		tell({"scene": ""})


## Ceux qui la regardent avec moi, moi compris.
func watchers() -> Array[Dictionary]:
	return team.filter(func(one): return scene and one.scene == scene)


func _head() -> Dictionary:
	var all := watchers()
	var first := all.find_custom(func(one): return one.peer == int(scene.get_slice(":", 1)))
	return all[maxi(0, first)] if all else {}


func leading() -> bool:
	return scene == "" or _head().get("peer", multiplayer.get_unique_id()) == multiplayer.get_unique_id()


func leader() -> String:
	return "P%d" % (team.find(_head()) + 1)


func next_page() -> int:
	page += 1
	return page


func turn(at: int, answer := -1) -> void:
	if scene and leading():
		_turned.rpc(scene, at, answer)


func cut_short() -> void:
	if scene and leading():
		_cut.rpc(scene, page)


@rpc("any_peer", "reliable")
func _turned(what: String, at: int, answer: int) -> void:
	if what == scene and multiplayer.get_remote_sender_id() == _head().get("peer"):
		passed = maxi(passed, at)
		answers[at] = answer


@rpc("any_peer", "call_local", "reliable")
func _cut(what: String, at: int) -> void:
	if what == scene and multiplayer.get_remote_sender_id() == _head().get("peer"):
		page = at
		passed = at
		cut.emit()


@rpc("any_peer", "reliable")
func _call(what: String) -> void:
	if scene == "":
		called.emit(what.left(24))
	elif page < 0 and scene != what and scene.get_slice(":", 0) == what.get_slice(":", 0):
		# Deux joueurs l'ont lancée en même temps : tous suivent celle du mieux placé dans l'équipe.
		var rank := func(peer: int) -> int: return team.find_custom(func(one): return one.peer == peer)
		if rank.call(multiplayer.get_remote_sender_id()) < rank.call(multiplayer.get_unique_id()):
			enter(what.left(24))


# --- En jeu ----------------------------------------------------------------------------------

@rpc("any_peer", "unreliable_ordered")
func move(at: Vector3, yaw: float, speed: float, air: bool, place: String, fishing: bool) -> void:
	if at.is_finite() and is_finite(yaw) and is_finite(speed):
		moves[multiplayer.get_remote_sender_id()] = {"at": at, "yaw": yaw, "speed": speed, "air": air, "place": place, "fishing": fishing}


@rpc("any_peer", "unreliable_ordered")
func point(at: Vector2) -> void:
	if at.is_finite():
		cursors[multiplayer.get_remote_sender_id()] = at


@rpc("any_peer", "reliable")
func carry(fish: String, cm: int, mut: int, gun: String, skin: int) -> void:
	var held := {"id": fish, "cm": clampi(cm, 1, 100000), "mut": clampi(mut, 0, 3)} if FishDB.index_of(fish) >= 0 else {}
	loads[multiplayer.get_remote_sender_id()] = {"fish": held, "gun": gun if Weapons.LIST.has(gun) else "", "skin": clampi(skin, 0, 9)}
	changed.emit()


## Ce qu'on s'annonce pendant le combat d'un boss (scripts/boss/fight.gd, qui vérifie tout ce qui arrive).
signal fought(peer: int, what: String, data: Array)

@rpc("any_peer", "reliable")
func fight(what: String, data: Array) -> void:
	fought.emit(multiplayer.get_remote_sender_id(), what, data)


signal caught(who: int, fish: int)

## Un ami claque des dents : son onde montre aussi le décor chez nous.
@rpc("any_peer", "unreliable")
func clap(at: Vector3) -> void:
	if at.is_finite():
		get_tree().call_group("echo", "ping", at)


@rpc("any_peer", "reliable")
func boast(fish: int) -> void:
	var who := team.find_custom(func(one): return one.peer == multiplayer.get_remote_sender_id())
	if who >= 0 and fish in range(FishDB.count()):
		caught.emit(who, fish)


## L'heure la plus avancée l'emporte : la pause d'un joueur ne retient personne. Le temps qu'il fait est celui de P1.
@rpc("any_peer", "unreliable_ordered")
func clock(hour: float, weather: String, rain_from: float, rain_hours: float) -> void:
	if not is_finite(hour + rain_from + rain_hours):
		return
	var host_says := multiplayer.get_remote_sender_id() == 1
	var ahead := fposmod(hour - Game.time_of_day, 24.0)
	if (host_says and not _in_step) or (ahead > 0.02 and ahead < 12.0):
		var before := Game.time_of_day
		Game.time_of_day = fposmod(hour, 24.0)
		if _in_step and Game.time_of_day < before - 12.0:
			Game.start_new_day()
	if host_says:
		_in_step = true
		Game.weather = "pluie" if weather == "pluie" else "beau"
		Game.rain_from = rain_from
		Game.rain_hours = clampf(rain_hours, 0.0, 6.0)

## Faux tant que P1 n'a pas donné l'heure : la mienne ne compte pas encore.
var _in_step := false


func send_clock() -> void:
	if hosting() or _in_step:
		clock.rpc(Game.time_of_day, Game.weather, Game.rain_from, Game.rain_hours)


# --- Le code ---------------------------------------------------------------------------------

## Genre (2 bits : 0 pour entrer, 1 pour un retour), adresse (32), porte (16), et de quoi repérer une faute de frappe (5).
static func encode(address: String, door: int, kind := 0) -> String:
	var bits := kind
	for part in address.split("."):
		bits = bits << 8 | int(part)
	bits = (bits << 16 | door) ^ SALT
	bits = bits << 5 | _check(bits)
	var made := ""
	for i in SIGNS:
		made = LETTERS[bits & 31] + made
		bits >>= 5
	return tidy(made)


## [adresse, porte, genre], ou rien si le code est faux.
static func decode(typed: String) -> Array:
	var clean := tidy(typed).replace("-", "")
	if clean.length() != SIGNS:
		return []
	var bits := 0
	for letter in clean:
		bits = bits << 5 | LETTERS.find(letter)
	if _check(bits >> 5) != bits & 31:
		return []
	bits = (bits >> 5) ^ SALT
	var address := bits >> 16
	return ["%d.%d.%d.%d" % [address >> 24 & 255, address >> 16 & 255, address >> 8 & 255, address & 255], bits & 65535, bits >> 48 & 3]


## Chaque signe compte, avec un poids impair : une seule lettre fausse se voit toujours.
static func _check(bits: int) -> int:
	var sum := 7
	for i in SIGNS - 1:
		sum += (bits >> 5 * i & 31) * (2 * i + 1)
	return sum & 31


## Le code comme on l'écrit, quoi qu'on ait tapé : minuscules, espaces, O pour zéro.
static func tidy(typed: String) -> String:
	var made := ""
	for letter in typed.to_upper().replace("O", "0").replace("I", "1").replace("L", "1"):
		if letter in LETTERS:
			made += letter
	made = made.left(SIGNS)
	return "-".join([made.left(4), made.substr(4, 4), made.substr(8)].filter(func(part): return part != ""))


static func _private(address: String) -> bool:
	var p := address.split(".")
	var a := int(p[0])
	var b := int(p[1]) if p.size() > 1 else 0
	return a in [10, 127, 0] or (a == 192 and b == 168) or (a == 172 and b in range(16, 32)) or (a == 169 and b == 254) or (a == 100 and b in range(64, 128))


func _home_address() -> String:
	var all := Array(IP.get_local_addresses()).filter(func(one): return one.count(".") == 3 and not one.begins_with("127.") and not one.begins_with("169.254."))
	all.sort_custom(func(a, b): return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return all[0] if all else "127.0.0.1"
