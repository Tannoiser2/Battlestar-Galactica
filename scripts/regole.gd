class_name Regole
extends RefCounted
## Le regole del gioco da tavolo Battlestar Galactica (FASA, 1979), dalle scansioni del regolamento.
## Stato puro (un dizionario che va e torna dal JSON), senza grafica.
## Un turno: 1) tutti scrivono in segreto i movimenti; 2) i caccia si muovono; 3) tutti dichiarano il fuoco;
## 4) il fuoco è simultaneo; 5) i guai incassati valgono per il turno dopo.

const H := 17
const FOGLIO := 20   # colonne di un foglio mappa
const CLASSI := {
	"cesello": {"nome": "Viper MK I", "lato": "L", "mk": 1, "scafo": 24, "laser": 3, "base": 2, "gittata": 11, "missili": 0, "base_t": 0, "gittata_t": 0, "turbo": 2, "ruolo": "3 laser, niente siluri"},
	"maglio": {"nome": "Viper MK II", "lato": "L", "mk": 2, "scafo": 24, "laser": 2, "base": 3, "gittata": 10, "missili": 2, "base_t": 6, "gittata_t": 7, "turbo": 3, "ruolo": "2 laser, 2 siluri"},
	"trivella": {"nome": "Viper MK III", "lato": "L", "mk": 3, "scafo": 24, "laser": 1, "base": 4, "gittata": 9, "missili": 4, "base_t": 3, "gittata_t": 10, "turbo": 4, "ruolo": "1 laser, 4 siluri"},
	"eco": {"nome": "Raider MK I", "lato": "C", "mk": 1, "scafo": 24, "laser": 3, "base": 2, "gittata": 11, "missili": 0, "base_t": 0, "gittata_t": 0, "turbo": 2, "ruolo": "3 laser, niente siluri"},
	"canone": {"nome": "Raider MK II", "lato": "C", "mk": 2, "scafo": 24, "laser": 2, "base": 3, "gittata": 10, "missili": 2, "base_t": 6, "gittata_t": 7, "turbo": 3, "ruolo": "2 laser, 2 siluri"},
	"requiem": {"nome": "Raider MK III", "lato": "C", "mk": 3, "scafo": 24, "laser": 1, "base": 4, "gittata": 9, "missili": 4, "base_t": 3, "gittata_t": 10, "turbo": 4, "ruolo": "1 laser, 4 siluri"},
}
const NOMI := {"L": ["Blu 1", "Blu 2", "Blu 3", "Blu 4", "Blu 5", "Blu 6"], "C": ["Centurione 1", "Centurione 2", "Centurione 3", "Centurione 4", "Centurione 5", "Centurione 6"]}
const LATI := {"L": "Coloniali", "C": "Cylon"}
const CARBURANTE := 30
## velocità per numero di settori Motori cancellati (dall'esterno verso il centro)
const NORMALE := [3, 3, 2, 2, 1, 1, 0]
const TURBO := [6, 5, 4, 3, 2, 0, 0]
const VETTORI := [3, 2, 1]
const MOSSE := {"A": 1, "S": 1, "D": 1, "X": 2, "Y": 2}
const GIRI := {"A": 0, "S": -1, "D": 1, "X": -2, "Y": 2}
const BLOCCHI := ["sterzo bloccato a sinistra", "sterzo bloccato diritto", "sterzo bloccato a destra", "niente virate a sinistra", "niente avanti diritto", "niente virate a destra"]
const CILONI := ["Alfa", "Beta", "Gamma"]
## Tavole dei danni [fusoliera, motori, carburante, effetto]: il dado rosso sceglie la tavola, il bianco la riga.
const TAVOLE := [
	[[1, 0, 0, ""], [1, 0, 0, ""], [1, 0, 0, ""], [0, 1, 0, ""], [0, 1, 0, ""], [0, 0, 1, ""]],
	[[2, 0, 0, "ferito"], [2, 0, 0, "sterzo"], [2, 0, 0, "stabile"], [0, 1, 0, "velocita"], [0, 1, 0, "turbo"], [0, 0, 2, ""]],
	[[3, 0, 0, ""], [3, 0, 0, ""], [3, 0, 0, ""], [0, 2, 0, ""], [0, 2, 0, ""], [0, 0, 4, ""]],
	[[4, 0, 0, "ferito"], [4, 0, 0, "sterzo"], [4, 0, 0, "stabile"], [0, 2, 0, "velocita"], [0, 2, 0, "turbo"], [0, 0, 6, ""]],
	[[5, 0, 0, "ferito"], [5, 0, 0, "sterzo"], [5, 0, 0, "stabile"], [0, 3, 0, "velocita"], [0, 3, 0, "turbo"], [0, 0, 8, ""]],
	[[1, 0, 0, "arma"], [1, 0, 0, "mira"], [1, 0, 0, "vitale"], [0, 3, 0, "turbo_via"], [0, 0, 0, "cabina"], [0, 0, 0, "scoppio"]],
]
## tiro delle torrette per distanza 1..8
const TIRO_TORRETTA := [4, 6, 7, 8, 9, 10, 11, 12]
## giri di riparazione a terra
const RIPARA := {"vitale": 1, "cilone": 3, "arma": 3, "turbo": 3}

var S := {}
var rng := RandomNumberGenerator.new()

# ------------------------------------------------------------ geometria
static func da_colonna(col: int, riga: int) -> Vector2i:
	return Vector2i(col - (riga - (riga & 1)) / 2, riga)

static func colonna(c: Vector2i) -> int:
	return c.x + (c.y - (c.y & 1)) / 2

static func centro_foglio(i: int) -> Vector2i:
	return da_colonna(FOGLIO * i + FOGLIO / 2, H / 2)

func larghezza() -> int:
	return int(S.get("w", FOGLIO))

func dentro(c: Vector2i) -> bool:
	if c.y < 0 or c.y >= H:
		return false
	var col := colonna(c)
	return col >= 0 and col < larghezza()

static func gira(c: Vector2i, n: int) -> Vector2i:
	for _i in posmod(n, 6):
		c = Vector2i(-c.y, c.x + c.y)
	return c

