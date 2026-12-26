extends SceneTree
## godot --headless --path . --script res://tools/reperes.gd
## Les têtes des quatre lapins sur la minimap et la boussole, dessinées pixel par pixel.

const INK := {"b": "423332", "c": "ffffff", "d": "fb8864", ".": "00000000"}
const HEADS := {
	"pruneau": [{"c": "ffffff", "d": "d9739f", "e": "a995cf"}, [
		"..bb...bb..", ".bccb.bccb.", ".bcdb.bdcb.", ".bcdb.bdcb.", ".bcdbbbdcb.", ".bccccceeb.", "bcccccceeeb",
		"bccbcccbeeb", "bccbcccbecb", "bccccdccccb", "bcccccccccb", ".bcccccccb.", "..bbbbbbb.."]],
	"civet": [{"c": "8a5638", "d": "e79a86", "e": "f3dfc4"}, [
		"......bbb..", ".bbb..bcdb.", "bcccb.bcdb.", "bcbcb.bcdb.", "bcbccbbccb.", "bcbccccccb.", "bbccccccccb",
		"bccbcccbccb", "bccbcccbccb", "bcceedeeccb", "bcceeeeeccb", ".bcccccccb.", "..bbbbbbb.."]],
	"terrine": [{"c": "8fa5c6", "d": "f0a3ad", "e": "ffffff", "f": "ff6fa0", "g": "ffd35e"}, [
		"..bb...bb..", ".bccb.bccb.", ".bcdb.bdcb.", ".bcdb.bbfb.", ".bcdbbbfgfb", ".bccceccfcb", "bccceeecccb",
		"bccbeeebccb", "bccbeeebccb", "bceeedeeecb", "bceeeeeeecb", ".bceeeeecb.", "..bbbbbbb.."]],
	"moutarde": [{"c": "f2a043", "d": "fbd3a0", "e": "ffeccb"}, [
		"..bb.b.bb..", ".bccbcbccb.", ".bcdbcbdcb.", ".bcdcccdcb.", ".bcdcccdcb.", ".bcccccccb.", "bcccccccccb",
		"bccbcccbccb", "bccbeeebccb", "bceeedeeecb", "bceeeeeeecb", ".bceeeeecb.", "..bbbbbbb.."]],
}

func _initialize() -> void:
	for id: String in HEADS:
		var paint: Dictionary = INK.merged(HEADS[id][0], true)
		var rows: Array = HEADS[id][1]
		var image := Image.create_empty(11, rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			assert(rows[y].length() == 11, "%s, ligne %d" % [id, y])
			for x in 11:
				image.set_pixel(x, y, Color(paint[rows[y][x]]))
		image.save_png("res://assets/ui/minimap/tete_%s.png" % id)
	quit()
