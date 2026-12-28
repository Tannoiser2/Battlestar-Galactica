class_name Tavolo
extends Control
## Vista 2D, per la TV: i fogli stampati, le pedine originali, torrette, baie e tubi delle navi base, gli effetti.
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
		img[n] = load("res://assets/pedine/%s.png" % n)
	return img[n]

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

func prepara(r: Regia) -> void:
	regia = r
	regia.scoppio.connect(func(id, g):
		if visible:
			botti.append({"p": regia.dove(id)["p"], "t": 0.0, "f": [0, 0.8, 1.6, 6.0][g], "k": absi(hash(id) + int(regia.orologio * 7)) % 7}))

## Inquadra il tavolo intero, oppure solo una zona (rettangolo nel mondo).
func inquadra(zona := Rect2()) -> void:
	if zona.size == Vector2.ZERO:
		zona = Rect2(Vector2(-Hex.S3 / 2, -1), Vector2(Hex.S3 * (Regole.W + 0.5), 1.5 * Regole.H + 0.5))
	scala = minf(margini.size.x / zona.size.x, margini.size.y / zona.size.y)
	orig = margini.position + margini.size / 2 - (zona.position + zona.size / 2) * scala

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
			if b["t"] > 1.1:
				botti.erase(b)
		queue_redraw()

func _img(n: String, p: Vector2, ang: float, lato: float, c := Color.WHITE) -> void:
	draw_set_transform(p, deg_to_rad(ang))
	draw_texture_rect(pedina(n), Rect2(-lato / 2, -lato / 2, lato, lato), false, c)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("020306"))
	if regia == null:
		return
	var S := regia.R.S
	var fogli: Array = S.get("fogli", ["vuoto"])
	for k in fogli.size():
		var r := MappaScansione.rettangolo(k)
		var dove := Rect2(sch(r.position), r.size * scala)
		# sempre il foglio ridisegnato; sopra, solo la sagoma della nave ritagliata dalla scansione
		draw_texture_rect(MappaScansione.texture("vuoto"), dove, false, Color(0.9, 0.92, 0.98))
		var sagoma := MappaScansione.sagoma(fogli[k])
		if sagoma:
			draw_texture_rect(sagoma, dove, false, Color(0.9, 0.92, 0.98))
	# il tavolo è diviso in fogli: una linea leggera dove si toccano
	for k in range(1, fogli.size()):
		var r := MappaScansione.rettangolo(k)
		draw_line(sch(r.position), sch(r.position + Vector2(0, r.size.y)), Color(0.5, 0.55, 0.65, 0.5), 2.0)
	for m in S["madri"]:
		if regia.caduti.has(m["id"]):
			for h in m["hex"]:
				draw_colored_polygon(_es(sch(Hex.centro(Vector2i(h[0], h[1]))), scala).slice(0, 6), Color(0, 0, 0, 0.55))
			continue
		_nave_base(m)
	_asteroidi(S)
	for e in esag:
		var h := _es(sch(Hex.centro(e["c"])), scala * 0.92)
		if e.get("pieno", true):
			draw_colored_polygon(h.slice(0, 6), e["col"])
		else:
			draw_polyline(h, e["col"], 3.0, true)
	for l in linee:
		draw_line(sch(l[0]), sch(l[1]), l[2], maxf(3.0, scala * 0.1), true)
	for s in sagome:
		_img(s["classe"], sch(Hex.centro(s["c"])), 60.0 * s["p"], scala * 1.7, Color(1, 1, 1, 0.5))
	# scie del replay, sotto le pedine: sfumano poco alla volta
	var adesso := regia.orologio
	for n in S["navi"]:
		var pts: Array = regia.scie.get(n["id"], [])
		var cs := Tema.lato(n["lato"]).lightened(0.25)
		for i in range(1, pts.size()):
			var a := clampf(1.0 - (adesso - float(pts[i][1])) / Regia.SCIA, 0.0, 1.0)
			draw_line(sch(pts[i - 1][0]), sch(pts[i][0]), Color(cs, a * 0.65), scala * (0.08 + 0.22 * a), true)
	var pile := {}
	for n in S["navi"]:
		var o := regia.dove(n["id"])
		if not o["vista"]:
			continue
		# caccia nello stesso esagono: le pedine si impilano, un po' sfalsate
		var chiave := Vector2i(roundi(o["p"].x * 10), roundi(o["p"].y * 10))
		var sopra: int = pile.get(chiave, 0)
		pile[chiave] = sopra + 1
		var p := sch(o["p"]) + Vector2(1, -1) * sopra * scala * 0.16
		var c := Tema.lato(n["lato"])
		var a := deg_to_rad(o["a"])
		var v := Vector2.from_angle(a)
		if o["vola"]:
			# fiamma lunga quanto il movimento del turno
			var lf := 0.35 + 0.18 * mini(int(o["passi"]), 9)
			draw_line(p - v * scala * 0.7, p - v * scala * (0.7 + lf), Color(1.0, 0.75, 0.4, 0.55), scala * 0.2, true)
		var lato := scala * 1.72
		draw_colored_polygon(_es(p + Vector2(2, 3), lato * 0.5).slice(0, 6), Color(0, 0, 0, 0.5))
		_img(n["classe"], p, o["a"], lato, Color(1, 1, 1, 0.55) if n["dove"] == "tubo" else Color.WHITE)
		draw_polyline(_es(p, lato * 0.5), Color(c, 0.95), 2.5, true)
		draw_colored_polygon(PackedVector2Array([p + v * lato * 0.5, p + v.rotated(0.22) * lato * 0.36, p + v.rotated(-0.22) * lato * 0.36]), c)
		var f: float = regia.pv.get(n["id"], 24) / 24.0
		draw_rect(Rect2(p + Vector2(-0.6, 0.92) * scala, Vector2(1.2, 0.14) * scala), Color("0a0d14"))
		draw_rect(Rect2(p + Vector2(-0.6, 0.92) * scala, Vector2(1.2 * f, 0.14) * scala), c if f > 0.5 else Tema.ROSSO)
	for x in regia.attivi:
		var c: Dictionary = x["c"]
		var da := sch(regia.dove(c["da"])["p"])
		var a := sch(regia.dove(c["a"])["p"])
		if not c["ok"]:
			a += (a - da).orthogonal().normalized() * scala * 0.9 + (a - da) * 0.3
		var u: float = x["t"] / x["d"]
		var col := Color("ffb347") if str(c["da"])[0] == "L" or str(c["da"]).begins_with("ML") else Color("ff3b30")
		var q := da.lerp(a, u)
		if c["arma"] == "laser":
			var coda := da.lerp(a, maxf(0.0, u - 0.3))
			draw_line(coda, q, Color(col, 0.35), scala * 0.28, true)
			draw_line(coda, q, col.lerp(Color.WHITE, 0.55), scala * 0.08, true)
		else:
			for i in 9:
				draw_circle(da.lerp(a, maxf(0.0, u - i * 0.03)), scala * (0.22 - i * 0.02), Color(col.lerp(Color.WHITE, 0.4), 0.85 - i * 0.09))
	for b in botti:
		var u: float = b["t"] / 1.1
		var p := sch(b["p"])
		var s: float = scala * b["f"] * (0.5 + 0.9 * sqrt(u))
		_img("botto%d" % b["k"], p, b["t"] * 90.0, s * 1.6, Color(1, 1, 1, 1.0 - u * u))
		draw_arc(p, s * 1.2, 0, TAU, 32, Color(1.0, 0.7, 0.4, 1.0 - u), 2.5, true)