## Arco di tiro: la fila davanti al muso e le due file ai suoi fianchi.
static func in_arco(a: Vector2i, p: int, b: Vector2i) -> bool:
	var v := gira(b - a, -p)
	return absi(v.y) <= 1 and 2 * v.x + v.y > 0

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

static func pos(n: Dictionary) -> Vector2i:
	return Vector2i(n["q"], n["r"])

func d6() -> int:
	return rng.randi_range(1, 6)

func dadi() -> int:
	return d6() + d6()

# ------------------------------------------------------------ preparazione
func nuova(cfg: Dictionary) -> void:
	rng.seed = int(cfg.get("seme", randi()))
	var modo: String = cfg["modo"]
	var att: String = cfg.get("attaccante", "L")
	var fogli: int = {"duello": 1, "assalto": 2, "guerra": 3}[modo]
	S = {"modo": modo, "attaccante": att, "w": FOGLIO * fogli, "fogli": [], "turno": 1, "fase": "manovra", "navi": [], "madri": [], "rocce": [], "storia": [], "vincitore": "", "motivo": ""}
	for i in fogli:
		S["fogli"].append("")
	if modo == "assalto":
		var dif := "C" if att == "L" else "L"
		_madre(dif, 0 if dif == "L" else 1)
	elif modo == "guerra":
		_madre("L", 0)
		_madre("C", 2)
	var cont := {"L": 0, "C": 0}
	var tot := {"L": 0, "C": 0}
	for n in cfg["navi"]:
		tot[n["lato"]] += 1
	for n in cfg["navi"]:
		var l: String = n["lato"]
		var i: int = cont[l]
		cont[l] += 1
		var riga := clampi(int(round((i + 1) * H / float(tot[l] + 1))) - (1 if l == "C" else 0), 1, H - 2)
		var c := da_colonna(2 if l == "L" else larghezza() - 3, riga)
		var nv := nuova_nave(l + str(i), n["classe"], NOMI[l][i % 6], n.get("ctrl", "ia"))
		nv["q"] = c.x
		nv["r"] = c.y
		var m := madre_di(l)
		if not m.is_empty():
			# chi ha la nave madre parte dai tubi di lancio; gli altri aspettano nell'hangar
			var tubi: Array = m["tubi"]
			var t: Dictionary = tubi[i % tubi.size()]
			nv["terra"] = "tubo" if i < tubi.size() else "hangar"
			nv["attesa"] = 0 if i < tubi.size() else 2
			nv["q"] = t["q"]
			nv["r"] = t["r"]
			nv["prua"] = t["dir"]
		S["navi"].append(nv)
	_semina_rocce(int(cfg.get("rocce", 0)))

## Gli ammassi stanno solo sui fogli senza navi: al massimo due grandi, gli altri piccoli.
func _semina_rocce(quanti: int) -> void:
	var liberi := []
	for i in S["fogli"].size():
		if S["fogli"][i] == "":
			liberi.append(i)
	var grandi := mini(2, quanti / 6)
	var messi := 0
	var prove := 0
	while messi < quanti and prove < 1500 and not liberi.is_empty():
		prove += 1
		var f: int = liberi[rng.randi() % liberi.size()]
		var margine := 4 if S["modo"] == "duello" else 1
		var c := da_colonna(f * FOGLIO + rng.randi_range(margine, FOGLIO - 1 - margine), rng.randi_range(1, H - 2))
		var gruppo := [c]
		if messi < grandi:
			for d in 6:
				gruppo.append(Hex.vicino(c, d))
		var ok := true
		for g in gruppo:
			ok = ok and dentro(g) and not roccia(g)
			for v in S["navi"]:
				ok = ok and Hex.distanza(g, pos(v)) > 1
			for m in S["madri"]:
				for h in m["hex"]:
					ok = ok and Hex.distanza(g, Vector2i(h[0], h[1])) >= 7
		if ok:
			for g in gruppo:
				S["rocce"].append([g.x, g.y])
			messi += 1

func nuova_nave(id: String, classe: String, nome: String, ctrl: String) -> Dictionary:
	var k: Dictionary = CLASSI[classe]
	var l: String = k["lato"]
	var laser := []
	for i in k["laser"]:
		laser.append(1)
	return {"id": id, "lato": l, "classe": classe, "nome": nome, "ctrl": ctrl, "uid": "", "gioc": "", "q": 0, "r": 0, "prua": 0 if l == "L" else 3,
		"pv": k["scafo"], "fus": 0, "mot": 0, "motp": 0, "mirar": 0, "carb": CARBURANTE, "miss": k["missili"], "laser": laser,
		"turbo_via": 0, "ferite": 0, "vitale": 0, "ossigeno": -1,
		"cil": [{"colpi": 0, "disturbo": 0, "ruolo": "P"}, {"colpi": 0, "disturbo": 0, "ruolo": "G"}, {"colpi": 0, "disturbo": 0, "ruolo": "S"}],
		"ora": {}, "poi": {}, "boost": 0, "mosse": 0, "terra": "", "attesa": 0, "viva": 1, "fuori": "", "abbatt": 0}

func _madre(l: String, foglio: int) -> void:
	var b: Dictionary = Basi.DATI[l]
	var c := centro_foglio(foglio)
	S["fogli"][foglio] = l
	var m := {"id": "M" + l, "lato": l, "q": c.x, "r": c.y, "foglio": foglio, "hex": [], "torrette": [], "tubi": [], "baie": [], "rotte": [], "viva": 1}
	for t in b["rotte"]:
		m["rotte"].append([c.x + t[0], c.y + t[1], t[2]])
	for h in b["hex"]:
		m["hex"].append([c.x + h[0], c.y + h[1]])
	for t in b["torrette"]:
		m["torrette"].append({"q": c.x + t[0], "r": c.y + t[1], "dirs": t[2].duplicate(), "dir": t[2][0], "pv": 2, "prove": 0})
	for t in b["tubi"]:
		m["tubi"].append({"q": c.x + t[0], "r": c.y + t[1], "dir": t[2], "rotto": 0})
	for baia in b["baie"]:
		var hh := []
		for h in baia:
			hh.append([c.x + h[0], c.y + h[1]])
		m["baie"].append({"hex": hh, "fuochi": []})
	S["madri"].append(m)

