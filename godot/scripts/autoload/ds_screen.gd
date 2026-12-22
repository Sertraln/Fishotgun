extends CanvasLayer
## Rendu façon Nintendo DS (consignes, section 8). Un filtre plein écran placé sous
## toutes les interfaces pixelise l'image 3D au plus proche voisin et ramène chaque pixel
## à la couleur la plus proche de la palette du jeu (un millier de couleurs, tools/palette.py).
## Un tramage entre deux couleurs de la palette garde les nuances des dégradés.
## Le sol est dessiné sur une grille de 64 pixels par tuile (paramètre global « ds_texels »).
## Applique aussi le réglage des contours noirs (paramètre global « outlines », shaders/line.gdshader).
## Game.ds_level : 0 = désactivé, puis 1 (par défaut) à 4 de plus en plus pixelisé.

const BLOCKS := [1, 2, 3, 4, 5]
const TEXELS := 64.0

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	# Sous toutes les interfaces : seule l'image 3D est touchée.
	layer = -100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/ds_screen.gdshader")
	_mat.set_shader_parameter("palette", preload("res://assets/textures/ds_palette.png"))
	_rect.material = _mat
	add_child(_rect)
	Game.changed.connect(apply)
	get_viewport().size_changed.connect(apply)
	apply()


func apply() -> void:
	var level := clampi(Game.ds_level, 0, BLOCKS.size() - 1)
	_rect.visible = level > 0 and DisplayServer.get_name() != "headless"
	# La taille des gros pixels suit la hauteur réelle de la fenêtre (réglée pour 720 lignes).
	# Elle reste entière pour que tous les gros pixels soient identiques.
	var block := maxi(1, roundi(BLOCKS[level] * get_window().size.y / 720.0))
	_mat.set_shader_parameter("block", block)
	RenderingServer.global_shader_parameter_set("ds_block", float(block))
	RenderingServer.global_shader_parameter_set("ds_texels", TEXELS if level > 0 else 0.0)
	RenderingServer.global_shader_parameter_set("outlines", 1.0 if Game.outlines else 0.0)