func _nave_base(m: Dictionary) -> void:
	var c := Tema.lato(m["lato"])
	for i in m["torrette"].size():
		var t: Dictionary = m["torrette"][i]
		var p := sch(Hex.centro(Regole.pos(t)))
		var las: int = regia.pv.get("%s:T%d" % [m["id"], i], t["laser"])
		if las <= 0:
			_img("botto1", p, 0, scala * 1.25)
			continue
		if las == 1:
			_img("botto4", p, 180, scala * 1.0, Color(0.55, 0.55, 0.55, 0.9))
		var v := Vector2.from_angle(deg_to_rad(Hex.angolo(t["dir"])))
		draw_line(p, p + v * scala * 0.85, Color(c, 0.85), maxf(2.0, scala * 0.07), true)
		draw_circle(p, scala * 0.26, Color(0, 0, 0, 0.7))
		draw_arc(p, scala * 0.26, 0, TAU, 20, c, 2.0, true)
		for k in las:
			draw_circle(p + Vector2(-0.09 + 0.18 * k, 0) * scala, scala * 0.06, c)
	for i in m["tubi"].size():
		var t: Dictionary = m["tubi"][i]
		var p := sch(Hex.centro(Regole.pos(t)))
		if t["fuoco"] > 0:
			_img("botto3", p, 0 if t["fuoco"] == 2 else 180, scala * 1.4, Color.WHITE if t["fuoco"] == 2 else Color(0.6, 0.6, 0.6))
		else:
			var v := Vector2.from_angle(deg_to_rad(Hex.angolo(t["dir"])))
			draw_colored_polygon(PackedVector2Array([p + v * scala * 0.55, p + v.rotated(2.4) * scala * 0.35, p + v.rotated(-2.4) * scala * 0.35]), Color(Tema.AZZURRO, 0.55))
	for b in m["baie"]:
		for j in 3:
			draw_polyline(_es(sch(Hex.centro(Vector2i(b["hex"][j][0], b["hex"][j][1]))), scala * 0.88), Color(Tema.AZZURRO, 0.55), 2.0, true)
		var f := Regole.fuochi(b)
		for j in mini(f, 5):
			var p := sch(Hex.centro(Vector2i(b["hex"][j][0], b["hex"][j][1])))
			var perm: bool = j < b["perm"]
			_img("botto%d" % (j % 7), p, 0 if perm else 180, scala * 1.5, Color.WHITE if perm else Color(0.6, 0.6, 0.6))

func _asteroidi(S: Dictionary) -> void:
	var grandi_interi := {}
	for i in S.get("grandi", []).size():
		var g: Array = S["grandi"][i]
		var n := 0
		for x in S["rocce"]:
			if x[2] == i:
				n += 1
		if n == 7:
			grandi_interi[i] = true
			_img("roccia_grande", sch(Hex.centro(Vector2i(g[0], g[1]))), 0, scala * 5.2)
	for x in S["rocce"]:
		if grandi_interi.has(x[2]):
			continue
		_img("roccia%d" % (absi(x[0] * 7 + x[1] * 13) % 7), sch(Hex.centro(Vector2i(x[0], x[1]))), 0, scala * 2.0)

func _tocca(p: Vector2) -> void:
	var v := (p - orig) / scala
	var r := v.y / 1.5
	toccato.emit(Regole.arrotonda(v.x / Hex.S3 - r / 2, r))

func _zoom(f: float, p: Vector2) -> void:
	var n := clampf(scala * f, 10.0, 120.0)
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

