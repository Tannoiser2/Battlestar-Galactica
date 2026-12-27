class_name Regole
extends RefCounted
## Le regole del gioco: stato puro (un dizionario che va e torna dal JSON), senza grafica.
## Un turno: 1) tutti programmano in segreto; 2) le navi si muovono insieme; 3) tutti scelgono i bersagli;
## 4) il fuoco è simultaneo; 5) si smaltisce il calore.

const W := 24
const H := 17
const CLASSI := {
	"cesello": {"nome": "Viper MK I", "lato": "L", "scafo": 9, "spinta": 4, "laser": 2, "missili": 0, "mira": 1, "ruolo": "caccia agile, solo laser"},
	"maglio": {"nome": "Viper MK II", "lato": "L", "scafo": 11, "spinta": 3, "laser": 2, "missili": 2, "mira": 0, "ruolo": "caccia tuttofare"},
	"trivella": {"nome": "Viper MK III", "lato": "L", "scafo": 13, "spinta": 3, "laser": 1, "missili": 4, "mira": 0, "ruolo": "lanciamissili corazzato"},
	"eco": {"nome": "Raider MK I", "lato": "C", "scafo": 9, "spinta": 4, "laser": 2, "missili": 0, "mira": 1, "ruolo": "scheggia veloce, solo laser"},
	"canone": {"nome": "Raider MK II", "lato": "C", "scafo": 11, "spinta": 3, "laser": 2, "missili": 2, "mira": 0, "ruolo": "equilibrato"},
	"requiem": {"nome": "Raider MK III", "lato": "C", "scafo": 13, "spinta": 3, "laser": 1, "missili": 4, "mira": 0, "ruolo": "portatore di missili"},
}
const NOMI := {"L": ["Blu 1", "Blu 2", "Blu 3", "Blu 4", "Blu 5", "Blu 6"], "C": ["Centurione 1", "Centurione 2", "Centurione 3", "Centurione 4", "Centurione 5", "Centurione 6"]}
const LATI := {"L": "Coloniali", "C": "Cylon"}
const MOSSE := {"A": 1, "S": 1, "D": 1, "X": 2, "Y": 2, "L": 2, "R": 2}
const SEZIONI := {1: "scafo", 2: "scafo", 3: "motori", 4: "armi", 5: "sensori", 6: "cabina"}
const CALORE_MAX := 10
const GITTATA_LASER := 8
const GITTATA_MISSILI := 11
const TURNI_MAX := 30
const PV_TORRETTA := 5
const PV_NUCLEO := 18

var S := {}
var rng := RandomNumberGenerator.new()

static func dentro(c: Vector2i) -> bool:
	if c.y < 0 or c.y >= H:
		return false
	var col := c.x + (c.y - (c.y & 1)) / 2
	return col >= 0 and col < W

static func da_colonna(col: int, riga: int) -> Vector2i:
	return Vector2i(col - (riga - (riga & 1)) / 2, riga)

