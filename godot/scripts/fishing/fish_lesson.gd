class_name FishLesson
extends CanvasLayer
## La leçon de pêche : quelques pages de vraies photos du jeu (tools/lecon_peche.gd) avec un texte dessous.
## Montrée à la toute première pêche, puis relue quand on veut depuis le bord de l'eau. Celle de la boutique (SHOP) est
## faite pareil (tools/lecon_boutique.gd), une seule fois, avant d'y entrer.

## Un titre, des photos [fichier, légende, couleur] et l'explication. « {tir} » et « {stick} » : la souris ou la manette.
static var PAGES := [
	{"title": "Lancer l'appât", "shots": [["viser", "1. Vise l'eau", Ink.PAPER], ["ombres", "2. Les ombres arrivent", Ink.PAPER]],
		"copy": "Pose la cible sur l'eau{stick}, puis {tir} : ton appât coule.\nDes ombres viennent tourner autour. Patience, l'une d'elles va mordre !"},
	{"title": "Tirer au bon moment", "shots": [["tot", "Trop tôt", Ink.PAPER], ["pile", "Maintenant !", Ink.MINT], ["tard", "Trop tard", Ink.PAPER]],
		"copy": "Le poisson bondit et un cercle clair se referme sur lui.\nVise le poisson et {tir} quand les deux cercles se touchent.\nPile au bon instant, c'est un tir PARFAIT, bien plus fort."},
	{"title": "Les feintes", "shots": [["vrai", "Cercle doré : tire !", Ink.MINT], ["feinte", "Rouge et barré : ne tire pas !", Ink.RED]],
		"copy": "Les poissons malins font semblant.\nLe cercle commence normalement, puis vire au rouge.\nNe touche à rien et laisse-le retomber : le bond suivant sera un vrai."},
	{"title": "Sa vie et ton cœur", "shots": [["vie", "La barre : la vie du poisson", Ink.PAPER], ["coeur", "Cœur vide : dernière chance", Ink.RED]],
		"copy": "Chaque tir réussi vide la barre. À zéro, le poisson est à toi !\nUn raté, et ton cœur se vide ; un deuxième, et le poisson s'enfuit.\nUn cœur ailé passe parfois : attrape-le, il te rend le tien."},
	{"title": "Les raretés", "shots": range(5).map(func(i): return ["touche_%d" % i, BaitHunt.RANKS[i].name, BaitHunt.RANKS[i].color]),
		"copy": "Quand ça mord, la couleur annonce la rareté.\nPlus il est rare, plus le poisson est solide, rapide et rusé.\nUn bon appât attire les rares, une bonne arme les attrape."},
]
static var SHOP := [
	{"title": "Vendre tes prises", "shots": [["shop_prix", "Un prix sous chaque poisson", Ink.PAPER], ["shop_vendre", "Ou tout d'un coup", Ink.GOLD]],
		"copy": "Dans « Vendre », touche un prix, et le poisson est vendu.\nPlus il est rare et gros, plus il rapporte d'écailles : c'est la monnaie du coin.\nGarde ceux qu'on te demande !"},
	{"title": "Des armes plus fortes", "shots": [["shop_armes", "Le râtelier", Ink.PAPER], ["shop_niveau", "Ce que gagne la tienne", Ink.MINT]],
		"copy": "Dans « Armes », chaque niveau tape plus fort : la barre verte dit de combien.\nLes poissons rares ont beaucoup de vie : à arme faible, poisson enfui.\nAu niveau 5, l'arme suivante sort de l'ombre."},
	{"title": "Appâts et équipement", "shots": [["shop_appats", "Pour attirer les rares", Ink.PAPER], ["shop_sac", "Un sac plus grand", Ink.PAPER]],
		"copy": "Un bon appât fait mordre des poissons plus rares.\nTon sac n'a que trois places : dans « Équipement », on l'agrandit.\nSac plein ? Reviens ici, je suis toujours ouvert."},
]
const WIDE := 1040.0
const ROW := 940.0
const HIGH := 290.0
const GAP := 14.0

var page := 0
var pages: Array = PAGES
## Le bouton de la dernière page.
var done := "À la pêche !"
var _card: Panel
var _was_paused := false
var _mouse := Input.MOUSE_MODE_CAPTURED


static func open(parent: Node, which: Array = PAGES, last := "À la pêche !") -> FishLesson:
	var lesson := FishLesson.new()
	lesson.pages = which
	lesson.done = last
	parent.add_child(lesson)
	return lesson


func _ready() -> void:
	layer = 40
	process_mode = PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var shade := ColorRect.new()
	shade.color = Color(0.09, 0.07, 0.05, 0.62)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turn(0)


## Tourne la page ; après la dernière, on pêche.
func _turn(to: int) -> void:
	if to >= pages.size():
		close()
		return
	page = maxi(0, to)
	if _card:
		_card.queue_free()
	_card = Ink.scrap(self, 0, 0, WIDE, 630)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	var of: Dictionary = pages[page]
	Ink.place(Ink.label(_card, of.title, 34, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER), 0, 22, WIDE, 46)
	var shots: Array = of.shots
	var wide := (ROW - GAP * (shots.size() - 1)) / shots.size()
	for i in shots.size():
		_photo(shots[i], Vector2((WIDE - ROW) / 2.0 + i * (wide + GAP), 84), wide)
	var copy := Ink.label(_card, of.copy.format({"tir": "appuie sur A" if Pad.showing() else "clique", "stick": " au stick droit" if Pad.showing() else ""}), 21, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Ink.place(copy, 40, 432, WIDE - 80, 108)
	for i in pages.size():
		var dot := Panel.new()
		var ink := StyleBoxFlat.new()
		ink.bg_color = Ink.RUST if i == page else Ink.FADED
		ink.set_corner_radius_all(7)
		dot.add_theme_stylebox_override("panel", ink)
		_card.add_child(dot)
		Ink.place(dot, WIDE / 2.0 + (i - (pages.size() - 1) / 2.0) * 26.0 - 7.0, 572, 14, 14)
	if page > 0:
		Ink.place(Ink.button(_card, "Précédent", _turn.bind(page - 1), Ink.PAPER, 20), 50, 554, 190, 52)
	var last := page == pages.size() - 1
	var next := Ink.button(_card, done if last else "Suivant", _turn.bind(page + 1), Ink.GOLD if last else Ink.MINT, 20)
	Ink.place(next, WIDE - 240, 554, 190, 52)
	Ink.wear(_card)
	next.grab_focus()
	Music.cue(420 + 60 * page, 1.4)


## Une photo : son bord de papier, l'image, et sa légende collée en bas.
func _photo(shot: Array, at: Vector2, wide: float) -> void:
	var frame := Ink.panel(_card, at.x, at.y, wide, HIGH + 40.0, shot[2], Ink.DARK)
	var view := TextureRect.new()
	view.texture = load("res://assets/ui/lecon/%s.webp" % shot[0])
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	frame.add_child(view)
	Ink.place(view, 7, 7, wide - 14, HIGH - 7)
	Ink.place(Ink.label(frame, shot[1], 19, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), 0, HIGH + 5, wide, 28)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		close()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		_turn(page + 1 if page < pages.size() - 1 else page)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		_turn(page - 1)
	get_viewport().set_input_as_handled()


func close() -> void:
	if is_queued_for_deletion():
		return
	if pages == PAGES:
		Game.fishing_taught = true
		Game.save()
	get_tree().paused = _was_paused
	Input.mouse_mode = _mouse
	queue_free()
