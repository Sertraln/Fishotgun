extends Node
## Qui joue, de P1 à P4 : le lapin de chacun et sa manette. P1 a le clavier et la souris, ou une manette ;
## les autres ont chacun la leur, qu'ils branchent quand ils veulent.

signal changed

const MOST := 4
const KEYBOARD := -1
## Aucune manette n'a ce numéro : une action réglée dessus n'écoute que le clavier.
const NOBODY := 77
## Ce que chaque joueur fait avec sa propre manette. Le reste (carnets, pause) répond à toutes.
const OWN := ["move_forward", "move_back", "move_left", "move_right", "look_left", "look_right", "look_up", "look_down", "jump", "interact", "sprint", "clac", "hold_prev", "hold_next"]

## La manette de chaque joueur, P1 d'abord.
var pads: Array[int] = [KEYBOARD]
## Pour essayer la coop sur une seule machine (console, « coop ») : le joueur que le clavier et la souris conduisent,
## les autres ayant des manettes qui n'existent pas.
var piloted := 0
const MOCK := 90
## Les appareils touchés, du plus récent au plus ancien : on sait ainsi lequel P1 tenait.
var _recent: Array[int] = [KEYBOARD]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(func(pad: int, on: bool):
		var seat := pads.find(pad)
		if on or seat < 0:
			return
		if seat > 0:
			leave(seat)
		else:
			pads[0] = KEYBOARD
			wire())


func _input(event: InputEvent) -> void:
	var from := source(event)
	if from != NOBODY and _recent[0] != from:
		_recent.erase(from)
		_recent.push_front(from)


## L'appareil d'où vient un geste, ou NOBODY s'il ne compte pas (stick au repos, action des tests).
static func source(event: InputEvent) -> int:
	if event is InputEventMouse and event.device == PadHands.HAND:
		return NOBODY
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		return event.device
	return KEYBOARD if event is InputEventKey or event is InputEventMouseButton else NOBODY


func size() -> int:
	return pads.size()


func several() -> bool:
	return pads.size() > 1


## Le lapin de ce joueur, dans l'ordre de Kin.LIST.
func hero(seat: int) -> int:
	return maxi(0, Kin.LIST.find_custom(func(one): return one.id == (Game.hero if seat == 0 else Game.mates[seat - 1])))


## Tous les lapins joués, P1 d'abord.
func heroes() -> Array[int]:
	var all: Array[int] = []
	for seat in size():
		all.append(hero(seat))
	return all


## Les lapins à l'écran dans une scène : toute l'équipe ici ; en ligne, tous ceux qui la regardent, dans le même ordre
## chez chacun.
func cast() -> Array[int]:
	var far := Net.watchers()
	if far.is_empty():
		return heroes()
	var all: Array[int] = []
	for one in far:
		if not one.hero in all:
			all.append(one.hero)
	return all


## Le joueur qui a fait ce geste : P1 pour le clavier, la souris et les manettes de personne.
func seat_of(event: InputEvent) -> int:
	return maxi(0, pads.find(event.device)) if event is InputEventJoypadButton or event is InputEventJoypadMotion else piloted


## Ce joueur tient une manette, et non le clavier.
func padded(seat: int) -> bool:
	return pads[seat] != KEYBOARD if piloted == 0 else seat != piloted


## Une vraie manette attend de rejoindre : la première, ou -1.
func waiting() -> int:
	if size() >= MOST or Net.on():
		return -1
	var free := Input.get_connected_joypads().filter(func(pad): return not pad in pads and not (not several() and Pad.showing() and pad == Pad.last))
	return free[0] if free else -1


## Le clavier et la souris passent à ce joueur.
func pilot(seat: int) -> void:
	_hand_keys(piloted, seat)
	piloted = seat
	Game.changed.emit()


func _hand_keys(from: int, to: int) -> void:
	for action: String in OWN if from != to else []:
		for event in InputMap.action_get_events(act(from, action)):
			if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
				InputMap.action_erase_event(act(from, action), event)
				InputMap.action_add_event(act(to, action), event)