# ------------------------------------------------------------ interrogazioni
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

## I caccia ancora in partita (in volo o a terra).
func vive(l := "") -> Array:
	return S["navi"].filter(func(n): return n["viva"] and n["fuori"] == "" and (l == "" or n["lato"] == l))

func in_volo(l := "") -> Array:
	return vive(l).filter(func(n): return n["terra"] == "")

func roccia(c: Vector2i) -> bool:
	return [c.x, c.y] in S["rocce"]

func madre_in(c: Vector2i) -> Dictionary:
	for m in S["madri"]:
		if m["viva"] and [c.x, c.y] in m["hex"]:
			return m
	return {}

## indice della baia se c è un esagono d'appontaggio di m, altrimenti -1
func baia_in(m: Dictionary, c: Vector2i) -> int:
	for i in m["baie"].size():
		if [c.x, c.y] in m["baie"][i]["hex"]:
			return i
	return -1

func tubo_in(m: Dictionary, c: Vector2i) -> int:
	for i in m["tubi"].size():
		if m["tubi"][i]["q"] == c.x and m["tubi"][i]["r"] == c.y:
			return i
	return -1

static func normale(n: Dictionary) -> int:
	return NORMALE[mini(n["mot"], 6)]

static func turbo(n: Dictionary) -> int:
	return TURBO[mini(n["mot"], 6)]

static func max_vettori(n: Dictionary) -> int:
	return VETTORI[clampi(maxi(int(n["fus"]) / 4 - 1, int(n["mot"]) - 1), 0, 2)]

## Penalità al tiro: settori Puntamento cancellati.
static func penalita(n: Dictionary) -> int:
	return mini(5, maxi(int(n["mirar"]), maxi(int(n["fus"]) / 4, int(n["mot"]))))

static func laser_sani(n: Dictionary) -> int:
	return n["laser"].count(1)

## Il Centurione che fa quel lavoro ("P" pilota, "G" artigliere); {} se nessuno.
static func cilone(n: Dictionary, ruolo: String) -> Dictionary:
	for c in n["cil"]:
		if c["ruolo"] == ruolo and c["colpi"] < 2:
			return c
	return {}

## Il pilota non comanda: il caccia vola a caso.
static func senza_pilota(n: Dictionary) -> bool:
	if n["lato"] == "L":
		return n["ora"].has("svenuto")
	var p := cilone(n, "P")
	return p.is_empty() or p["disturbo"] > 0

## Il piano non decide la rotta: la tirano i dadi.
static func alla_cieca(n: Dictionary) -> bool:
	return senza_pilota(n) or n["ora"].has("stabile")

func puo_turbo(n: Dictionary) -> bool:
	return not n["turbo_via"] and not n["ora"].has("turbo") and turbo(n) > 0 and n["carb"] >= CLASSI[n["classe"]]["turbo"] and n["terra"] == ""

## [minimo, massimo] di movimenti in questo turno
func limiti(n: Dictionary, usa_turbo: bool) -> Array:
	var mx := turbo(n) if usa_turbo else normale(n)
	var meta: int = n["ora"].get("meta", 0)
	if meta == 1:
		mx = mini(mx, maxi(1, (normale(n) + 1) / 2))
	elif meta == 2:
		mx = mini(mx, 1 if n["mosse"] >= 3 else 0)
	elif meta > 2:
		mx = 0
	var mn := mini(1, mx)
	if n["ora"].has("velocita") and meta == 0:
		mn = mini(int(n["ora"]["velocita"]), mx)
		mx = mn
	return [mn, mx]

# ------------------------------------------------------------ movimento
## Un movimento: {c, p, costo, urto} o {} se non bastano i punti.
func passo(n: Dictionary, c: Vector2i, p: int, k: String, resto: int) -> Dictionary:
	if not MOSSE.has(k) or MOSSE[k] > resto:
		return {}
	var v := Hex.vicino(c, p)
	var urto := false
	var m := madre_in(v)
	if not m.is_empty():
		var b := baia_in(m, v)
		urto = b < 0 or m["lato"] != n["lato"] or m["baie"][b]["fuochi"].size() >= 3
	return {"c": v, "p": posmod(p + GIRI[k], 6), "costo": MOSSE[k], "urto": urto}

func vietata(n: Dictionary, k: String) -> bool:
	match int(n["ora"].get("sterzo", 0)):
		1: return not k in ["S", "X"]
		2: return k != "A"
		3: return not k in ["D", "Y"]
		4: return k in ["S", "X"]
		5: return k == "A"
		6: return k in ["D", "Y"]
	return false

## Percorso di un piano: [[q,r,prua], ...] partenza compresa; vuoto se il piano non è ammesso.
## Con `parziale` non si pretende il numero minimo di movimenti (serve mentre si compone il piano).
func percorso(n: Dictionary, piano: String, usa_turbo: bool, parziale := false) -> Array:
	var c := pos(n)
	var p: int = n["prua"]
	var out := [[c.x, c.y, p]]
	if usa_turbo and not puo_turbo(n):
		return []
	var lim := limiti(n, usa_turbo)
	var resto: int = lim[1]
	var vir := 0
	for i in piano.length():
		var k := piano[i]
		if vietata(n, k):
			return []
		if k != "A":
			vir += 1
			if vir > max_vettori(n) and not n["ora"].has("sterzo"):
				return []
		if i > 0 and not madre_in(c).is_empty():
			return []   # sulla baia il movimento finisce
		var x := passo(n, c, p, k, resto)
		if x.is_empty() or x["urto"]:
			return []
		c = x["c"]
		p = x["p"]
		resto -= x["costo"]
		out.append([c.x, c.y, p])
		if not dentro(c):
			return out if i == piano.length() - 1 else []
	if not parziale and lim[1] - resto < lim[0] and madre_in(c).is_empty():
		return []
	return out

