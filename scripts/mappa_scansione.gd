class_name MappaScansione
extends RefCounted
## I fogli stampati (17 per 22 pollici): Battlestar Galactica, Base Stella Cylon e il foglio di sole stelle.
## Le immagini sono già girate e registrate sul reticolo del motore: un foglio copre 21 colonne per 17 righe.
static var cache := {}

static func texture(nome: String) -> Texture2D:
	if not cache.has(nome):
		cache[nome] = load("res://assets/mappe/foglio_%s.webp" % nome)
	return cache[nome]

## Sagoma della nave base ritagliata dalla scansione (con trasparenza), o null per il foglio di stelle.
static func sagoma(nome: String) -> Texture2D:
	if nome == "vuoto":
		return null
	var chiave := "sagoma_" + nome
	if not cache.has(chiave):
		cache[chiave] = load("res://assets/mappe/sagoma_%s.webp" % nome)
	return cache[chiave]

## Rettangolo del foglio k nel mondo (unità di lato dell'esagono).
static func rettangolo(k: int) -> Rect2:
	var c0 := Regole.FOGLIO * k
	var minimo := Hex.centro(Regole.da_colonna(c0, 0)) - Vector2(Hex.S3 / 2, 1)
	return Rect2(minimo, Vector2(Hex.S3 * (Regole.FOGLIO + 0.5), 1.5 * Regole.H + 0.5))

## Esagono centrale del disegno della nave base sul foglio k (il centro della scansione).
static func riferimento(k: int) -> Vector2i:
	return Vector2i(6 + Regole.FOGLIO * k, 8)