## Autant de joueurs que demandé, avec de fausses manettes.
func mock(count: int) -> void:
	while size() > count:
		leave(size() - 1)
	while size() < count:
		join(range(MOCK, MOCK + MOST).filter(func(pad): return not pad in pads)[0])


## Y a-t-il quelqu'un d'autre à l'écran, ici ou en ligne ? On montre alors les numéros.
func crowd() -> bool:
	return several() or Net.team.size() > 1


## Le lapin de P1 à P4 tels qu'on les voit : en ligne, ce sont les places de l'équipe (net.gd).
func face(number: int) -> int:
	return Net.team[number].hero if number < Net.team.size() else hero(number)


## Le nom de cette action pour ce joueur.
func act(seat: int, action: String) -> String:
	return action if seat == 0 else "p%d_%s" % [seat + 1, action]


## Chacun a un lapin, et jamais deux fois le même (une autre partie peut être chargée entre-temps).
func settle() -> void:
	for seat in range(1, size()):
		if Game.mates.size() < seat:
			Game.mates.append("")
		var taken := range(seat).map(func(i): return hero(i))
		if Game.mates[seat - 1] == "" or hero(seat) in taken:
			Game.mates[seat - 1] = Kin.LIST[range(4).filter(func(i): return not i in taken)[0]].id
	Game.equip_all()


## Une manette de plus rejoint la partie. Elle retrouve son lapin de la dernière fois, sauf si quelqu'un le joue.
func join(pad: int) -> bool:
	if pad in pads or size() >= MOST or Net.on():
		return false
	if not several():
		# Celle que P1 tenait, pas celle qui vient d'arriver.
		pads[0] = _recent.filter(func(one): return one != pad)[0] if _recent.size() > 1 else KEYBOARD
	pads.append(pad)
	_tell()
	return true


func leave(seat: int) -> void:
	pads.remove_at(seat)
	# Son lapin reste noté derrière les autres : ceux d'après gardent le leur.
	Game.mates.append(Game.mates.pop_at(seat - 1))
	# Et ses affaires avec lui.
	Game.kits.insert(Game.mates.size(), Game.kits.pop_at(seat))
	Game.whose = 0
	if not several():
		pads[0] = KEYBOARD
	_tell()


## Ce joueur passe au lapin libre suivant.
func swap(seat: int) -> void:
	var taken := heroes()
	for k in range(1, 4):
		var next := (hero(seat) + k) % 4
		if not next in taken:
			give(seat, next)
			_tell()
			return


func give(seat: int, which: int) -> void:
	if seat == 0:
		Game.hero = Kin.LIST[which].id
		return
	while Game.mates.size() < seat:
		Game.mates.append("")
	Game.mates[seat - 1] = Kin.LIST[which].id


## Tout le monde s'est assis d'un coup : le choix du lapin, au début (hero_pick.gd).
func seat_all(picks: Array[int], devices: Array[int]) -> void:
	pads = devices.duplicate()
	for seat in picks.size():
		give(seat, picks[seat])
	_tell()


func _tell() -> void:
	settle()
	wire()
	Game.save_soon()
	changed.emit()
	Game.changed.emit()


## Branche chaque manette sur les actions de son joueur. Seul, on répond à toutes.
func wire() -> void:
	_hand_keys(piloted, 0)
	if piloted >= size():
		piloted = 0
	for action: String in OWN:
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				event.device = -1 if not several() else NOBODY if pads[0] == KEYBOARD else pads[0]
		for seat in range(1, MOST):
			var mine := act(seat, action)
			if InputMap.has_action(mine):
				InputMap.erase_action(mine)
			if seat >= size():
				continue
			InputMap.add_action(mine, 0.3)
			for event in InputMap.action_get_events(action):
				if event is InputEventJoypadButton or event is InputEventJoypadMotion:
					var copy := event.duplicate()
					copy.device = pads[seat]
					InputMap.action_add_event(mine, copy)
	_hand_keys(0, piloted)