## Tutti i piani possibili, uno per ogni arrivo diverso: per il computer e per la mappa.
func piani(n: Dictionary) -> Array:
	var visti := {}
	if n["terra"] != "" or alla_cieca(n):
		return []
	var libero: bool = n["ora"].has("sterzo")
	for t in ([false, true] if puo_turbo(n) else [false]):
		var lim := limiti(n, t)
		var pila := [["", pos(n), int(n["prua"]), int(lim[1]), 0, 0]]
		while not pila.is_empty():
			var x: Array = pila.pop_back()
			var s: String = x[0]
			var fuori: bool = not dentro(x[1])
			var approdo: bool = s != "" and not madre_in(x[1]).is_empty()
			if s != "" and (lim[1] - x[3] >= lim[0] or approdo):
				var k := [x[1], x[2], t]
				if not visti.has(k) or visti[k]["rocce"] > x[5]:
					visti[k] = {"piano": s, "turbo": t, "c": x[1], "p": x[2], "rocce": x[5], "fuori": fuori, "virate": x[4]}
			if fuori or approdo:
				continue
			for k in MOSSE:
				var v: int = x[4] + (0 if k == "A" else 1)
				if vietata(n, k) or (v > max_vettori(n) and not libero):
					continue
				var y := passo(n, x[1], x[2], k, x[3])
				if not y.is_empty() and not y["urto"]:
					pila.append([s + k, y["c"], y["p"], x[3] - y["costo"], v, x[5] + (1 if roccia(y["c"]) else 0)])
	return visti.values()

## Movimento tirato a sorte (stabilizzatore rotto o pilota fuori combattimento).
func _a_caso(quante: int) -> String:
	var s := ""
	for i in quante:
		s += ["X", "S", "A", "A", "D", "Y"][d6() - 1]
	return s

## ordini: {id: {"piano": "ASDXY", "turbo": bool}}; per chi è nel tubo {"lancio": bool}
func risolvi_manovra(ordini: Dictionary) -> void:
	var ev := {"t": S["turno"], "mosse": {}, "piani": {}, "boost": {}, "urti": [], "colpi": [], "pv": {}, "note": []}
	S["storia"].append(ev)
	for n in vive():
		var o: Dictionary = ordini.get(n["id"], {})
		if n["terra"] != "":
			_a_terra(n, o, ev)
			continue
		var t: bool = bool(o.get("turbo", false)) and puo_turbo(n)
		var piano: String = str(o.get("piano", ""))
		if senza_pilota(n):
			t = d6() >= 4 and puo_turbo(n)
			piano = _a_caso(mini(d6(), limiti(n, t)[1]))
			ev["note"].append("%s vola alla cieca" % n["nome"])
		elif n["ora"].has("stabile"):
			var lim := limiti(n, t)
			piano = _a_caso(clampi(piano.length(), lim[0], lim[1]))
			ev["note"].append("%s ha lo stabilizzatore rotto" % n["nome"])
		elif percorso(n, piano, t).is_empty():
			var tutti := piani(n)
			piano = ""
			t = false
			if not tutti.is_empty():
				var dentro_campo := tutti.filter(func(x): return not x["fuori"])
				var scelto: Dictionary = (dentro_campo if not dentro_campo.is_empty() else tutti)[0]
				piano = scelto["piano"]
				t = scelto["turbo"]
		_vola(n, piano, t, ev)
	S["fase"] = "fuoco"
	if _controlla_fine():
		_chiudi_evento()

func _vola(n: Dictionary, piano: String, usa_turbo: bool, ev: Dictionary) -> void:
	var via := [[n["q"], n["r"], n["prua"]]]
	n["boost"] = 1 if usa_turbo else 0
	n["carb"] = maxi(0, n["carb"] - (int(CLASSI[n["classe"]]["turbo"]) if usa_turbo else 1))
	if usa_turbo:
		ev["boost"][n["id"]] = 1
	ev["mosse"][n["id"]] = via
	ev["piani"][n["id"]] = [piano, n["boost"]]
	var c := pos(n)
	var p: int = n["prua"]
	var fatte := 0
	var virate := 0
	var dure := 0
	for i in piano.length():
		var k := piano[i]
		var x := passo(n, c, p, k, 9)
		c = x["c"]
		p = x["p"]
		fatte += MOSSE[k]
		if k in ["S", "D"]:
			virate += 1
		elif k in ["X", "Y"]:
			dure += 1
		via.append([c.x, c.y, p])
		n["q"] = c.x
		n["r"] = c.y
		n["prua"] = p
		if not dentro(c):
			n["fuori"] = "uscito"
			ev["note"].append("%s lascia il campo" % n["nome"])
			break
		if x["urto"]:
			_schianto(n, c, ev)
			break
		if roccia(c) and dadi() < 7:
			ev["urti"].append(_danno(n, clampi(fatte, 1, 6), "roccia", (i + 1) / float(piano.length())))
			if not n["viva"]:
				break
		if not madre_in(c).is_empty():
			break
	n["mosse"] = fatte
	var m := madre_in(c)
	if n["viva"] and n["fuori"] == "" and not m.is_empty():
		_appontaggio(n, m, baia_in(m, c), virate, dure, ev)

func _schianto(n: Dictionary, c: Vector2i, ev: Dictionary) -> void:
	var m := madre_in(c)
	_perdi(n, "si schianta", ev)
	for t in m["torrette"]:
		if t["q"] == c.x and t["r"] == c.y:
			t["pv"] = 0
	var tb := tubo_in(m, c)
	if tb >= 0:
		m["tubi"][tb]["rotto"] = 1
	var b := baia_in(m, c)
	if b >= 0:
		_incendia(m, b, true, ev)

func _perdi(n: Dictionary, come: String, ev: Dictionary) -> void:
	n["viva"] = 0
	n["pv"] = 0
	ev["urti"].append({"nave": n["id"], "causa": "schianto", "danno": 24, "sez": come, "quando": 1.0, "giu": 1})

