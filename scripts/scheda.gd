class_name Scheda
extends Control
## La scheda di volo stampata, compilata da sola: carburante, ventaglio dei danni, sistemi,
## equipaggio e registro dei movimenti. Le coordinate sono quelle della scansione (in verticale);
## sullo schermo il foglio è girato di 90° in senso orario, come si legge al tavolo.

const LARGA := 1198.0
const ALTA := 1550.0
const SEGNO := Color(0.82, 0.08, 0.06, 0.9)
const LAPIS := Color(0.05, 0.16, 0.55)

## cerchi di fusoliera e motori, dal settore esterno a quello centrale (scheda Viper)
const FUSOLIERA := [
	[Vector2(337, 1199), Vector2(411, 1237), Vector2(484, 1260), Vector2(553, 1270)],
	[Vector2(371, 1141), Vector2(436, 1172), Vector2(497, 1193), Vector2(558, 1202)],
	[Vector2(408, 1081), Vector2(462, 1106), Vector2(512, 1123), Vector2(563, 1131)],
	[Vector2(444, 1020), Vector2(486, 1042), Vector2(527, 1055), Vector2(570, 1061)],
	[Vector2(481, 961), Vector2(511, 976), Vector2(542, 985), Vector2(575, 991)],
	[Vector2(519, 901), Vector2(538, 912), Vector2(559, 919), Vector2(580, 922)],
]
const MOTORI := [
	[Vector2(143, 979), Vector2(191, 1064), Vector2(268, 1149)],
	[Vector2(205, 955), Vector2(247, 1026), Vector2(311, 1098)],
	[Vector2(272, 926), Vector2(305, 987), Vector2(357, 1042)],
	[Vector2(337, 899), Vector2(363, 944), Vector2(404, 990)],
	[Vector2(401, 869), Vector2(421, 903), Vector2(450, 937)],
	[Vector2(464, 839), Vector2(478, 863), Vector2(498, 885)],
]
## settori di puntamento e spazi per scrivere la base delle armi
const MIRA_L := [Vector2(128, 885), Vector2(192, 866), Vector2(261, 848), Vector2(329, 830), Vector2(397, 812), Vector2(463, 798)]
const MIRA_T := [Vector2(128, 668), Vector2(192, 680), Vector2(262, 700), Vector2(330, 722), Vector2(398, 744), Vector2(463, 760)]
const BASE_L := [Vector2(137, 862), Vector2(196, 845), Vector2(266, 830), Vector2(335, 822), Vector2(402, 808), Vector2(468, 798)]
const BASE_T := [Vector2(135, 692), Vector2(196, 705), Vector2(266, 718), Vector2(333, 732), Vector2(400, 750), Vector2(468, 760)]
const VETTORI := [Vector2(220, 500), Vector2(345, 590)]
const PILOTA := [Vector2(420, 424), Vector2(433, 447), Vector2(447, 471), Vector2(461, 495), Vector2(477, 520), Vector2(492, 545)]
const VITALE := Vector2(528, 608)
## registro: tre pannelli da dieci righe; per ogni mossa le posizioni di ◀ ● ▶
const RIGHE := [697, 747, 797, 851, 903, 954, 997, 1048, 1100, 1154]
const PANNELLI := [
	{"turbo": 1430, "gruppi": [[1391, 1367, 1337], [1274, 1246, 1220], [1151, 1125, 1097]]},
	{"turbo": 926, "gruppi": [[893, 865, 838], [769, 743, 715], [648, 622, 592]]},
	{"turbo": 413, "gruppi": [[381, 350, 322], [262, 231, 204], [141, 109, 78]]},
]

var g: Gioco
var id := ""
var foglio: Texture2D
var _k := 1.0
var _d := Vector2.ZERO   # la scheda Raider è la stessa, spostata di poco

func _init(gioco: Gioco, nave: String) -> void:
	g = gioco
	id = nave
	var lato: String = g.R.nave(id).get("lato", "L")
	foglio = load("res://assets/schede/%s.webp" % ("viper" if lato == "L" else "raider"))
	_d = Vector2.ZERO if lato == "L" else Vector2(-4, -10)
	custom_minimum_size = Vector2(ALTA, LARGA) * 0.56

## da un punto della scansione a un punto sullo schermo
func _p(v: Vector2) -> Vector2:
	return Vector2(ALTA - v.y, v.x) * _k

func _x(v: Vector2, r := 9.0) -> void:
	var p := _p(v)
	var s := r * _k
	draw_line(p - Vector2(s, s), p + Vector2(s, s), SEGNO, 3.0 * _k + 1.0, true)
	draw_line(p + Vector2(-s, s), p + Vector2(s, -s), SEGNO, 3.0 * _k + 1.0, true)

func _cerchio(v: Vector2, r := 11.0, c := SEGNO) -> void:
	draw_circle(_p(v), r * _k, Color(c, 0.35))
	draw_arc(_p(v), r * _k, 0, TAU, 20, c, 2.0, true)

func _scrivi(v: Vector2, s: String, dim := 24.0, c := LAPIS) -> void:
	var d := maxi(10, int(dim * _k))
	var w := Tema.forte.get_string_size(s, 0, -1, d)
	draw_string(Tema.forte, _p(v) + Vector2(-w.x / 2, d * 0.36), s, 0, -1, d, c)

