class_name Scheda
extends Control
## La scheda di gioco del pilota (Game Sheet), disegnata: la ruota dei danni con i cinque spicchi
## (fusoliera, motori, puntamento, rotta, abitacolo), il carburante e lo stato dei sistemi.
## Il danno gira in senso orario: fusoliera -> motori -> puntamento -> rotta.
var n: Dictionary = {}

func _init() -> void:
	custom_minimum_size = Vector2(372, 352)
	mouse_filter = MOUSE_FILTER_IGNORE

func mostra(nave: Dictionary) -> void:
	n = nave
	queue_redraw()

const SPICCHI := [["ABITACOLO", -126.0, -54.0], ["FUSOLIERA", -54.0, 18.0], ["MOTORI", 18.0, 90.0], ["PUNTAMENTO", 90.0, 162.0], ["ROTTA", 162.0, 234.0]]

func _settore(c: Vector2, r1: float, r2: float, a1: float, a2: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	var passi := 10
	for i in passi + 1:
		p.append(c + Vector2.from_angle(deg_to_rad(lerpf(a1, a2, i / float(passi)))) * r2)
	for i in passi + 1:
		p.append(c + Vector2.from_angle(deg_to_rad(lerpf(a2, a1, i / float(passi)))) * r1)
	return p

func _testo(s: String, p: Vector2, dim: int, col: Color, f: Font = null) -> void:
	var ff: Font = f if f else Tema.testo
	var w := ff.get_string_size(s, 0, -1, dim).x
	draw_string(ff, p + Vector2(-w / 2, dim * 0.36), s, 0, -1, dim, col)

func _cerchietto(p: Vector2, r: float, segnato: bool, col: Color) -> void:
	draw_arc(p, r, 0, TAU, 12, col, 1.5, true)
	if segnato:
		draw_line(p + Vector2(-r, -r) * 0.75, p + Vector2(r, r) * 0.75, Tema.ROSSO, 2.0, true)
		draw_line(p + Vector2(-r, r) * 0.75, p + Vector2(r, -r) * 0.75, Tema.ROSSO, 2.0, true)

func _draw() -> void:
	if n.is_empty():
		return
	var carta := Color("0d1320")
	var inch := Color("c7cfdd")
	var spento := Color(0.55, 0.15, 0.12, 0.55)
	draw_style_box(Tema.box(carta, Tema.LINEA, 2, 6, 0), Rect2(Vector2.ZERO, size))
	var c := Vector2(194, 164)
	var r0 := 28.0
	var dr := 17.6
	var T: Dictionary = Regole.TIPI[n["mk"]]
	# --- anelli
	for s in SPICCHI:
		var a1: float = s[1]
		var a2: float = s[2]
		for i in 6:
			var ro := r0 + dr * (6 - i)
			var ri := ro - dr
			var crossed := false
			match s[0]:
				"FUSOLIERA": crossed = n["fus"][i] == 0
				"MOTORI": crossed = n["mot"][i] == 0
				"PUNTAMENTO": crossed = n["mira"][i] == 1
				"ROTTA": crossed = n["rotta"][i / 2] == 1
			if crossed:
				draw_colored_polygon(_settore(c, ri, ro, a1, a2), spento)
		draw_polyline(_settore(c, r0, r0 + dr * 6, a1, a2), inch, 1.5, true)
		var lab := c + Vector2.from_angle(deg_to_rad((a1 + a2) / 2)) * (r0 + dr * 6 + 12)
		_testo(s[0], lab, 13, Tema.GIALLO, Tema.forte)
	for i in range(1, 6):
		var r := r0 + dr * i
		for s in SPICCHI:
			if s[0] == "ABITACOLO" or (s[0] == "ROTTA" and i % 2 == 1):
				continue
			draw_arc(c, r, deg_to_rad(s[1]), deg_to_rad(s[2]), 10, Color(inch, 0.6), 1.0, true)
	# --- contenuti
	for i in 6:
		var rm := r0 + dr * (5.5 - i)
		# fusoliera: 4 cerchietti per arco
		for k in 4:
			var a := lerpf(-54.0, 18.0, (k + 0.7) / 4.4)
			_cerchietto(c + Vector2.from_angle(deg_to_rad(a)) * rm, 4.6, k >= n["fus"][i], inch)
		# motori: 3 cerchietti e i movimenti
		for k in 3:
			var a := lerpf(18.0, 90.0, (k + 0.6) / 6.4)
			_cerchietto(c + Vector2.from_angle(deg_to_rad(a)) * rm, 4.6, k >= n["mot"][i], inch)
		var am := c + Vector2.from_angle(deg_to_rad(70.0)) * rm
		_testo("%d/%d" % [Regole.TURBO_ARCO[i], Regole.NORMALE_ARCO[i]], am, 11, inch)
		# puntamento: le basi d'arma, +1 per arco
		var ap := c + Vector2.from_angle(deg_to_rad(126.0)) * rm
		var t := "L%d" % (T["base_l"] + i)
		if T["siluri"] > 0:
			t += " S%d" % (T["base_s"] + i)
		_testo(t, ap, 11, inch)
	for j in 3:
		var a := c + Vector2.from_angle(deg_to_rad(198.0)) * (r0 + dr * (5 - j * 2))
		_testo("%d virat%s" % [3 - j, "e" if j < 2 else "a"], a, 11, inch)
	# abitacolo
	if n["lato"] == "L":
		for k in 6:
			var a := lerpf(-120.0, -60.0, (k + 0.5) / 6.0)
			var p := c + Vector2.from_angle(deg_to_rad(a)) * (r0 + dr * 4.6)
			_cerchietto(p, 6.5, k < n["ferite"], inch)
			if k >= 3:
				_testo(str(Regole.SVENIMENTO[k - 3]), p, 9, inch)
		var ls := c + Vector2.from_angle(deg_to_rad(-90.0)) * (r0 + dr * 2.4)
		_cerchietto(ls, 7.5, n["aria"] >= 0, inch)
		_testo("aria" if n["aria"] < 0 else "%d turni" % n["aria"], ls + Vector2(0, 16), 11, Tema.ROSSO if n["aria"] >= 0 else inch)
		draw_string(Tema.testo, Vector2(size.x - 92, 22), "pilota %d" % n["pil"], 0, -1, 13, Tema.TESTO)
		draw_string(Tema.testo, Vector2(size.x - 92, 38), "mira %d" % n["gun"], 0, -1, 13, Tema.TESTO)
	else:
		for k in 3:
			var a := lerpf(-118.0, -62.0, (k + 0.5) / 3.0)
			var p := c + Vector2.from_angle(deg_to_rad(a)) * (r0 + dr * 4.0)
			var cy: Dictionary = n["cyl"][k]
			var ruolo: String = ["P", "M", "R"][n["ruoli"].find(k)]
			var col := Tema.TESTO if Regole.cylon_ok(cy) else Tema.ROSSO
			_testo(Regole.CYLON[k][0] + ruolo, p + Vector2(0, -14), 12, col, Tema.forte)
			for f in 2:
				_cerchietto(p + Vector2(-5 + f * 10, 4), 4.2, f < cy["ferite"], inch)
			if cy["dis"] and cy["ferite"] < 2:
				_testo("disturbato", p + Vector2(0, 18), 9, Tema.ROSSO)
	draw_circle(c, r0 - 3, Color("1a2436"))
	_testo("MK " + "I".repeat(n["mk"]), c, 14, Tema.lato(n["lato"]), Tema.forte)
	# --- sistemi (a sinistra)
	var y := 12.0
	var turbo_s: String = {"ok": "turbo pronto", "guasto": "turbo guasto", "distrutto": "turbo distrutto"}[n["turbo"]]
	if n["turbo"] == "ok" and not Regole.cond(n, "turbo").is_empty():
		turbo_s = "turbo guasto"
	draw_string(Tema.testo, Vector2(8, y + 10), turbo_s, 0, -1, 13, Tema.TESTO if turbo_s == "turbo pronto" else Tema.ROSSO)
	draw_string(Tema.testo, Vector2(8, y + 26), "costo %d" % T["turbo"], 0, -1, 12, Tema.TENUE)
	y = 312
	draw_string(Tema.testo, Vector2(8, y + 4), "laser", 0, -1, 12, Tema.TENUE)
	for i in n["laser"].size():
		_cerchietto(Vector2(52 + i * 16, y), 5.0, not n["laser"][i], inch)
	if n["siluri"].size() > 0:
		draw_string(Tema.testo, Vector2(size.x - 122, y + 4), "siluri", 0, -1, 12, Tema.TENUE)
	for i in n["siluri"].size():
		var r := Rect2(size.x - 82 + i * 18, y - 6, 13, 13)
		draw_rect(r, inch, false, 1.5)
		if n["siluri"][i]:
			draw_rect(r.grow(-3), Tema.GIALLO)
	# --- carburante: 30 caselle
	var x0 := 8.0
	var wq := (size.x - 16) / 30.0
	for i in 30:
		var r := Rect2(x0 + i * wq, 330, wq - 2, 14)
		draw_rect(r, inch, false, 1.0)
		if i < n["carb"]:
			draw_rect(r.grow(-2), Color(Tema.AZZURRO, 0.8) if n["carb"] > 8 else Tema.ROSSO)
	draw_string(Tema.testo, Vector2(size.x / 2 - 40, y + 4), "carburante %d" % n["carb"], 0, -1, 12, Tema.TENUE)
