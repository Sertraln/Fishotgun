extends SceneTree
## Dessine la souris du jeu, comme celle d'un ordinateur mais posée pixel par pixel, un peu de travers :
## - assets/ui/souris.png : la flèche ; - assets/ui/souris_clic.png : la main, au-dessus d'un bouton ;
## - assets/ui/souris_tire.png : la patte fermée, quand on tire la carte.
## À relancer si le dessin change, puis réimporter :
## godot --headless --path godot --script res://tools/souris.gd

## Chaque pixel du dessin en fait trois à l'écran.
const BIG := 3
## # : le contour ; o : le papier ; . : son ombre.
const INKS := {"#": Color("38291f"), "o": Color("fffaf0"), ".": Color("e3cfa6")}
const ARROW := [
	"##",
	"#o#",
	"#oo#",
	"#ooo#",
	"#oooo#",
	"#ooooo#",
	"#oooooo#",
	"#ooooooo#",
	"#oooooo..#",
	"#ooooo.####",
	"#oo#oo.#",
	"#o##oo.#",
	"##  #oo.#",
	"#   #oo.#",
	"     ###"]
const HAND := [
	"   ##",
	"  #oo#",
	"  #oo#",
	"  #oo#",
	"  #oo###",
	"  #oo#oo##",
	"  #oo#oo#o##",
	" ##oooooo#o.#",
	"#oooooooooo.#",
	"#o#oooooooo.#",
	" ##oooooooo.#",
	"  #ooooooo.#",
	"   #ooooo..#",
	"   #oooo..#",
	"   ########"]

const FIST := [
	"",
	"",
	"",
	"   ## ## ##",
	"  #oo#oo#oo##",
	"  #oo#oo#oo#o#",
	" ##oo#oo#oo#o#",
	"#o#oooooooooo#",
	"#o#oooooooo.#",
	"#oooooooooo.#",
	" #ooooooooo.#",
	"  #ooooooo.#",
	"   #ooooo..#",
	"   #oooo..#",
	"   ########"]


func _initialize() -> void:
	for one: Array in [["souris", ARROW], ["souris_clic", HAND], ["souris_tire", FIST]]:
		var art := Image.create_empty(14, 15, false, Image.FORMAT_RGBA8)
		for y in one[1].size():
			for x in one[1][y].length():
				if INKS.has(one[1][y][x]):
					art.set_pixel(x, y, INKS[one[1][y][x]])
		art.resize(14 * BIG, 15 * BIG, Image.INTERPOLATE_NEAREST)
		art.save_png("res://assets/ui/%s.png" % one[0])
	quit()