func _draw() -> void:
	var n := g.R.nave(id)
	if n.is_empty() or foglio == null:
		return
	_k = minf(size.x / ALTA, size.y / LARGA)
	draw_set_transform(Vector2(ALTA * _k, 0), PI / 2, Vector2(_k, _k))
	draw_texture_rect(foglio, Rect2(0, 0, LARGA, ALTA), false)
	draw_set_transform(Vector2.ZERO)
	var K: Dictionary = Regole.CLASSI[n["classe"]]
	var viper: bool = n["lato"] == "L"
	var fy := 1283.0 if viper else 1273.0
	var fx := 628.0 if viper else 622.0
	for i in range(int(n["carb"]), 30):
		_x(Vector2(fx, fy - (29 - i) * 35.05), 10)
	# ventaglio: i settori spazzati si cancellano per intero
	var spazzati: int = n["fus"] / 4
	for i in 6:
		for j in 4:
			if i * 4 + j < n["fus"]:
				_x(FUSOLIERA[i][j] + _d)
		for j in 3:
			if i < n["mot"] or (i == n["mot"] and j < n["motp"]):
				_x(MOTORI[i][j] + _d)
		if i < Regole.penalita(n):
			_x(MIRA_L[i] + _d, 24)
			_x(MIRA_T[i] + _d, 24)
		if i == mini(5, Regole.penalita(n)):
			_scrivi(BASE_L[i] + _d, str(int(K["base"]) + i), 30)
			if K["missili"]:
				_scrivi(BASE_T[i] + _d, str(int(K["base_t"]) + i), 30)
	var vet := Regole.max_vettori(n)
	for i in 3 - vet:
		if i < 2:
			_x(VETTORI[i] + _d, 34)
	# sistemi
	var sx := 0.0 if viper else -2.0
	var sy := 0.0 if viper else -12.0
	var turbo_y: float = 1251.0 if n["turbo_via"] else 1313.0 if n["ora"].has("turbo") or Regole.turbo(n) == 0 else 1380.0
	_cerchio(Vector2(112 + sx, turbo_y + sy))
	_scrivi(Vector2(128 + sx, 1432 + sy), str(K["turbo"]), 26)
	_cerchio(Vector2(210 + sx, (1393.0 if n["ferite"] > 0 else 1462.0) + sy))
	for i in n["laser"].size():
		_cerchio(Vector2([306, 399, 497][i] + sx, (1461.0 if n["laser"][i] else 1392.0) + sy))
	if K["missili"]:
		_cerchio(Vector2(585 + sx, (1461.0 if n["miss"] > 0 else 1390.0) + sy))
		for i in range(int(n["miss"]), 4):
			_x(Vector2(621 + sx, 1471 + sy - i * 29), 11)
	# equipaggio
	if viper:
		for i in mini(6, n["ferite"]):
			_x(PILOTA[i], 10)
		if n["vitale"]:
			_x(VITALE, 11)
	else:
		var stato := [[449, 414, 381, 346], [297, 263, 230, 198], [154, 121, 88, 55]]
		var posti := [{"P": 419, "G": 394, "S": 369}, {"P": 263, "G": 237, "S": 211}, {"P": 142, "G": 117, "S": 92}]
		for i in 3:
			var c: Dictionary = n["cil"][i]
			var s: int = 3 if c["colpi"] >= 2 else 2 if c["colpi"] == 1 else 1 if c["disturbo"] > 0 else 0
			_cerchio(Vector2(539 + i, stato[i][s]), 13)
			_cerchio(Vector2(575, posti[i][c["ruolo"]]), 12, LAPIS)
	_registro(n)
	# intestazione scritta a mano
	_scrivi(Vector2(1185, 1300), "%s   %s" % [n["nome"], K["nome"]], 26)

func _registro(n: Dictionary) -> void:
	var righe := []
	for i in g.R.S["storia"].size():
		var ev: Dictionary = g.R.S["storia"][i]
		var p: Array = ev.get("piani", {}).get(id, [])
		if p.is_empty():
			continue
		var piano: String = p[0]
		# il turbo può chiedere due righe: ne stanno tre mosse per riga
		for k in range(0, maxi(1, piano.length()), 3):
			righe.append([ev["t"], piano.substr(k, 3), p[1]])
	var sposta := 0.0 if n["lato"] == "L" else -4.0
	for i in righe.size():
		var quale := maxi(0, righe.size() - 30) + i
		if quale >= righe.size():
			break
		var x: float = RIGHE[i % 10] + sposta
		var pan: Dictionary = PANNELLI[(i / 10) % 3]
		var r: Array = righe[quale]
		_scrivi(Vector2(x, pan["turbo"] + 48), str(r[0]), 22)
		if r[2]:
			_cerchio(Vector2(x, pan["turbo"]), 10)
		var mosse: String = r[1]
		for m in mosse.length():
			var k := mosse[m]
			var quale_segno: int = 0 if k in ["S", "X"] else 2 if k in ["D", "Y"] else 1
			var v := Vector2(x, pan["gruppi"][m][quale_segno])
			_cerchio(v, 13)
			if k in ["X", "Y"]:
				draw_arc(_p(v), 18 * _k, 0, TAU, 24, SEGNO, 2.0, true)