func _appontaggio(n: Dictionary, m: Dictionary, b: int, virate: int, dure: int, ev: Dictionary) -> void:
	if b < 0:
		return
	var fuochi: int = m["baie"][b]["fuochi"].size()
	var ferite: int = n["ferite"] if n["lato"] == "L" else (3 if cilone(n, "P").get("colpi", 0) > 0 else 0)
	if n["boost"] or virate + dure > 0 or ferite > 0 or fuochi > 0:
		if dadi() < n["mosse"] + virate + 2 * dure + ferite + 4 * fuochi:
			ev["note"].append("%s si schianta appontando" % n["nome"])
			if dadi() < 7:
				_incendia(m, b, false, ev)
			if dadi() < 7:
				_perdi(n, "si schianta", ev)
				return
			if n["lato"] == "L":
				n["ferite"] += 2
				if n["ferite"] >= 6:
					_perdi(n, "il pilota muore", ev)
					return
			else:
				var p := cilone(n, "P")
				if not p.is_empty():
					p["colpi"] += 1
	n["terra"] = "hangar"
	n["attesa"] = _riparazioni(n)
	n["ossigeno"] = -1
	ev["note"].append("%s è rientrato: %d turni nell'hangar" % [n["nome"], n["attesa"]])

## Turni per rimettere in sesto il caccia, più uno per portarlo al tubo di lancio.
func _riparazioni(n: Dictionary) -> int:
	var k: Dictionary = CLASSI[n["classe"]]
	var t: int = (n["fus"] + 3) / 4 + n["mot"] + (1 if n["motp"] > 0 else 0) + n["mirar"]
	t += RIPARA["vitale"] * n["vitale"] + RIPARA["arma"] * (k["laser"] - laser_sani(n))
	t += RIPARA["turbo"] * n["turbo_via"]
	for c in n["cil"]:
		t += RIPARA["cilone"] * c["colpi"]
	var rifornire: bool = n["ferite"] > 0 or n["miss"] < k["missili"] or n["carb"] < CARBURANTE
	return maxi(t, 1 if rifornire else 0) + 1

func _a_terra(n: Dictionary, o: Dictionary, ev: Dictionary) -> void:
	var m := madre_di(n["lato"])
	if m.is_empty() or not m["viva"]:
		return
	if n["terra"] == "hangar":
		n["attesa"] = maxi(0, n["attesa"] - 1)
		if n["attesa"] > 0:
			return
		for t in m["tubi"]:
			if not t["rotto"] and vive(n["lato"]).filter(func(x): return x["terra"] == "tubo" and x["q"] == t["q"] and x["r"] == t["r"]).is_empty():
				_rimetti_a_nuovo(n)
				n["terra"] = "tubo"
				n["q"] = t["q"]
				n["r"] = t["r"]
				n["prua"] = t["dir"]
				break
		return
	var t := tubo_in(m, pos(n))
	if not bool(o.get("lancio", true)) or t < 0 or m["tubi"][t]["rotto"]:
		return
	# decollo: tre movimenti diritti fuori dalla nave madre, senza spendere carburante
	var via := [[n["q"], n["r"], n["prua"]]]
	var c := pos(n)
	for i in 3:
		c = Hex.vicino(c, n["prua"])
		via.append([c.x, c.y, n["prua"]])
	n["q"] = c.x
	n["r"] = c.y
	n["terra"] = ""
	n["boost"] = 1
	n["mosse"] = 3
	ev["mosse"][n["id"]] = via
	ev["boost"][n["id"]] = 1
	ev["note"].append("%s decolla" % n["nome"])
	if not dentro(c):
		n["fuori"] = "uscito"

func _rimetti_a_nuovo(n: Dictionary) -> void:
	var nuovo := nuova_nave(n["id"], n["classe"], n["nome"], n["ctrl"])
	for k in ["pv", "fus", "mot", "motp", "mirar", "carb", "miss", "laser", "turbo_via", "ferite", "vitale", "ossigeno", "cil", "ora", "poi"]:
		n[k] = nuovo[k]

# ------------------------------------------------------------ fuoco
## Le rocce (e le navi madri) in mezzo bloccano il tiro.
func libera(a: Vector2i, b: Vector2i, salvo := "") -> bool:
	var n := Hex.distanza(a, b)
	for i in range(1, n):
		var t := i / float(n)
		var c := arrotonda(lerpf(a.x, b.x, t) + 1e-4, lerpf(a.y, b.y, t) + 2e-4)
		if c == a or c == b:
			continue
		if roccia(c):
			return false
		var m := madre_in(c)
		if not m.is_empty() and m["id"] != salvo:
			return false
	return true

## Numero da fare con 2 dadi; 99 = impossibile. `ob` è il caccia bersaglio, se c'è.
func soglia(n: Dictionary, arma: String, a: Vector2i, p: int, b: Vector2i, ob := {}, salvo := "") -> int:
	var k: Dictionary = CLASSI[n["classe"]]
	var siluro := arma == "missile"
	var d := Hex.distanza(a, b)
	if d < 1 or d > int(k["gittata_t" if siluro else "gittata"]) or not in_arco(a, p, b) or not libera(a, b, salvo):
		return 99
	if roccia(a) and roccia(b):
		return 99
	var s: int = int(k["base_t" if siluro else "base"]) + d - 1 + penalita(n) + int(n["boost"])
	s += int(ob.get("boost", 0))
	s += (1 if roccia(a) else 0) + (1 if roccia(b) else 0)
	return maxi(2, s)

static func prob(s: int) -> float:
	if s > 12:
		return 0.0
	var t := 0
	for a in range(1, 7):
		for b in range(1, 7):
			if a + b >= s:
				t += 1
	return t / 36.0

func puo_sparare(n: Dictionary) -> bool:
	if n["terra"] != "" or n["carb"] <= 0 or not n["viva"] or n["fuori"] != "":
		return false
	if n["lato"] == "L":
		return not n["ora"].has("svenuto")
	return not cilone(n, "G").is_empty()

## L'artigliere Cylon disturbato spara da solo, a caso.
static func artigliere_disturbato(n: Dictionary) -> bool:
	return n["lato"] == "C" and cilone(n, "G").get("disturbo", 0) > 0

