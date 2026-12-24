class_name MappaScansione
extends RefCounted
## Le pagine fornite sono mostrate singolarmente, in scala esagonale.
## Il disegno stampato non definisce occupazione, ostacoli o bersagli.
const RAGGIO_PX := 86.9
const ROTAZIONE := PI / 2.0
const CENTRI := [
	Vector2(644, 767), Vector2(641, 786), Vector2(642, 711), Vector2(642, 696),
	Vector2(644, 768), Vector2(640, 790), Vector2(643, 710), Vector2(641, 701)
]
const TAGLIO := Rect2(30, 20, 1138, 1510)

static func texture(indice: int) -> Texture2D:
	if indice < 0 or indice >= CENTRI.size():
		return null
	return load("res://assets/scansioni/mappa_%02d.jpg" % (indice + 1))

static func offset_mondo(indice: int, pixel: Vector2) -> Vector2:
	return (pixel - CENTRI[indice]).rotated(ROTAZIONE) / RAGGIO_PX

static func disegna(c: CanvasItem, tex: Texture2D, indice: int, centro: Vector2, scala: float) -> void:
	if tex == null or indice < 0 or indice >= CENTRI.size():
		return
	var f := scala / RAGGIO_PX
	c.draw_set_transform(centro, ROTAZIONE, Vector2(f, f))
	c.draw_texture_rect_region(tex, Rect2(TAGLIO.position - CENTRI[indice], TAGLIO.size), TAGLIO, Color(0.86, 0.96, 1.0, 0.32))
	c.draw_set_transform(Vector2.ZERO)