## Il JSON trasforma gli interi in decimali: qui tornano interi.
static func interi(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		for i in v.size():
			v[i] = interi(v[i])
	elif v is Dictionary:
		for k in v:
			v[k] = interi(v[k])
	return v

static func madre_forma(tipo: String) -> Dictionary:
	var D := Hex.DIR
	var es := []
	if tipo == "cantiere":
		var c: Vector2i = D[4] * 2
		for d in 6:
			for _i in 2:
				es.append(c)
				c += D[d]
		es.append_array([Vector2i.ZERO, D[0], D[2], D[4]])
		return {"hex": es, "torrette": [D[0] * 2, D[2] * 2, D[4] * 2], "nuclei": [D[0], D[2], D[4]], "hangar": [D[1] * 2, D[5] * 2]}
	es.append(Vector2i.ZERO)
	for d in 6:
		es.append(D[d])
	for d in [0, 2, 4]:
		es.append_array([D[d] * 2, D[d] * 3, D[d] * 3 + D[d + 1]])
	return {"hex": es, "torrette": [D[0] * 3 + D[1], D[2] * 3 + D[3], D[4] * 3 + D[5]], "nuclei": [D[0] * 3, D[2] * 3, D[4] * 3], "hangar": [D[1], D[5]]}

static func gira(c: Vector2i, n: int) -> Vector2i:
	for _i in posmod(n, 6):
		c = Vector2i(-c.y, c.x + c.y)
	return c

func nuova(cfg: Dictionary) -> void:
	rng.seed = int(cfg.get("seme", randi()))
	S = {"modo": cfg["modo"], "turno": 1, "fase": "manovra", "navi": [], "madri": [], "rocce": [], "storia": [], "vincitore": "", "motivo": "", "attaccante": cfg.get("attaccante", "L")}
	var cont := {"L": 0, "C": 0}
	var tot := {"L": 0, "C": 0}
	for n in cfg["navi"]:
		tot[n["lato"]] += 1
	if S["modo"] != "duello":
		for l in ["L", "C"]:
			if S["modo"] == "guerra" or l != S["attaccante"]:
				_madre(l)
	for n in cfg["navi"]:
		var l: String = n["lato"]
		var i: int = cont[l]
		cont[l] += 1
		var riga := int(round((i + 1) * H / float(tot[l] + 1))) - (1 if l == "C" else 0)
		riga = clampi(riga, 1, H - 2)
		var c := da_colonna(1 if l == "L" else W - 2, riga)
		var m := madre_di(l)
		if not m.is_empty():
			# in difesa si parte schierati davanti alla propria nave madre
			c = da_colonna(8 if l == "L" else W - 9, riga)
		var k: Dictionary = CLASSI[n["classe"]]
		S["navi"].append({"id": l + str(i), "lato": l, "classe": n["classe"], "nome": NOMI[l][i % 6], "ctrl": n.get("ctrl", "ia"), "uid": "", "gioc": "",
			"q": c.x, "r": c.y, "prua": 0 if l == "L" else 3, "pv": k["scafo"], "miss": k["missili"], "calore": 0, "motori": 0, "armi": 0, "sensori": 0,
			"menti": 3, "stordito": 0, "sangue": 1, "boost": 0, "aggancio": [], "viva": 1, "approdo": 0, "abbatt": 0})
	var nr := int(cfg.get("rocce", 0))
	var prove := 0
	while S["rocce"].size() < nr and prove < 900:
		prove += 1
		var c := da_colonna(rng.randi_range(4, W - 5), rng.randi_range(0, H - 1))
		if [c.x, c.y] in S["rocce"]:
			continue
		var ok := true
		for m in S["madri"]:
			ok = ok and Hex.distanza(c, Vector2i(m["q"], m["r"])) > 5
		for v in S["navi"]:
			ok = ok and Hex.distanza(c, pos(v)) > 1
		if ok:
			S["rocce"].append([c.x, c.y])

func _madre(l: String) -> void:
	var tipo := "cantiere" if l == "L" else "guglia"
	var c := da_colonna(4 if l == "L" else W - 5, H / 2)
	var g := 0 if l == "L" else 3
	var f := madre_forma(tipo)
	var m := {"id": "M" + l, "lato": l, "tipo": tipo, "q": c.x, "r": c.y, "giro": g, "hex": [], "torrette": [], "nuclei": [], "hangar": [], "viva": 1}
	for k in ["hex", "torrette", "nuclei", "hangar"]:
		for h in f[k]:
			var p := gira(h, g) + c
			if k in ["torrette", "nuclei"]:
				m[k].append({"q": p.x, "r": p.y, "pv": PV_TORRETTA if k == "torrette" else PV_NUCLEO})
			else:
				m[k].append([p.x, p.y])
	S["madri"].append(m)

static func pos(n: Dictionary) -> Vector2i:
	return Vector2i(n["q"], n["r"])

func madre_di(l: String) -> Dictionary:
	for m in S["madri"]:
		if m["lato"] == l:
			return m
	return {}

func nave(id: String) -> Dictionary:
	for n in S["navi"]:
		if n["id"] == id:
			return n
	return {}

func vive(l := "") -> Array:
	return S["navi"].filter(func(n): return n["viva"] and (l == "" or n["lato"] == l))

static func spinta(n: Dictionary, boost := false) -> int:
	return maxi(1, int(CLASSI[n["classe"]]["spinta"]) - int(n["motori"])) + (2 if boost else 0)

static func puo_boost(n: Dictionary) -> bool:
	return n["calore"] <= 6 and not n["stordito"] and n["motori"] < 3 and not n["approdo"]

func roccia(c: Vector2i) -> bool:
	return [c.x, c.y] in S["rocce"]

func madre_in(c: Vector2i) -> Dictionary:
	for m in S["madri"]:
		if m["viva"] and [c.x, c.y] in m["hex"]:
			return m
	return {}

## Un passo: restituisce [esagono, prua, costo] oppure [] se non si può fare.
func passo(n: Dictionary, c: Vector2i, p: int, k: String, da_fermo: bool, resto: int) -> Array:
	if k == "V":   # ribaltamento: si gira sul posto di 180 gradi, solo come unica mossa
		return [c, posmod(p + 3, 6), resto] if da_fermo and not n["approdo"] else []
	if not MOSSE.has(k) or MOSSE[k] > resto:
		return []
	var v := Hex.vicino(c, p + (-1 if k == "L" else 1 if k == "R" else 0))
	if not dentro(v):
		return []
	var m := madre_in(v)
	if not m.is_empty() and not (n["approdo"] and da_fermo and false):
		if m["lato"] != n["lato"] or not [v.x, v.y] in m["hangar"]:
			return []
	var np := p
	match k:
		"S": np = p - 1
		"D": np = p + 1
		"X": np = p - 2
		"Y": np = p + 2
	return [v, posmod(np, 6), MOSSE[k]]

## Percorso di un piano: [[q,r,prua], ...] partenza compresa; vuoto se il piano non è valido.
func percorso(n: Dictionary, piano: String, boost: bool) -> Array:
	var c := pos(n)
	var p: int = n["prua"]
	var out := [[c.x, c.y, p]]
	if boost and not puo_boost(n):
		return []
	if piano == "H":
		return out if n["approdo"] else []
	var resto := spinta(n, boost)
	for i in piano.length():
		if i > 0 and piano[i - 1] == "V":
			return []
		if i > 0 and not madre_in(c).is_empty():
			return []   # sull'approdo ci si ferma
		var x := passo(n, c, p, piano[i], i == 0, resto)
		if x.is_empty():
			return []
		c = x[0]
		p = x[1]
		resto -= x[2]
		out.append([c.x, c.y, p])
	return out

## Tutti i piani possibili, uno per ogni arrivo diverso (esagono, prua, boost): per l'IA e per i bersagli sulla mappa.
func piani(n: Dictionary) -> Array:
	var visti := {}
	var out := []
	for b in ([false, true] if puo_boost(n) else [false]):
		var pila := [["", pos(n), int(n["prua"]), spinta(n, b), 0]]
		while not pila.is_empty():
			var x: Array = pila.pop_back()
			var s: String = x[0]
			if s != "":
				var k := [x[1], x[2], b]
				if not visti.has(k) or visti[k]["rocce"] > x[4]:
					var d := {"piano": s, "boost": b, "c": x[1], "p": x[2], "rocce": x[4]}
					if visti.has(k):
						out.erase(visti[k])
					visti[k] = d
					out.append(d)
				if s == "V" or not madre_in(x[1]).is_empty():
					continue
			for k in ["A", "S", "D", "X", "Y", "L", "R", "V"]:
				var y := passo(n, x[1], x[2], k, s == "", x[3])
				if not y.is_empty() and s.length() < 6:
					pila.append([s + k, y[0], y[1], x[3] - y[2], x[4] + (1 if roccia(y[0]) else 0)])
	if n["approdo"]:
		out.append({"piano": "H", "boost": false, "c": pos(n), "p": n["prua"], "rocce": 0})
	return out

func d6() -> int:
	return rng.randi_range(1, 6)

func risolvi_manovra(ordini: Dictionary) -> void:
	var ev := {"t": S["turno"], "mosse": {}, "boost": {}, "urti": [], "colpi": [], "pv": {}}
	for n in vive():
		var o: Dictionary = ordini.get(n["id"], {})
		var piano: String = o.get("piano", "A")
		var b: bool = bool(o.get("boost", false))
		var via := percorso(n, piano, b)
		if via.size() < 1 or piano == "":
			b = false
			var tutti := piani(n)
			piano = tutti[0]["piano"]
			via = percorso(n, piano, tutti[0]["boost"])
		ev["mosse"][n["id"]] = via
		n["boost"] = 1 if b else 0
		n["stordito"] = 0
		if b:
			n["calore"] += 3
			ev["boost"][n["id"]] = 1
		if piano == "V":
			n["calore"] += 2
		n["q"] = via[-1][0]
		n["r"] = via[-1][1]
		n["prua"] = via[-1][2]
		for i in range(1, via.size()):
			if n["viva"] and piano != "V" and roccia(Vector2i(via[i][0], via[i][1])):
				var tiro := d6() + d6()
				var serve := 6 + (2 if b else 0)
				if tiro < serve:
					ev["urti"].append(_danno(n, d6() / 2 + 1, "roccia", i / float(via.size() - 1), {}))
		if piano == "H":
			n["pv"] = mini(int(CLASSI[n["classe"]]["scafo"]), n["pv"] + 4)
			n["miss"] = CLASSI[n["classe"]]["missili"]
			n["motori"] = 0
			n["armi"] = 0
			n["sensori"] = 0
			n["menti"] = 3
			n["calore"] = 0
		var m := madre_in(pos(n))
		n["approdo"] = 0 if m.is_empty() else 1
		if n["approdo"] and piano != "H":
			n["prua"] = _uscita(n, m)
	S["storia"].append(ev)
	S["fase"] = "fuoco"
	if _controlla_fine():
		_chiudi_evento()

func _uscita(n: Dictionary, m: Dictionary) -> int:
	var meglio := 0
	var val := 1e9
	for d in 6:
		var v := Hex.vicino(pos(n), d)
		if madre_in(v).is_empty() and dentro(v):
			var x := Hex.centro(v).distance_to(Hex.centro(da_colonna(W / 2, H / 2)))
			if x < val:
				val = x
				meglio = d
	return meglio

## Linea di tiro: rocce e navi madri in mezzo la bloccano.
func libera(a: Vector2i, b: Vector2i, salvo := "") -> bool:
	var n := Hex.distanza(a, b)
	for i in range(1, n):
		var t := i / float(n)
		var q := lerpf(a.x, b.x, t) + 1e-4
		var r := lerpf(a.y, b.y, t) + 2e-4
		var c := arrotonda(q, r)
		if c == a or c == b:
			continue
		if roccia(c):
			return false
		var m := madre_in(c)
		if not m.is_empty() and m["id"] != salvo:
			return false
	return true

static func arrotonda(q: float, r: float) -> Vector2i:
	var s := -q - r
	var a := roundf(q)
	var b := roundf(r)
	var c := roundf(s)
	if absf(a - q) > absf(b - r) and absf(a - q) > absf(c - s):
		a = -b - c
	elif absf(b - r) > absf(c - s):
		b = -a - c
	return Vector2i(int(a), int(b))

## Soglia (con 2 dadi) per colpire; 99 = impossibile.
func soglia(n: Dictionary, arma: String, a: Vector2i, p: int, b: Vector2i, pb: int, ob := {}, fisso := false, salvo := "") -> int:
	var d := Hex.distanza(a, b)
	if d < 1 or d > (GITTATA_LASER if arma == "laser" else GITTATA_MISSILI) or (arma == "missile" and d < 2):
		return 99
	if Hex.scarto(a, p, b) > (30.5 if arma == "laser" else 60.5):
		return 99
	if not libera(a, b, salvo):
		return 99
	var s := 4 + (d + 1) / 2 if arma == "laser" else 5 + d / 5
	s += int(n["sensori"]) + int(n["boost"]) - int(CLASSI[n["classe"]]["mira"])
	if not fisso:
		if ob.get("boost", 0):
			s += 1 if arma == "laser" else 2
		if Hex.scarto(b, pb + 3, a) <= 30.5:
			s -= 2   # in coda al bersaglio
		if roccia(b):
			s += 1
	return clampi(s, 2, 13)

static func prob(s: int) -> float:
	if s > 12:
		return 0.0
	var t := 0
	for a in range(1, 7):
		for b in range(1, 7):
			if a + b >= s:
				t += 1
	return t / 36.0

## Bersagli possibili di una nave: [{id, nome, dist, laser, missile}] (soglie; 99 = no)
func bersagli(n: Dictionary) -> Array:
	var out := []
	if not n["viva"] or n["approdo"]:
		return out
	var laser: bool = CLASSI[n["classe"]]["laser"] - n["armi"] > 0
	for o in vive():
		if o["lato"] == n["lato"] or o["approdo"]:
			continue
		var l := soglia(n, "laser", pos(n), n["prua"], pos(o), o["prua"], o) if laser else 99
		var m := 99
		if n["miss"] > 0 and o["id"] in n["aggancio"]:
			m = soglia(n, "missile", pos(n), n["prua"], pos(o), o["prua"], o)
		if l <= 12 or m <= 12:
			out.append({"id": o["id"], "nome": o["nome"], "dist": Hex.distanza(pos(n), pos(o)), "laser": l, "missile": m})
	for md in S["madri"]:
		if md["lato"] == n["lato"] or not md["viva"]:
			continue
		for t in ["nuclei", "torrette"]:
			for i in md[t].size():
				var x: Dictionary = md[t][i]
				if x["pv"] <= 0:
					continue
				var l := soglia(n, "laser", pos(n), n["prua"], pos(x), 0, {}, true, md["id"]) if laser else 99
				var m := soglia(n, "missile", pos(n), n["prua"], pos(x), 0, {}, true, md["id"]) if n["miss"] > 0 else 99
				if l <= 12 or m <= 12:
					out.append({"id": "%s:%s%d" % [md["id"], "N" if t == "nuclei" else "T", i], "nome": ("Nucleo %d" if t == "nuclei" else "Torretta %d") % (i + 1),
						"dist": Hex.distanza(pos(n), pos(x)), "laser": l, "missile": m})
	out.sort_custom(func(a, b): return mini(a["laser"], a["missile"]) < mini(b["laser"], b["missile"]))
	return out

func parte(id: String) -> Dictionary:
	var p := id.split(":")
	for m in S["madri"]:
		if m["id"] == p[0]:
			return m["nuclei" if p[1][0] == "N" else "torrette"][int(p[1].substr(1))]
	return {}

## ordini: {id: {"laser": id bersaglio o "", "missile": ...}}
func risolvi_fuoco(ordini: Dictionary) -> void:
	var ev: Dictionary = S["storia"][-1]
	var tiri := []
	for n in vive():
		var o: Dictionary = ordini.get(n["id"], {})
		var bs := bersagli(n)
		for arma in ["laser", "missile"]:
			for b in bs:
				if b["id"] == str(o.get(arma, "")) and b[arma] <= 12:
					var volte: int = maxi(0, CLASSI[n["classe"]]["laser"] - n["armi"]) if arma == "laser" else 1
					for _i in volte:
						tiri.append({"da": n["id"], "a": b["id"], "arma": arma, "s": b[arma]})
					if arma == "laser":
						n["calore"] += 1
					else:
						n["miss"] -= 1
	for m in S["madri"]:
		if not m["viva"]:
			continue
		for i in m["torrette"].size():
			var t: Dictionary = m["torrette"][i]
			if t["pv"] <= 0:
				continue
			var best := {}
			var bd := 7
			for o in vive():
				var d := Hex.distanza(pos(t), pos(o))
				if o["lato"] != m["lato"] and not o["approdo"] and d < bd and libera(pos(t), pos(o), m["id"]):
					bd = d
					best = o
			if not best.is_empty():
				tiri.append({"da": "%s:T%d" % [m["id"], i], "a": best["id"], "arma": "laser", "s": 5 + (bd + 1) / 2 + int(best["boost"])})
	# prima tutti i tiri, poi tutti i danni: il fuoco è simultaneo
	for t in tiri:
		t["dadi"] = [d6(), d6()]
		t["ok"] = 1 if t["dadi"][0] + t["dadi"][1] >= t["s"] else 0
		if not t["ok"]:
			# sangue freddo dei piloti Coloniali: una volta a partita ritirano un laser mancato di poco
			var n := nave(t["da"])
			if not n.is_empty() and n["lato"] == "L" and n["sangue"] and t["dadi"][0] + t["dadi"][1] >= t["s"] - 2:
				n["sangue"] = 0
				t["dadi"] = [d6(), d6()]
				t["ritiro"] = 1
				t["ok"] = 1 if t["dadi"][0] + t["dadi"][1] >= t["s"] else 0
	for t in tiri:
		if t["ok"]:
			var danno := (d6() + 1) / 2 if t["arma"] == "laser" else d6() + 1
			if ":" in t["a"]:
				var x := parte(t["a"])
				if t["arma"] == "missile":
					danno += 1
				t["danno"] = danno
				if x["pv"] > 0:
					x["pv"] = maxi(0, x["pv"] - danno)
					t["giu"] = 1 if x["pv"] == 0 else 0
			else:
				t.merge(_danno(nave(t["a"]), danno, t["da"], 1.0, nave(t["da"])), false)
		ev["colpi"].append(t)
	for m in S["madri"]:
		if m["viva"] and m["nuclei"].all(func(x): return x["pv"] <= 0):
			m["viva"] = 0
			ev["madre"] = m["id"]
			for n in vive(m["lato"]):
				if n["approdo"]:
					n["viva"] = 0
					n["pv"] = 0
	# calore e agganci per il turno dopo
	for n in vive():
		if n["calore"] > CALORE_MAX:
			ev["urti"].append(_danno(n, 1, "calore", 1.0, {}))
			n["calore"] = CALORE_MAX
		n["calore"] = maxi(0, n["calore"] - 2)
		n["aggancio"] = []
		for o in vive():
			if o["lato"] != n["lato"] and not o["approdo"] and Hex.distanza(pos(n), pos(o)) <= GITTATA_MISSILI and Hex.scarto(pos(n), n["prua"], pos(o)) <= 60.5 and libera(pos(n), pos(o)):
				n["aggancio"].append(o["id"])
	_chiudi_evento()
	if not _controlla_fine():
		S["turno"] += 1
		S["fase"] = "manovra"

func _danno(n: Dictionary, danno: int, causa: String, quando: float, autore: Dictionary) -> Dictionary:
	var e := {"nave": n["id"], "causa": causa, "danno": danno, "sez": "", "quando": quando, "giu": 0}
	if not n["viva"]:
		return e
	var s: String = SEZIONI[d6()]
	if s == "scafo":
		danno += 1
	elif s == "cabina":
		if n["lato"] == "L":
			n["stordito"] = 1
		else:
			n["menti"] -= 1
	else:
		n[s] += 1
	e["danno"] = danno
	e["sez"] = s
	n["pv"] = maxi(0, n["pv"] - danno)
	if n["pv"] <= 0 or n["menti"] <= 0:
		n["pv"] = 0
		n["viva"] = 0
		e["giu"] = 1
		if not autore.is_empty():
			autore["abbatt"] += 1
	return e

func _chiudi_evento() -> void:
	var ev: Dictionary = S["storia"][-1]
	for n in S["navi"]:
		ev["pv"][n["id"]] = n["pv"]

func _controlla_fine() -> bool:
	var l := vive("L").size()
	var c := vive("C").size()
	var v := ""
	var perche := ""
	for m in S["madri"]:
		if not m["viva"]:
			var altro := "C" if m["lato"] == "L" else "L"
			v = altro if v == "" else "P"
			perche = "nave madre distrutta"
	if v == "":
		if l == 0 and c == 0:
			v = "P"
			perche = "nessun superstite"
		elif l == 0 or c == 0:
			v = "C" if l == 0 else "L"
			perche = "tutti i caccia avversari distrutti"
			if S["modo"] == "assalto" and v == S["attaccante"]:
				v = ""   # l'attaccante deve ancora abbattere la nave madre
		if v == "" and S["turno"] >= TURNI_MAX and S["fase"] == "fuoco" and not S["storia"][-1]["pv"].is_empty():
			perche = "tempo scaduto"
			if S["modo"] == "assalto":
				v = "C" if S["attaccante"] == "L" else "L"
			else:
				var pl := _forza("L")
				var pc := _forza("C")
				v = "L" if pl > pc else "C" if pc > pl else "P"
	if v == "":
		return false
	S["vincitore"] = v
	S["motivo"] = perche
	S["fase"] = "fine"
	return true

func _forza(l: String) -> int:
	var t := 0
	for n in vive(l):
		t += n["pv"]
	for m in S["madri"]:
		if m["lato"] == l:
			for x in m["nuclei"]:
				t += x["pv"]
	return t
