extends CanvasLayer
## Rendu façon Nintendo DS (consignes, section 8). Un filtre plein écran placé sous
## toutes les interfaces pixelise l'image 3D au plus proche voisin et ramène chaque pixel
## à la couleur la plus proche de la palette du jeu (près de 3000 couleurs, tools/palette.py).
## Un tramage entre deux couleurs de la palette garde les nuances des dégradés.
## Le sol est dessiné sur une grille de 64 pixels par tuile (paramètre global « ds_texels »).
## Applique aussi le réglage des contours noirs (paramètre global « outlines », shaders/line.gdshader).
## Game.ds_size : côté d'un gros pixel dans une fenêtre de 720 lignes (0 = désactivé).

## Les plus gros pixels proposés, dans une fenêtre de 720 lignes.
const COARSEST := 5.0
const TEXELS := 64.0

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	# Sous toutes les interfaces : seule l'image 3D est touchée.
	layer = -100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/ds_screen.gdshader")
	_mat.set_shader_parameter("palette", preload("res://assets/textures/ds_palette.png"))
	_rect = _sheet(self)
	Game.changed.connect(apply)
	get_viewport().size_changed.connect(apply)
	apply()


func _sheet(parent: Node) -> ColorRect:
	var made := ColorRect.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.set_anchors_preset(Control.PRESET_FULL_RECT)
	made.material = _mat
	parent.add_child(made)
	return made


## Le même filtre sur une autre vue du monde, qui a autant de pixels que sa place à l'écran.
func cover(view: SubViewport) -> void:
	if _rect.visible:
		_sheet(view)


## Niveau de la jauge : côté d'un gros pixel en pixels d'écran, de 1 (le plus fin) à coarsest().
## Il est toujours entier pour que tous les gros pixels soient identiques.
func current() -> int:
	return clampi(roundi(Game.ds_size * _scale()), 1, coarsest()) if Game.ds_size > 0.0 else 0


## Dernier niveau de la jauge : une grande fenêtre en a plus qu'une petite.
func coarsest() -> int:
	return maxi(1, roundi(COARSEST * _scale()))


func choose(level: int) -> void:
	# Gardé par rapport à la fenêtre : le rendu reste le même en passant en plein écran.
	Game.ds_size = level / _scale()
	apply()


## Coupe le filtre, ou le remet à la taille qu'il avait (celle d'origine si le jeu a été relancé entre-temps).
var _before := 2.0

func toggle() -> void:
	if Game.ds_size > 0.0:
		_before = Game.ds_size
		Game.ds_size = 0.0
	else:
		Game.ds_size = _before
	apply()


func _scale() -> float:
	return maxf(get_window().size.y, 1.0) / 720.0


func apply() -> void:
	var level := current()
	_rect.visible = level > 0 and DisplayServer.get_name() != "headless"
	var block := maxi(1, level)
	_mat.set_shader_parameter("block", block)
	RenderingServer.global_shader_parameter_set("ds_block", float(block))
	RenderingServer.global_shader_parameter_set("ds_texels", TEXELS if level > 0 else 0.0)
	RenderingServer.global_shader_parameter_set("outlines", 1.0 if Game.outlines else 0.0)
