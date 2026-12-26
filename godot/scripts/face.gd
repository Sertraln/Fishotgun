class_name Face
extends RefCounted
## Change l'expression d'un lapin de la famille : un regard et une bouche peints par tools/bake_faces.gd,
## collés sur la texture de sa tête.

const EYES := ["open", "left", "right", "down", "shut", "happy", "wide", "sad", "half"]
const MOUTHS := ["own", "talk", "o", "frown", "wavy", "big"]
## Leur place sur la texture de la tête.
const EYE_BOX := Rect2i(290, 212, 186, 90)
const MOUTH_BOX := Rect2i(344, 313, 76, 51)

var _paint: ShaderMaterial
var _plain: Image
var _strip: Image
var _made := {}
var _worn := ""


## « who » : le nom de son modèle.
func _init(model: Node3D, who: String) -> void:
	var head := model.find_child("head", true, false) as MeshInstance3D
	# Sa matière est partagée : cette tête-ci prend sa propre copie.
	_paint = head.get_active_material(0).duplicate()
	head.set_surface_override_material(0, _paint)
	_plain = _raw(_paint.get_shader_parameter("albedo_tex"))
	_strip = _raw(load("res://assets/textures/faces/%s.png" % who))


static func _raw(from: Texture2D) -> Image:
	var image := from.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	return image


func wear(eyes: String, mouth := "own") -> void:
	var look := eyes + mouth
	if look == _worn:
		return
	_worn = look
	if not _made.has(look):
		var image: Image = _plain.duplicate()
		image.blit_rect(_strip, Rect2i(0, EYES.find("open" if eyes == "wink" else eyes) * EYE_BOX.size.y, EYE_BOX.size.x, EYE_BOX.size.y), EYE_BOX.position)
		if eyes == "wink":
			# Un œil ouvert, l'autre qui dort encore : la moitié de chaque regard.
			image.blit_rect(_strip, Rect2i(0, EYES.find("shut") * EYE_BOX.size.y, EYE_BOX.size.x / 2, EYE_BOX.size.y), EYE_BOX.position)
		image.blit_rect(_strip, Rect2i(0, EYES.size() * EYE_BOX.size.y + MOUTHS.find(mouth) * MOUTH_BOX.size.y, MOUTH_BOX.size.x, MOUTH_BOX.size.y), MOUTH_BOX.position)
		_made[look] = ImageTexture.create_from_image(image)
	_paint.set_shader_parameter("albedo_tex", _made[look])
