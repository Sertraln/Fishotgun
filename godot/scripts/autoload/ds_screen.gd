extends CanvasLayer
## Rendu façon Nintendo DS (consignes, section 8). Un filtre plein écran placé sous
## toutes les interfaces pixelise l'image 3D et limite ses couleurs à 5 bits par canal,
## avec un léger tramage. Les textures 3D passent à 64 px au plus proche voisin
## (paramètre global « ds_texels », lu par les shaders toon et terrain).
## Game.ds_level : 0 = désactivé, puis 1 (par défaut) à 4 de plus en plus pixelisé.

const BLOCKS := [1.0, 2.0, 3.0, 4.0, 5.0]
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
	_rect.material = _mat
	add_child(_rect)
	Game.changed.connect(apply)
	get_viewport().size_changed.connect(apply)
	apply()


func apply() -> void:
	var level := clampi(Game.ds_level, 0, BLOCKS.size() - 1)
	_rect.visible = level > 0 and DisplayServer.get_name() != "headless"
	# La taille des gros pixels suit la hauteur de la fenêtre (réglée pour 720 lignes).
	var factor := maxf(1.0, get_viewport().get_visible_rect().size.y / 720.0) if is_inside_tree() else 1.0
	_mat.set_shader_parameter("block", BLOCKS[level] * factor)
	RenderingServer.global_shader_parameter_set("ds_block", BLOCKS[level] * factor)
	RenderingServer.global_shader_parameter_set("ds_texels", TEXELS if level > 0 else 0.0)
