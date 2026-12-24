class_name MappaScansione
extends RefCounted
## Pagine fornite, singole o in nuove composizioni illustrative, in scala esagonale.
## Il disegno stampato non definisce occupazione, ostacoli o bersagli.
const RAGGIO_PX := 86.9
const ROTAZIONE := PI / 2.0
const CENTRI := [
	Vector2(644, 767), Vector2(641, 786), Vector2(642, 711), Vector2(642, 696),
	Vector2(644, 768), Vector2(640, 790), Vector2(643, 710), Vector2(641, 701)
]
const TAGLIO := Rect2(30, 20, 1110, 1510)
## Ordine decorativo dei pannelli: alto sinistra, alto destra, basso sinistra, basso destra.
## Le composizioni sono nuove, con corridoio centrale libero; non sono una ricostruzione delle tavole.
const COMPOSIZIONI := [[0, 2, 3, 1], [4, 6, 7, 5]]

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

static func pannelli(scelta: int) -> Array:
	var indice := scelta - CENTRI.size()
	if indice < 0 or indice >= COMPOSIZIONI.size():
		return []
	var area := Rect2(Vector2(-Hex.S3 / 2.0, -1), Vector2(Hex.S3 * (Regole.W + 0.5), 1.5 * Regole.H + 0.5))
	var meta := area.size / 2.0
	var out := []
	for i in 4:
		var destra := i % 2 == 1
		var basso := i >= 2
		var centro := Hex.centro(Regole.da_colonna(Regole.W - 5 if destra else 5, 12 if basso else 4))
		var angolo := -ROTAZIONE if basso else ROTAZIONE
		var settore := Rect2(area.position + Vector2(meta.x if destra else 0.0, meta.y if basso else 0.0), meta)
		out.append({"indice": COMPOSIZIONI[indice][i], "centro": centro, "angolo": angolo, "settore": settore})
	return out

## Intersezione del settore in coordinate di gioco con il ritaglio della pagina.
## Le rotazioni sono di 90°: l'intersezione rimane un rettangolo nel sistema della sorgente.
static func ritaglio(p: Dictionary) -> Rect2:
	var settore: Rect2 = p["settore"]
	var centro: Vector2 = p["centro"]
	var angolo: float = p["angolo"]
	var riferimento: Vector2 = CENTRI[p["indice"]]
	var a := (settore.position - centro).rotated(-angolo) * RAGGIO_PX + riferimento
	var b := (settore.end - centro).rotated(-angolo) * RAGGIO_PX + riferimento
	return Rect2(a.min(b), (b - a).abs()).intersection(TAGLIO)

static func disegna_pannelli(c: CanvasItem, pagine: Array, textures: Array[Texture2D], orig: Vector2, scala: float) -> void:
	var f := scala / RAGGIO_PX
	for i in pagine.size():
		var p: Dictionary = pagine[i]
		var tex := textures[i]
		var taglio := ritaglio(p)
		if tex == null or not taglio.has_area():
			continue
		var centro: Vector2 = orig + p["centro"] * scala
		c.draw_set_transform(centro, p["angolo"], Vector2(f, f))
		c.draw_texture_rect_region(tex, Rect2(taglio.position - CENTRI[p["indice"]], taglio.size), taglio, Color(0.86, 0.96, 1.0, 0.35))
	c.draw_set_transform(Vector2.ZERO)