## Parti di nave madre e ammassi di rocce hanno id con i due punti.
func _bersaglio(id: String, nome: String, n: Dictionary, c: Vector2i, l: int, m: int) -> Dictionary:
	return {"id": id, "nome": nome, "dist": Hex.distanza(pos(n), c), "laser": l, "missile": m, "q": c.x, "r": c.y}

func bersagli(n: Dictionary) -> Array:
	var out := []
	if not puo_sparare(n):
		return out
	var laser := laser_sani(n) > 0
	var siluri: bool = n["miss"] > 0 and not artigliere_disturbato(n)
	for o in in_volo():
		if o["lato"] == n["lato"]:
			continue
		var l := soglia(n, "laser", pos(n), n["prua"], pos(o), o) if laser else 99
		var m := soglia(n, "missile", pos(n), n["prua"], pos(o), o) if siluri else 99
		if l <= 12 or m <= 12:
			out.append(_bersaglio(o["id"], o["nome"], n, pos(o), l, m))
	for md in S["madri"]:
		if md["lato"] == n["lato"] or not md["viva"]:
			continue
		for i in md["torrette"].size():
			var t: Dictionary = md["torrette"][i]
			if t["pv"] <= 0:
				continue
			var c := Vector2i(t["q"], t["r"])
			var l := soglia(n, "laser", pos(n), n["prua"], c, {}, md["id"]) if laser else 99
			var m := soglia(n, "missile", pos(n), n["prua"], c, {}, md["id"]) if siluri else 99
			if l <= 12 or m <= 12:
				out.append(_bersaglio("%s:T%d" % [md["id"], i], "Torretta %d" % (i + 1), n, c, l, m))
		if not siluri:
			continue
		for i in md["tubi"].size():
			var t: Dictionary = md["tubi"][i]
			var c := Vector2i(t["q"], t["r"])
			var m := soglia(n, "missile", pos(n), n["prua"], c, {}, md["id"])
			if not t["rotto"] and m <= 12:
				out.append(_bersaglio("%s:L%d" % [md["id"], i], "Tubo di lancio %d" % (i + 1), n, c, 99, m))
		for i in md["baie"].size():
			var h: Array = md["baie"][i]["hex"][0]
			var c := Vector2i(h[0], h[1])
			var m := soglia(n, "missile", pos(n), n["prua"], c, {}, md["id"])
			if m <= 12:
				out.append(_bersaglio("%s:B%d" % [md["id"], i], "Baia %d" % (i + 1), n, c, 99, m))
	if siluri:
		for r in S["rocce"]:
			var c := Vector2i(r[0], r[1])
			if Hex.distanza(pos(n), c) <= 4:
				var m := soglia(n, "missile", pos(n), n["prua"], c)
				if m <= 12:
					out.append(_bersaglio("R:%d,%d" % [c.x, c.y], "Asteroide", n, c, 99, m))
	out.sort_custom(func(a, b): return mini(a["laser"], a["missile"]) < mini(b["laser"], b["missile"]))
	return out

## Dove sta un bersaglio con i due punti.
func parte(id: String) -> Dictionary:
	var p := id.split(":")
	if p[0] == "R":
		var c := p[1].split(",")
		return {"q": int(c[0]), "r": int(c[1])}
	for m in S["madri"]:
		if m["id"] == p[0]:
			var i := int(p[1].substr(1))
			match p[1][0]:
				"T": return m["torrette"][i]
				"L": return m["tubi"][i]
				"B": return {"q": m["baie"][i]["hex"][0][0], "r": m["baie"][i]["hex"][0][1]}
	return {}

func punto(id: String) -> Vector2i:
	return pos(parte(id)) if ":" in id else pos(nave(id))

## ordini: {id: {"tiri": [[id bersaglio, "laser"|"missile"], ...]}} nell'ordine di dichiarazione
func risolvi_fuoco(ordini: Dictionary) -> void:
	var ev: Dictionary = S["storia"][-1]
	var tiri := []
	for n in vive():
		var bs := bersagli(n)
		var voluti: Array = ordini.get(n["id"], {}).get("tiri", [])
		if artigliere_disturbato(n):
			voluti = []
			if d6() <= 3 and not bs.is_empty():
				var vicino: Dictionary = bs[0]
				for b in bs:
					if b["dist"] < vicino["dist"]:
						vicino = b
				for i in laser_sani(n):
					voluti.append([vicino["id"], "laser"])
		var laser := laser_sani(n)
		var scelti := []
		for v in voluti:
			var arma: String = str(v[1])
			for b in bs:
				if b["id"] != str(v[0]) or b[arma] > 12:
					continue
				if arma == "laser":
					if laser <= 0:
						continue
					laser -= 1
				else:
					if n["miss"] <= 0:
						continue
					n["miss"] -= 1
				if not b["id"] in scelti:
					scelti.append(b["id"])
				# fuoco diviso: +1 sul secondo bersaglio, +2 sul terzo...
				tiri.append({"da": n["id"], "a": b["id"], "arma": arma, "s": b[arma] + scelti.find(b["id"])})
	_torrette(tiri)
	# prima tutti i tiri, poi tutti i danni: il fuoco è simultaneo
	for t in tiri:
		t["dadi"] = [d6(), d6()]
		t["ok"] = 1 if t["s"] <= 12 and t["dadi"][0] + t["dadi"][1] >= t["s"] else 0
	for t in tiri:
		if t["ok"]:
			_colpo(t, ev)
		ev["colpi"].append(t)
	for m in S["madri"]:
		if m["viva"]:
			_equipaggio(m)
	_fine_turno(ev)
	_chiudi_evento()
	if not _controlla_fine():
		S["turno"] += 1
		S["fase"] = "manovra"

