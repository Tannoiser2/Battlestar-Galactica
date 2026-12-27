class_name Tavolo
extends Control
## Vista 2D: le due mappe complete e le pedine scansionate, con coordinate del motore.
signal toccato(c: Vector2i)
var regia: Regia
var scala := 30.0
var orig := Vector2.ZERO
var esag := []
var linee := []
var sagome := []
var botti := []
var tocco := ToccoMappa.new()
var margini := Rect2(330, 80, 1190, 900)   # zona libera dai pannelli
var _tasto := 0
var _mosso := 0.0
static var img := {}

static func pedina(n: String) -> Texture2D:
	if not img.has(n):
		var p := "res://assets/skin/%s.png" % n
		img[n] = load(p if ResourceLoader.exists(p) else "res://assets/img/%s.png" % n)
	return img[n]

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

func prepara(r: Regia) -> void:
	regia = r
	regia.scoppio.connect(func(id, g):
		if visible:
			botti.append({"p": regia.dove(id)["p"], "t": 0.0, "f": [0, 0.7, 1.7, 5.0][g]}))

## colonne della mappa intera: un foglio nel duello, due nell'assalto, tre nella guerra
func larghezza() -> int:
	return regia.R.larghezza() if regia else Regole.FOGLIO

func inquadra() -> void:
	var w := Hex.S3 * (larghezza() + 0.5)
	var h := 1.5 * Regole.H + 0.5
	scala = minf(margini.size.x / w, margini.size.y / h)
	orig = margini.position + (margini.size - Vector2(w, h) * scala) / 2 + Vector2(Hex.S3 / 2, 1) * scala

func segna(e: Array, l: Array, s := []) -> void:
	esag = e
	linee = l
	sagome = s

func sch(p: Vector2) -> Vector2:
	return orig + p * scala

