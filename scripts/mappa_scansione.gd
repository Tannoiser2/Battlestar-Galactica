class_name MappaScansione
extends RefCounted
## Due immagini complete esistenti, registrate sul reticolo stampato.
const NOMI := ["Galactica", "Cylon"]
const RAGGIO_PX := 46.04
const ROTAZIONE := PI / 2.0
const CENTRI := [Vector2(625.5, 846.0), Vector2(625.0, 845.0)]

static var _cache := {}   # senza un riferimento la texture verrebbe liberata prima di essere disegnata

static func texture(indice: int) -> Texture2D:
	var i := clampi(indice, 0, 1)
	if not _cache.has(i):
		_cache[i] = load("res://assets/mappe/%s.webp" % NOMI[i].to_lower())
	return _cache[i]

static func offset_mondo(indice: int, pixel: Vector2) -> Vector2:
	return (pixel - CENTRI[indice]).rotated(ROTAZIONE) / RAGGIO_PX

static func disegna(c: CanvasItem, tex: Texture2D, indice: int, centro: Vector2, scala: float) -> void:
	if tex == null:
		return
	var f := scala / RAGGIO_PX
	c.draw_set_transform(centro, ROTAZIONE, Vector2(f, f))
	c.draw_texture_rect(tex, Rect2(-CENTRI[indice], tex.get_size()), false, Color(0.90, 0.94, 1.0, 1.0))
	c.draw_set_transform(Vector2.ZERO)