## Le torrette non comandate si girano a sorte e sparano al caccia più vicino nel loro arco.
func _torrette(tiri: Array) -> void:
	for m in S["madri"]:
		if not m["viva"]:
			continue
		for i in m["torrette"].size():
			var t: Dictionary = m["torrette"][i]
			if t["pv"] <= 0:
				continue
			t["dir"] = t["dirs"][rng.randi() % t["dirs"].size()]
			var c := Vector2i(t["q"], t["r"])
			var meglio := {}
			var md := 9
			for o in in_volo():
				var d := Hex.distanza(c, pos(o))
				if o["lato"] != m["lato"] and d < md and in_arco(c, t["dir"], pos(o)) and libera(c, pos(o), m["id"]):
					md = d
					meglio = o
			if not meglio.is_empty():
				for _i in int(t["pv"]):
					tiri.append({"da": "%s:T%d" % [m["id"], i], "a": meglio["id"], "arma": "laser", "s": TIRO_TORRETTA[md - 1] + int(meglio["boost"])})

func _colpo(t: Dictionary, ev: Dictionary) -> void:
	var id: String = t["a"]
	if id.begins_with("R:"):
		var c := parte(id)
		S["rocce"].erase([c["q"], c["r"]])
		t["sez"] = "asteroide distrutto"
		return
	if ":" in id:
		_colpo_madre(t, madre_di(id[1]), int(id.substr(4)), id[3], ev)
		return
	var rosso := d6()
	if t["arma"] == "missile" or ":" in str(t["da"]):   # le torrette fanno il danno dei siluri
		rosso = mini(6, rosso + 1)
	var e := _danno(nave(id), rosso, str(t["da"]), 1.0)
	t.merge(e, false)
	if e["giu"]:
		var autore := nave(str(t["da"]))
		if not autore.is_empty():
			autore["abbatt"] += 1

func _colpo_madre(t: Dictionary, m: Dictionary, i: int, tipo: String, ev: Dictionary) -> void:
	match tipo:
		"T":
			var tur: Dictionary = m["torrette"][i]
			var r := d6()
			var via := 0
			if t["arma"] == "missile":
				via = 2 if r >= 5 else 1 if r >= 2 else 0
			else:
				via = 2 if r >= 6 else 1 if r >= 4 else 0
			via = mini(via, tur["pv"])
			tur["pv"] -= via
			t["danno"] = via
			t["giu"] = 1 if via > 0 and tur["pv"] == 0 else 0
			t["sez"] = "nessun effetto" if via == 0 else "torretta distrutta" if tur["pv"] == 0 else "un laser fuori uso"
		"L":
			m["tubi"][i]["rotto"] = 1
			t["sez"] = "tubo fuori uso"
			t["giu"] = 1
		"B":
			var r := d6()
			if r == 1:
				t["sez"] = "nessun effetto"
			else:
				_incendia(m, i, r == 6, ev)
				t["sez"] = "incendio permanente" if r == 6 else "incendio"

## Fuochi di una baia: 0 = permanente, altrimenti turni che restano. Il quinto permanente è la fine.
func _incendia(m: Dictionary, i: int, permanente: bool, ev: Dictionary) -> void:
	var fuochi: Array = m["baie"][i]["fuochi"]
	if not permanente and fuochi.any(func(x): return x > 0):
		permanente = true   # il secondo incendio temporaneo nella stessa baia non si spegne più
	fuochi.append(0 if permanente else d6())
	if m["viva"] and fuochi.count(0) >= 5:
		m["viva"] = 0
		ev["madre"] = m["id"]
		for n in vive(m["lato"]):
			if n["terra"] != "":
				n["viva"] = 0
				n["pv"] = 0

## L'equipaggio della nave madre spegne gli incendi e ripara le torrette spente.
func _equipaggio(m: Dictionary) -> void:
	for b in m["baie"]:
		var fuochi: Array = b["fuochi"]
		for i in range(fuochi.size() - 1, -1, -1):
			if fuochi[i] > 0:
				fuochi[i] -= 1
				if fuochi[i] == 0:
					fuochi.remove_at(i)
		if not fuochi.is_empty() and dadi() >= [8, 9, 10, 11, 11][mini(fuochi.size(), 5) - 1]:
			if fuochi[-1] > 0:
				fuochi.pop_back()
			else:
				fuochi[-1] = d6()
	for t in m["torrette"]:
		if t["pv"] == 0:
			if dadi() >= maxi(2, 10 - int(t["prove"])):
				t["pv"] = 1
				t["prove"] = 0
			else:
				t["prove"] += 1

# ------------------------------------------------------------ danni
## `tavola` 1..6; il dado bianco sceglie la riga. Restituisce l'evento da raccontare.
func _danno(n: Dictionary, tavola: int, causa: String, quando: float, bianco := 0) -> Dictionary:
	var e := {"nave": n["id"], "causa": causa, "danno": 0, "sez": "", "quando": quando, "giu": 0}
	if not n["viva"]:
		return e
	var riga: Array = TAVOLE[tavola - 1][(bianco if bianco else d6()) - 1]
	var testo := []
	if riga[0]:
		n["fus"] = mini(24, n["fus"] + riga[0])
		e["danno"] = riga[0]
		testo.append("fusoliera %d" % riga[0])
		if n["fus"] / 4 > n["mot"]:
			n["mot"] = n["fus"] / 4
			n["motp"] = 0
	if riga[1]:
		for i in riga[1]:
			n["motp"] += 1
			if n["motp"] >= 3:
				n["mot"] += 1
				n["motp"] = 0
		testo.append("motori %d" % riga[1])
	if riga[2]:
		n["carb"] = maxi(0, n["carb"] - riga[2])
		testo.append("carburante -%d" % riga[2])
	var l: String = n["lato"]
	var poi: Dictionary = n["poi"]
	match riga[3]:
		"ferito":
			if l == "L":
				_ferisci(n, testo)
			else:
				_cilone_colpito(n, testo)
		"sterzo":
			if l == "L":
				if not poi.has("sterzo"):
					poi["sterzo"] = d6()
				testo.append("comandi inceppati")
			else:
				_cilone_disturbato(n, testo)
		"stabile":
			if l == "L":
				poi["stabile"] = 1
				testo.append("stabilizzatore")
			else:
				_cilone_disturbato(n, testo)
		"velocita":
			poi["velocita"] = n["mosse"]
			testo.append("velocità bloccata")
		"turbo":
			poi["turbo"] = 1
			poi["meta"] = int(poi.get("meta", 0)) + 1
			testo.append("turbo in avaria, mezza velocità")
		"arma":
			_arma_distrutta(n, testo)
		"mira":
			n["mirar"] = mini(5, penalita(n) + 1)
			testo.append("calcolatore di tiro")
		"vitale":
			if l == "L":
				if not n["vitale"]:
					n["vitale"] = 1
					n["ossigeno"] = 6 if S["modo"] == "duello" else 10
					testo.append("supporto vitale")
			else:
				var i: int = (d6() - 1) / 2
				for k in 3:
					if n["cil"][i]["colpi"] < 2:
						n["cil"][i]["colpi"] = 2
						testo.append("Centurione %s distrutto" % CILONI[i])
						break
					i = (i + 1) % 3
		"turbo_via":
			n["turbo_via"] = 1
			testo.append("turbo distrutto")
		"cabina":
			n["viva"] = 0
			testo.append("cabina distrutta")
		"scoppio":
			n["viva"] = 0
			testo.append("esplode")
	if n["fus"] >= 24 or n["mot"] >= 6:
		n["viva"] = 0
	if l == "L" and n["ferite"] >= 6:
		n["viva"] = 0
	if l == "C" and n["cil"].all(func(c): return c["colpi"] >= 2):
		n["viva"] = 0
	n["pv"] = 24 - n["fus"] if n["viva"] else 0
	if not n["viva"]:
		e["giu"] = 1
		e["danno"] = 24
	e["sez"] = ", ".join(testo)
	return e