func _es(p: Vector2, r: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for k in 7:
		o.append(p + Vector2.from_angle(PI / 6 + k * PI / 3) * r)
	return o

func _process(d: float) -> void:
	if visible:
		for b in botti.duplicate():
			b["t"] += d
			if b["t"] > 0.8:
				botti.erase(b)
		queue_redraw()

func _img(n: String, p: Vector2, ang: float, lato: float, c := Color.WHITE) -> void:
	draw_set_transform(p, deg_to_rad(ang))
	draw_texture_rect(pedina(n), Rect2(-lato / 2, -lato / 2, lato, lato), false, c)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("030608"))
	if regia == null:
		return
	var S := regia.R.S
	# le mappe stampate delle due navi madri, sul loro foglio
	for i in S["fogli"].size():
		if S["fogli"][i] != "":
			var q := 0 if S["fogli"][i] == "L" else 1
			MappaScansione.disegna(self, MappaScansione.texture(q), q, sch(Hex.centro(Regole.centro_foglio(i))), scala)
	# Le celle operative rimangono quelle del motore: nessuna distorsione del reticolo.
	for r in Regole.H:
		for c in larghezza():
			draw_polyline(_es(sch(Hex.centro(Regole.da_colonna(c, r))), scala), Color(0.28, 0.48, 0.55, 0.45), 1.2, true)
	for m in S["madri"]:
		for i in m["torrette"].size():
			var t: Dictionary = m["torrette"][i]
			var p := sch(Hex.centro(Regole.pos(t)))
			var pv: int = regia.pv.get("%s:T%d" % [m["id"], i], 0)
			draw_arc(p, scala * 0.55, 0, TAU, 20, Tema.lato(m["lato"]) if pv > 0 else Tema.ROSSO, 2.5, true)
			if pv > 0:
				draw_line(p, p + Vector2.from_angle(deg_to_rad(Hex.angolo(t["dir"]))) * scala * 0.85, Tema.lato(m["lato"]), 3.0, true)
		for t in m["tubi"]:
			var p := sch(Hex.centro(Regole.pos(t)))
			draw_polyline(_es(p, scala * 0.8), Tema.ROSSO if t["rotto"] else Color(Tema.GIALLO, 0.8), 2.0, true)
		for b in m["baie"]:
			for h in b["hex"]:
				draw_polyline(_es(sch(Hex.centro(Vector2i(h[0], h[1]))), scala * 0.86), Color(0.35, 0.9, 0.5, 0.8), 2.0, true)
			for j in b["fuochi"].size():
				var h: Array = b["hex"][j % b["hex"].size()]
				_img("esplosione", sch(Hex.centro(Vector2i(h[0], h[1]))), j * 40.0, scala * (1.5 if b["fuochi"][j] == 0 else 1.0))
	for x in S["rocce"]:
		_img("roccia%d" % (absi(x[0] * 7 + x[1] * 13) % 3), sch(Hex.centro(Vector2i(x[0], x[1]))), x[0] * 50.0, scala * 1.9)
	for e in esag:
		var h := _es(sch(Hex.centro(e["c"])), scala * 0.92)
		if e.get("pieno", true):
			draw_colored_polygon(h.slice(0, 6), e["col"])
		else:
			draw_polyline(h, e["col"], 3.0, true)
	for l in linee:
		draw_line(sch(l[0]), sch(l[1]), l[2], maxf(3.0, scala * 0.1), true)
	for s in sagome:
		_img(s["classe"], sch(Hex.centro(s["c"])), 60.0 * s["p"], scala * 1.9, Color(1, 1, 1, 0.5))
	for n in S["navi"]:
		var o := regia.dove(n["id"])
		if not o["vista"]:
			continue
		var p := sch(o["p"])
		var c := Tema.lato(n["lato"])
		draw_colored_polygon(_es(p, scala * 0.88).slice(0, 6), Color(c.darkened(0.78), 0.92))
		draw_polyline(_es(p, scala * 0.88), c, 2.5, true)
		var a := deg_to_rad(o["a"])
		var v := Vector2.from_angle(a)
		if o["vola"]:
			draw_line(p - v * scala * 0.7, p - v * scala * (1.3 + o["boost"] * 0.8), Color(c, 0.6), scala * 0.22, true)
		draw_colored_polygon(PackedVector2Array([p + v * scala * 0.98, p + v.rotated(0.32) * scala * 0.76, p + v.rotated(-0.32) * scala * 0.76]), c)
		_img(n["classe"], p, o["a"], scala * 1.85)
		var mx: float = Regole.CLASSI[n["classe"]]["scafo"]
		var f: float = regia.pv.get(n["id"], mx) / mx
		draw_rect(Rect2(p + Vector2(-0.6, 0.98) * scala, Vector2(1.2, 0.16) * scala), Color("071013"))
		draw_rect(Rect2(p + Vector2(-0.6, 0.98) * scala, Vector2(1.2 * f, 0.16) * scala), c if f > 0.45 else Tema.ROSSO)
	for x in regia.attivi:
		var c: Dictionary = x["c"]
		var da := sch(regia.dove(c["da"])["p"])
		var a := sch(regia.dove(c["a"])["p"])
		if not c["ok"]:
			a += (a - da).orthogonal().normalized() * scala * 0.9 + (a - da) * 0.3
		var u: float = x["t"] / x["d"]
		var col := Color("ff8a3c") if c["da"][0] == "L" or c["da"].begins_with("ML") else Color("6ff0cc")
		var q := da.lerp(a, u)
		if c["arma"] == "laser":
			var coda := da.lerp(a, maxf(0.0, u - 0.3))
			draw_line(coda, q, Color(col, 0.35), scala * 0.3, true)
			draw_line(coda, q, col.lerp(Color.WHITE, 0.5), scala * 0.09, true)
		else:
			for i in 9:
				draw_circle(da.lerp(a, maxf(0.0, u - i * 0.03)), scala * (0.2 - i * 0.017), Color(col, 0.8 - i * 0.08))
	for b in botti:
		var u: float = b["t"] / 0.8
		var p := sch(b["p"])
		draw_circle(p, scala * b["f"] * sqrt(u), Color(1.0, 0.55, 0.2, 0.6 * (1.0 - u)))
		draw_circle(p, scala * b["f"] * 0.5 * sqrt(u), Color(1.0, 0.85, 0.55, 0.8 * (1.0 - u)))
		draw_arc(p, scala * b["f"] * 1.4 * sqrt(u), 0, TAU, 32, Color(1.0, 0.7, 0.4, 1.0 - u), 2.5, true)

func _scritta(s: String, p: Vector2, dim: float, c: Color) -> void:
	var d := int(dim)
	var w := Tema.forte.get_string_size(s, 0, -1, d)
	draw_string(Tema.forte, p + Vector2(-w.x / 2, d * 0.36), s, 0, -1, d, c)

func _tocca(p: Vector2) -> void:
	var v := (p - orig) / scala
	var r := v.y / 1.5
	toccato.emit(Regole.arrotonda(v.x / Hex.S3 - r / 2, r))

func _zoom(f: float, p: Vector2) -> void:
	var n := clampf(scala * f, 14.0, 110.0)
	orig = p + (orig - p) * (n / scala)
	scala = n

func gestisci(e: InputEvent) -> void:
	if ToccoMappa.mouse_finto(e):
		return
	var g := tocco.evento(e)
	if not g.is_empty():
		orig += g["sposta"]
		_zoom(g["zoom"], g["centro"])
		if g["clic"]:
			_tocca(g["centro"])
	elif e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed:
				_zoom(1.1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.91, e.position)
		elif e.pressed:
			_tasto = 1
			_mosso = 0.0
		else:
			if _tasto and _mosso < 8.0:
				_tocca(e.position)
			_tasto = 0
	elif e is InputEventMouseMotion and _tasto:
		_mosso += e.relative.length()
		orig += e.relative