func _ferisci(n: Dictionary, testo: Array) -> void:
	n["ferite"] += 1
	testo.append("pilota ferito")
	if n["ferite"] >= 3 and n["ferite"] <= 5 and dadi() < [8, 10, 12][n["ferite"] - 3]:
		n["poi"]["svenuto"] = 1
		testo.append("sviene")

func _cilone_colpito(n: Dictionary, testo: Array) -> void:
	var i: int = (d6() - 1) / 2
	for k in 3:
		if n["cil"][i]["colpi"] < 2:
			break
		i = (i + 1) % 3
	var c: Dictionary = n["cil"][i]
	c["colpi"] = mini(2, c["colpi"] + 1)
	c["disturbo"] = 2   # fermo per tutto il turno successivo
	testo.append("Centurione %s colpito" % CILONI[i])

func _cilone_disturbato(n: Dictionary, testo: Array) -> void:
	var i: int = (d6() - 1) / 2
	var c: Dictionary = n["cil"][i]
	if c["colpi"] < 2 and c["disturbo"] == 0:
		c["disturbo"] = 2
		testo.append("Centurione %s disturbato" % CILONI[i])

func _arma_distrutta(n: Dictionary, testo: Array) -> void:
	var mk: int = CLASSI[n["classe"]]["mk"]
	var r: int = (d6() - 1) / 2
	if mk == 1 or (mk == 2 and r < 2) or (mk == 3 and r == 0):
		var i := 0 if mk == 3 else r
		if n["laser"][i]:
			n["laser"][i] = 0
			testo.append("laser %s distrutto" % "ABC"[i])
	elif n["miss"] > 0:
		n["miss"] = 0 if mk == 2 else maxi(0, n["miss"] - 2)
		testo.append("siluri persi")

# ------------------------------------------------------------ fine turno
func _fine_turno(ev: Dictionary) -> void:
	for n in vive():
		# il pilota svenuto prova a riprendersi alla fine del turno passato svenuto
		if n["ora"].has("svenuto") and not n["poi"].has("svenuto") and dadi() < [8, 8, 8, 8, 10, 12][mini(n["ferite"], 5)]:
			n["poi"]["svenuto"] = 1
		for c in n["cil"]:
			c["disturbo"] = maxi(0, c["disturbo"] - 1)
		if n["lato"] == "C":
			_sostituzioni(n)
		n["ora"] = n["poi"]
		n["poi"] = {}
		if n["terra"] != "":
			n["boost"] = 0
			continue
		if n["carb"] <= 0:
			n["viva"] = 0
			n["pv"] = 0
			ev["note"].append("%s resta senza carburante" % n["nome"])
			continue
		if n["ossigeno"] > 0:
			n["ossigeno"] -= 1
			if n["ossigeno"] == 0:
				n["viva"] = 0
				n["pv"] = 0
				ev["note"].append("%s resta senza aria" % n["nome"])

## Il Centurione di riserva prende il posto di chi è distrutto o fermo.
func _sostituzioni(n: Dictionary) -> void:
	for ruolo in ["P", "G"]:
		var titolare := {}
		for c in n["cil"]:
			if c["ruolo"] == ruolo:
				titolare = c
		if titolare["colpi"] < 2 and titolare["disturbo"] == 0:
			continue
		for c in n["cil"]:
			var libero: bool = c["ruolo"] == "S" or (ruolo == "P" and c["ruolo"] == "G" and titolare["colpi"] >= 2)
			if libero and c["colpi"] < 2 and c["disturbo"] == 0:
				titolare["ruolo"] = c["ruolo"]
				c["ruolo"] = ruolo
				break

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
			perche = "nessun caccia in campo"
		elif S["modo"] == "assalto":
			var att: String = S["attaccante"]
			var altro := "C" if att == "L" else "L"
			if vive(att).is_empty():
				v = altro
				perche = "gli attaccanti sono distrutti o in fuga"
			elif vive(altro).is_empty() and vive(att).all(func(n): return n["miss"] == 0):
				v = altro
				perche = "agli attaccanti non restano siluri per la nave madre"
		elif l == 0 or c == 0:
			v = "C" if l == 0 else "L"
			perche = "i caccia avversari sono distrutti o in fuga"
	if v == "" and S["turno"] >= 60:
		v = "P"
		perche = "tempo scaduto"
	if v == "":
		return false
	S["vincitore"] = v
	S["motivo"] = perche
	S["fase"] = "fine"
	return true
