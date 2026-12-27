class_name Regole
extends RefCounted
## Le regole di Battlestar Galactica (FASA, 1979): stato puro (un dizionario che va e torna dal JSON), senza grafica.
## Sequenza del turno: 1) tutti registrano in segreto la manovra; 2) i caccia si muovono insieme (urti con gli asteroidi,
## atterraggi); 3) tutti dichiarano il fuoco; 4) il fuoco di caccia e navi base si risolve insieme; 5-8) danni,
## restrizioni per il turno dopo, tiri di abilità, incendi e riparazioni.

const FOGLIO := 21          # colonne di esagoni di un foglio stampato
const H := 17               # righe di esagoni
static var W := 21          # colonne del tavolo intero (uno, due o tre fogli)

const LATI := {"L": "Coloniali", "C": "Cylon"}
const BASI := {"L": "Battlestar Galactica", "C": "Base Stella Cylon"}
## Le tre versioni di ogni caccia: Viper e Raider sono uguali tipo per tipo.
const TIPI := {
	1: {"laser": 3, "base_l": 2, "gitt_l": 11, "siluri": 0, "base_s": 99, "gitt_s": 0, "turbo": 2, "ruolo": "caccia da duello, tre laser precisissimi"},
	2: {"laser": 2, "base_l": 3, "gitt_l": 10, "siluri": 2, "base_s": 6, "gitt_s": 7, "turbo": 3, "ruolo": "tuttofare, laser e siluri"},
	3: {"laser": 1, "base_l": 4, "gitt_l": 9, "siluri": 4, "base_s": 3, "gitt_s": 10, "turbo": 4, "ruolo": "lanciasiluri, quattro siluri precisi"},
}
const CLASSI := {
	"viper1": {"nome": "Viper Mk I", "lato": "L", "mk": 1, "scafo": 24},
	"viper2": {"nome": "Viper Mk II", "lato": "L", "mk": 2, "scafo": 24},
	"viper3": {"nome": "Viper Mk III", "lato": "L", "mk": 3, "scafo": 24},
	"raider1": {"nome": "Raider Mk I", "lato": "C", "mk": 1, "scafo": 24},
	"raider2": {"nome": "Raider Mk II", "lato": "C", "mk": 2, "scafo": 24},
	"raider3": {"nome": "Raider Mk III", "lato": "C", "mk": 3, "scafo": 24},
}
const PILOTI := ["Apollo", "Starbuck", "Boomer", "Jolly", "Greenbean", "Athena", "Sheba", "Bojay", "Giles", "Brie", "Dietra", "Rigel"]
const CYLON := ["Alfa", "Beta", "Gamma"]
const MOSSE := {"A": 1, "S": 1, "D": 1, "X": 2, "Y": 2}
const GIRO := {"A": 0, "S": -1, "D": 1, "X": -2, "Y": 2}
## Ruota dei motori: per ogni arco, movimenti con il turbo e senza.
const TURBO_ARCO := [6, 5, 4, 3, 2, 0]
const NORMALE_ARCO := [3, 3, 2, 2, 1, 1]
const VIRATE := [3, 2, 1, 1]
const MEZZA := [0, 1, 1, 2]
const SVENIMENTO := [8, 10, 12]
const TIRO_TORRETTA := [0, 4, 6, 7, 8, 9, 10, 11, 12]
const STERZO := ["", "comandi bloccati a sinistra", "comandi bloccati diritti", "comandi bloccati a destra", "niente virate a sinistra", "niente movimento diritto", "niente virate a destra"]
## Tabella dei danni: [tabella 1..6][riga 1..6] -> elenco di effetti.
## F fusoliera, E motori, C carburante; P pilota ferito / Cylon danneggiato; R restrizione di sterzo / Cylon disturbato;
## Z stabilizzatore / Cylon disturbato; V niente cambio di velocità; T turbo guasto e mezza velocità;
## W arma distrutta; K computer di puntamento; L supporto vitale / Cylon distrutto; X turbo distrutto; A abitacolo; B esplode.
const DANNI := [
	[],
	[["F", 1], ["F", 1], ["F", 1], ["E", 1], ["E", 1], ["C", 1]],
	[["F", 2, "P"], ["F", 2, "R"], ["F", 2, "Z"], ["E", 1, "V"], ["E", 1, "T"], ["C", 2]],
	[["F", 3], ["F", 3], ["F", 3], ["E", 2], ["E", 2], ["C", 4]],
	[["F", 4, "P"], ["F", 4, "R"], ["F", 4, "Z"], ["E", 2, "V"], ["E", 2, "T"], ["C", 6]],
	[["F", 5, "P"], ["F", 5, "R"], ["F", 5, "Z"], ["E", 3, "V"], ["E", 3, "T"], ["C", 8]],
	[["F", 1, "W"], ["F", 1, "K"], ["F", 1, "L"], ["E", 3, "X"], ["A"], ["B"]],
]
const TURNI_MAX := {"duello": 40, "attacco": 45, "campagna": 70}

static var DATI := {}

var S := {}
var rng := RandomNumberGenerator.new()
var _ci_S = null
var _ci_chiave := ""
var _ci_scafi := {}
var _ci_rocce := {}

# ------------------------------------------------------------------ tavolo e geometria
static func dati() -> Dictionary:
	if DATI.is_empty():
		var f := FileAccess.open("res://assets/dati/navi_madri.json", FileAccess.READ)
		DATI = JSON.parse_string(f.get_as_text())
	return DATI

## Da chiamare quando arriva uno stato (nuova partita, salvataggio, rete).
static func usa(stato: Dictionary) -> void:
	W = int(stato.get("W", FOGLIO))

static func dentro(c: Vector2i) -> bool:
	if c.y < 0 or c.y >= H:
		return false
	var col := c.x + (c.y - (c.y & 1)) / 2
	return col >= 0 and col < W

static func colonna(c: Vector2i) -> int:
	return c.x + (c.y - (c.y & 1)) / 2

static func da_colonna(col: int, riga: int) -> Vector2i:
	return Vector2i(col - (riga - (riga & 1)) / 2, riga)

## Spostamento in q delle coordinate stampate di un foglio (le etichette lette sulle scansioni).
static func scarto_foglio(k: int) -> int:
	return FOGLIO * k - 2

static func foglio_di(c: Vector2i) -> int:
	return clampi(colonna(c) / FOGLIO, 0, 2)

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
	return Vector2i(int(n["q"]), int(n["r"]))

static func gira(d: int, k: int) -> int:
	return posmod(d + k, 6)

## Arco di tiro: tre file di esagoni dritte davanti al muso (quella centrale e le due accanto).
static func in_arco(a: Vector2i, d: int, b: Vector2i) -> bool:
	var v := b - a
	var f: Vector2i = Hex.DIR[posmod(d, 6)]
	for lato in [0, 1, -1]:
		var p: Vector2i = Vector2i.ZERO if lato == 0 else Hex.DIR[posmod(d + lato, 6)]
		var w := v - p
		# w deve essere k * f con k >= (1 se centrale, 0 se laterale)
		var k := -1
		if f.x != 0:
			if w.x % f.x == 0:
				k = w.x / f.x
				if w.y != k * f.y:
					k = -1
		elif f.y != 0 and w.y % f.y == 0:
			k = w.y / f.y
			if w.x != 0:
				k = -1
		if k >= (1 if lato == 0 else 0):
			return true
	return false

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

static func linea_esagoni(a: Vector2i, b: Vector2i, spinta: float) -> Array:
	var out := []
	var n := Hex.distanza(a, b)
	for i in range(1, n):
		var t := i / float(n)
		out.append(arrotonda(lerpf(a.x, b.x, t) + spinta, lerpf(a.y, b.y, t) + spinta * 0.5))
	return out

static func prob(s: int) -> float:
	if s > 12:
		return 0.0
	var t := 0
	for a in range(1, 7):
		for b in range(1, 7):
			if a + b >= s:
				t += 1
	return t / 36.0

func d6() -> int:
	return rng.randi_range(1, 6)

func dadi() -> int:
	return d6() + d6()

# ------------------------------------------------------------------ nuova partita
## cfg: modo (duello, attacco, campagna), bersaglio (per l'attacco: L Galactica attaccata, C Base Stella attaccata),
## navi [{lato, classe, ctrl}], asteroidi, avanzate, esperti, seme.
func nuova(cfg: Dictionary) -> void:
	rng.seed = int(cfg.get("seme", randi()))
	var modo: String = cfg.get("modo", "duello")
	var fogli := ["vuoto"]
	var bers: String = cfg.get("bersaglio", "C")
	if modo == "attacco":
		fogli = ["galactica", "vuoto"] if bers == "L" else ["vuoto", "cylon"]
	elif modo == "campagna":
		fogli = ["galactica", "vuoto", "cylon"]
	S = {"modo": modo, "bersaglio": bers, "fogli": fogli, "W": FOGLIO * fogli.size(), "turno": 1, "fase": "manovra",
		"avanzate": 1 if cfg.get("avanzate", modo == "campagna") else 0, "navi": [], "madri": [], "rocce": [], "grandi": [],
		"storia": [], "vincitore": "", "motivo": ""}
	usa(S)
	for k in fogli.size():
		if fogli[k] != "vuoto":
			_madre(fogli[k], k)
	var cont := {"L": 0, "C": 0}
	var tot := {"L": 0, "C": 0}
	for n in cfg["navi"]:
		tot[n["lato"]] += 1
	var nomi_c := 0
	for n in cfg["navi"]:
		var l: String = n["lato"]
		var i: int = cont[l]
		cont[l] += 1
		var classe: String = n["classe"]
		var mk: int = CLASSI[classe]["mk"]
		var T: Dictionary = TIPI[mk]
		var x := {"id": l + str(i), "lato": l, "classe": classe, "mk": mk, "ctrl": n.get("ctrl", "ia"), "uid": "", "gioc": "",
			"nome": PILOTI[i % PILOTI.size()] if l == "L" else "Raider %d" % (i + 1),
			"q": 0, "r": 0, "prua": 0, "viva": 1, "dove": "volo", "pronto": 0,
			"fus": [4, 4, 4, 4, 4, 4], "mot": [3, 3, 3, 3, 3, 3], "mira": [0, 0, 0, 0, 0, 0], "rotta": [0, 0, 0],
			"carb": 30, "laser": [], "siluri": [], "turbo": "ok",
			"pil": 0, "gun": 0, "ferite": 0, "svenuto": 0, "sv_eta": 0, "aria": -1,
			"cyl": [], "ruoli": [0, 1, 2], "cond": [], "mosse_fatte": 3, "turbo_usato": 0,
			"abbatt": 0, "perche": ""}
		for j in T["laser"]:
			x["laser"].append(1)
		for j in T["siluri"]:
			x["siluri"].append(1)
		if l == "L":
			if cfg.get("esperti", false):
				x["pil"] = _esperienza()
				x["gun"] = _esperienza()
		else:
			for j in 3:
				x["cyl"].append({"eff": _esperienza() if cfg.get("esperti", false) else 0, "ferite": 0, "dis": 0, "eta": 0})
			nomi_c += 1
		S["navi"].append(x)
	_schiera(tot)
	_asteroidi(int(cfg.get("asteroidi", 0)))

func _esperienza() -> int:
	return [0, 0, 1, 1, 2, 2, 3][d6()]

func _madre(tipo: String, k: int) -> void:
	var D: Dictionary = dati()[tipo]
	var dq := scarto_foglio(k)
	var l := "L" if tipo == "galactica" else "C"
	var m := {"id": "M" + l, "lato": l, "tipo": tipo, "foglio": k, "hex": [], "torrette": [], "tubi": [], "baie": [],
		"centro": [int(D["centro"][0]) + dq, int(D["centro"][1])], "viva": 1}
	for h in D["scafo"]:
		m["hex"].append([int(h[0]) + dq, int(h[1])])
	for t in D["torrette"]:
		var c := Vector2i(int(t[0]) + dq, int(t[1]))
		m["torrette"].append({"q": c.x, "r": c.y, "laser": 2, "dirs": [], "dir": 0, "rip": 0, "sparato": 0})
	for t in D["tubi"]:
		m["tubi"].append({"q": int(t[0]) + dq, "r": int(t[1]), "dir": int(t[2]), "fuoco": 0, "spegne": 0})
	for b in D["baie"]:
		var hh := []
		for h in b:
			hh.append([int(h[0]) + dq, int(h[1])])
		m["baie"].append({"hex": hh, "temp": 0, "spegne": 0, "perm": 0})
	S["madri"].append(m)
	# direzioni utili delle torrette: quelle che guardano verso lo spazio aperto
	for t in m["torrette"]:
		var c := pos(t)
		for d in 6:
			var v := Hex.vicino(c, d)
			if not [v.x, v.y] in m["hex"] and not [Hex.vicino(v, d).x, Hex.vicino(v, d).y] in m["hex"]:
				t["dirs"].append(d)
		if t["dirs"].is_empty():
			t["dirs"].append(0)
		t["dir"] = t["dirs"][0]

func _schiera(tot: Dictionary) -> void:
	var cont := {"L": 0, "C": 0}
	for n in S["navi"]:
		var l: String = n["lato"]
		var i: int = cont[l]
		cont[l] += 1
		var m := madre_di(l)
		var parte_da_base: bool = not m.is_empty() and (S["modo"] == "campagna" or S["bersaglio"] == l)
		if parte_da_base:
			if i < m["tubi"].size():
				var t: Dictionary = m["tubi"][i]
				n["dove"] = "tubo"
				n["q"] = t["q"]
				n["r"] = t["r"]
				n["prua"] = t["dir"]
			else:
				n["dove"] = "hangar"
				n["pronto"] = 2 + (i - m["tubi"].size()) / maxi(1, m["tubi"].size())
				n["q"] = m["centro"][0]
				n["r"] = m["centro"][1]
			continue
		# spazio aperto: nel duello ai due capi del foglio, uno di fronte all'altro;
		# nell'attacco gli attaccanti partono dal bordo lontano del foglio vuoto
		var col := 3 if l == "L" else W - 4
		if S["modo"] == "attacco":
			col = 0 if l == "L" else W - 1
		var riga := int(round((i + 1) * H / float(tot[l] + 1))) - (1 if l == "C" else 0)
		riga = clampi(riga, 1, H - 2)
		var c := da_colonna(col, riga)
		n["q"] = c.x
		n["r"] = c.y
		n["prua"] = 0 if l == "L" else 3

func _asteroidi(quanti: int) -> void:
	var k: int = S["fogli"].find("vuoto")
	if quanti <= 0 or k < 0:
		return
	var c0: int = FOGLIO * k
	var prove := 0
	var messi := 0
	while messi < quanti and prove < 2000:
		prove += 1
		var grande := messi < 2 and quanti >= 3
		var c := da_colonna(rng.randi_range(c0 + 1, c0 + FOGLIO - 2), rng.randi_range(1, H - 2))
		var hh := [c]
		if grande:
			for d in 6:
				hh.append(Hex.vicino(c, d))
		var ok := true
		for h in hh:
			ok = ok and dentro(h) and foglio_di(h) == k and not roccia(h)
			for v in S["navi"]:
				ok = ok and Hex.distanza(h, pos(v)) > 1
			for m in S["madri"]:
				for x in m["hex"]:
					ok = ok and Hex.distanza(h, Vector2i(x[0], x[1])) >= 7
		if not ok:
			continue
		for h in hh:
			S["rocce"].append([h.x, h.y, S["grandi"].size() if grande else -1])
		if grande:
			S["grandi"].append([c.x, c.y])
		messi += 1

# ------------------------------------------------------------------ lettura dello stato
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

func in_volo(l := "") -> Array:
	return S["navi"].filter(func(n): return n["viva"] and n["dove"] == "volo" and (l == "" or n["lato"] == l))

## Indici veloci di scafi e asteroidi, rifatti quando cambia lo stato.
func _indici() -> void:
	var k := str(S["rocce"].size())
	for m in S["madri"]:
		k += str(m["viva"])
	if is_same(_ci_S, S) and k == _ci_chiave:
		return
	_ci_S = S
	_ci_chiave = k
	_ci_scafi = {}
	_ci_rocce = {}
	for m in S["madri"]:
		if m["viva"]:
			for h in m["hex"]:
				_ci_scafi[Vector2i(h[0], h[1])] = m
	for x in S["rocce"]:
		_ci_rocce[Vector2i(x[0], x[1])] = true

func roccia(c: Vector2i) -> bool:
	_indici()
	return _ci_rocce.has(c)

func madre_in(c: Vector2i) -> Dictionary:
	_indici()
	return _ci_scafi.get(c, {})

## Indice della baia (sui tre esagoni d'atterraggio) di questa nave base in c, o -1.
static func baia_in(m: Dictionary, c: Vector2i) -> int:
	for i in m["baie"].size():
		var b: Dictionary = m["baie"][i]
		for j in 3:
			if b["hex"][j][0] == c.x and b["hex"][j][1] == c.y:
				return i
	return -1

## Esagoni in fiamme di una baia: i primi del percorso verso il centro.
static func fuochi(b: Dictionary) -> int:
	return int(b["temp"]) + int(b["perm"])

static func fuoco_in(b: Dictionary, c: Vector2i) -> bool:
	for j in mini(fuochi(b), 5):
		if b["hex"][j][0] == c.x and b["hex"][j][1] == c.y:
			return true
	return false

func parte(id: String) -> Dictionary:
	var p := id.split(":")
	for m in S["madri"]:
		if m["id"] == p[0]:
			var i := int(p[1].substr(1))
			match p[1][0]:
				"T": return m["torrette"][i]
				"U": return m["tubi"][i]
				"B": return {"q": m["baie"][i]["hex"][0][0], "r": m["baie"][i]["hex"][0][1], "baia": m["baie"][i]}
	return {}

func pos_di(id: String) -> Vector2i:
	if id.begins_with("A:"):
		var p := id.split(":")
		return Vector2i(int(p[1]), int(p[2]))
	if ":" in id:
		return pos(parte(id))
	return pos(nave(id))

# ------------------------------------------------------------------ la scheda di gioco
static func arco_motori(n: Dictionary) -> int:
	for i in 6:
		if n["mot"][i] > 0:
			return i
	return 6

static func normale(n: Dictionary) -> int:
	var i := arco_motori(n)
	return 0 if i >= 6 else NORMALE_ARCO[i]

static func turbo_max(n: Dictionary) -> int:
	var i := arco_motori(n)
	return 0 if i >= 6 else TURBO_ARCO[i]

static func virate(n: Dictionary) -> int:
	var c := 0
	for x in n["rotta"]:
		c += x
	return VIRATE[mini(c, 3)]

static func penalita_mira(n: Dictionary) -> int:
	var c := 0
	for x in n["mira"]:
		c += x
	return c

static func fusoliera(n: Dictionary) -> int:
	var c := 0
	for x in n["fus"]:
		c += x
	return c

static func cond(n: Dictionary, k: String) -> Dictionary:
	for c in n["cond"]:
		if c["k"] == k:
			return c
	return {}

static func cylon_ok(c: Dictionary) -> bool:
	return c["ferite"] < 2 and not c["dis"]

## Chi pilota e chi spara su un Raider (indici dei tre Cylon), o -1 se nessuno è in grado.
static func pilota_cylon(n: Dictionary) -> Dictionary:
	return n["cyl"][n["ruoli"][0]]

static func mitragliere_cylon(n: Dictionary) -> Dictionary:
	return n["cyl"][n["ruoli"][1]]

static func abilita(n: Dictionary) -> int:
	return n["pil"] if n["lato"] == "L" else pilota_cylon(n)["eff"]

static func mira_abilita(n: Dictionary) -> int:
	return n["gun"] if n["lato"] == "L" else mitragliere_cylon(n)["eff"]

static func bersaglio_abilita(n: Dictionary) -> int:
	return 7 - abilita(n)

## Movimento a caso del prossimo turno: stabilizzatore, pilota svenuto, pilota Cylon fuori uso.
static func a_caso(n: Dictionary) -> String:
	if n["lato"] == "L":
		if n["svenuto"]:
			return "svenuto"
		if not cond(n, "stab").is_empty():
			return "stab"
		return ""
	if not cylon_ok(pilota_cylon(n)):
		return "pilota"
	return ""

static func turbo_possibile(n: Dictionary) -> bool:
	return n["turbo"] == "ok" and cond(n, "turbo").is_empty() and turbo_max(n) > 0 and n["carb"] >= TIPI[n["mk"]]["turbo"] and cond(n, "mezza").is_empty()

## Movimenti massimi del prossimo turno.
static func massimo(n: Dictionary, turbo: bool) -> int:
	if n["dove"] == "tubo":
		return turbo_max(n)
	var m := turbo_max(n) if turbo else normale(n)
	var h := cond(n, "mezza")
	if not h.is_empty():
		var nn := normale(n)
		if int(h["v"]) == 1:
			m = MEZZA[nn]
		elif int(h["v"]) == 2:
			m = 1 if nn >= 3 else 0
		else:
			m = 0
	return m

# ------------------------------------------------------------------ manovra
## Un passo: [esagono, prua] dopo la mossa k.
static func passo(c: Vector2i, p: int, k: String) -> Array:
	var v := Hex.vicino(c, p)
	return [v, posmod(p + GIRO[k], 6)]

## Lettere permesse dalla restrizione di sterzo.
static func lettere(n: Dictionary) -> Array:
	var s := cond(n, "sterzo")
	if s.is_empty() or n["lato"] != "L":
		return ["A", "S", "D", "X", "Y"]
	match int(s["v"]):
		1: return ["S", "X"]
		2: return ["A"]
		3: return ["D", "Y"]
		4: return ["A", "D", "Y"]
		5: return ["S", "D", "X", "Y"]
		6: return ["A", "S", "X"]
	return ["A", "S", "D", "X", "Y"]

## Percorso di un piano: [[q,r,prua], ...] partenza compresa, con "fuori" se esce dal tavolo; vuoto se non è valido.
## Un piano vuoto vuol dire «resta fermo» ed è valido solo per chi è su un tubo di lancio o non può muoversi.
func percorso(n: Dictionary, piano: String, turbo: bool) -> Array:
	return _percorso(n, piano, turbo)[0]

## Come percorso, più il motivo dello scarto: "taglia" se nessun piano che comincia così può andare bene.
func _percorso(n: Dictionary, piano: String, turbo: bool) -> Array:
	var c := pos(n)
	var p: int = n["prua"]
	var out := [[c.x, c.y, p]]
	if n["dove"] == "tubo":
		if piano == "":
			return [out, ""]
		if n["pronto"] > 0 or not _tubo_libero(n):
			return [[], "taglia"]
		if not "AAA".begins_with(piano.left(3)):
			return [[], "taglia"]
		turbo = true
	elif n["dove"] != "volo":
		return [[], "taglia"]
	if turbo and n["dove"] == "volo" and not turbo_possibile(n):
		return [[], "taglia"]
	var mx := massimo(n, turbo)
	if piano == "":
		return [out, ""] if mx == 0 else [[], ""]
	var caso := a_caso(n)
	if caso != "":
		# con lo stabilizzatore si sceglie solo quante mosse; svenuti e Cylon fuori uso tirano anche il numero
		return [out, ""] if piano.length() <= mx and piano.length() >= 1 else [[], "taglia"]
	var costo := 0
	var vir := 0
	var ok_l := lettere(n)
	var libero_v := not cond(n, "sterzo").is_empty()
	var dentro_baia := -1
	var m_mia := madre_di(n["lato"])
	for i in piano.length():
		var k := piano[i]
		if not MOSSE.has(k):
			return [[], "taglia"]
		var forzata: bool = n["dove"] == "tubo" and i < 3
		if not forzata and not k in ok_l:
			return [[], "taglia"]
		costo += MOSSE[k]
		if k != "A":
			vir += 1
		if costo > mx or (not libero_v and vir > virate(n)):
			return [[], "taglia"]
		var x := passo(c, p, k)
		c = x[0]
		p = x[1]
		if not dentro(c):
			out.append([c.x, c.y, p, "fuori"])
			return [out, ""] if i == piano.length() - 1 else [[], "taglia"]
		var md := madre_in(c)
		var b := -1
		if not md.is_empty() and not m_mia.is_empty() and md["id"] == m_mia["id"]:
			b = baia_in(md, c)
		if forzata:
			pass
		elif not md.is_empty() and b >= 0 and (dentro_baia < 0 or b == dentro_baia):
			dentro_baia = b
		elif not md.is_empty() or dentro_baia >= 0:
			# contro lo scafo (o fuori dalla baia attraverso lo scafo): schianto
			if md.is_empty():
				return [[], "taglia"]
			out.append([c.x, c.y, p, "schianto"])
			return [out, ""] if i == piano.length() - 1 else [[], "taglia"]
		out.append([c.x, c.y, p])
	if n["dove"] == "tubo" and piano.length() < 3:
		return [[], ""]
	if dentro_baia >= 0 and fuoco_in(m_mia["baie"][dentro_baia], c):
		return [[], ""]   # non si atterra in un esagono in fiamme
	var vel := cond(n, "vel")
	if not vel.is_empty() and n["dove"] == "volo":
		var voluti := clampi(int(vel["v"]), 1, maxi(1, massimo(n, turbo)))
		if costo > voluti:
			return [[], "taglia"]
		if costo != voluti:
			return [[], ""]
		if vel["t"] and turbo_possibile(n) and not turbo:
			return [[], "taglia"]
	return [out, ""]

func _tubo_libero(n: Dictionary) -> bool:
	var m := madre_di(n["lato"])
	if m.is_empty():
		return false
	for t in m["tubi"]:
		if t["q"] == n["q"] and t["r"] == n["r"]:
			return t["fuoco"] == 0
	return false

## Tutti i piani possibili, uno per ogni arrivo diverso (esagono, prua, turbo): per l'IA e per gli esagoni accesi.
var _cache_piani := {}
var _cache_chiave := ""
func piani(n: Dictionary) -> Array:
	var chiave := "%d%s%d" % [S["turno"], S["fase"], S["storia"].size()]
	if chiave != _cache_chiave or not is_same(_ci_S, S):
		_cache_piani = {}
		_cache_chiave = chiave
		_indici()
	var k := "%s|%d|%d|%d" % [n["id"], n["q"], n["r"], n["prua"]]
	if not _cache_piani.has(k):
		_cache_piani[k] = _piani(n)
	return _cache_piani[k]

func _piani(n: Dictionary) -> Array:
	var out := []
	if not n["viva"]:
		return out
	if n["dove"] == "tubo":
		out.append({"piano": "", "turbo": false, "c": pos(n), "p": n["prua"], "rocce": 0, "fuori": false})
		if n["pronto"] > 0 or not _tubo_libero(n):
			return out
	elif n["dove"] != "volo":
		return out
	var caso := a_caso(n)
	if caso != "":
		var mx := massimo(n, false)
		for i in range(1, maxi(1, mx) + 1):
			out.append({"piano": "A".repeat(i), "turbo": false, "c": pos(n), "p": n["prua"], "rocce": 0, "fuori": false, "caso": caso})
		return out
	var visti := {}
	var opzioni := [true] if n["dove"] == "tubo" else ([false, true] if turbo_possibile(n) else [false])
	for t in opzioni:
		var mx := massimo(n, t)
		if mx == 0:
			if out.is_empty():
				out.append({"piano": "", "turbo": false, "c": pos(n), "p": n["prua"], "rocce": 0, "fuori": false})
			continue
		var pila := ["AAA" if n["dove"] == "tubo" else ""]
		while not pila.is_empty():
			var s: String = pila.pop_back()
			if s != "":
				var pr := _percorso(n, s, t)
				var via: Array = pr[0]
				if via.is_empty():
					if pr[1] == "taglia":
						continue
					var cc := 0
					for k in s:
						cc += MOSSE[k]
					for k in ["A", "S", "D", "X", "Y"]:
						if cc + MOSSE[k] <= mx:
							pila.append(s + k)
					continue
				var fine: Array = via[-1]
				var fuori: bool = fine.size() > 3 and fine[3] == "fuori"
				var schianto: bool = fine.size() > 3 and fine[3] == "schianto"
				var rocce := 0
				for i in range(1, via.size()):
					if roccia(Vector2i(via[i][0], via[i][1])):
						rocce += 1
				var key := [fine[0], fine[1], fine[2], t, fuori]
				if not visti.has(key) or visti[key]["rocce"] > rocce or (visti[key]["rocce"] == rocce and visti[key]["piano"].length() > s.length()):
					var d := {"piano": s, "turbo": t, "c": Vector2i(fine[0], fine[1]), "p": fine[2], "rocce": rocce, "fuori": fuori, "schianto": schianto}
					if visti.has(key):
						out.erase(visti[key])
					visti[key] = d
					out.append(d)
				if fuori or schianto:
					continue
			var costo := 0
			for k in s:
				costo += MOSSE[k]
			for k in ["A", "S", "D", "X", "Y"]:
				if costo + MOSSE[k] <= mx:
					pila.append(s + k)
	return out

func _movimento_a_caso(n: Dictionary, quante: int, turbo: bool) -> Array:
	var c := pos(n)
	var p: int = n["prua"]
	var out := [[c.x, c.y, p]]
	for i in quante:
		var v := Hex.vicino(c, p)
		var d := d6()
		var g: int = [0, -2, -1, 0, 0, 1, 2][d]
		c = v
		p = posmod(p + g, 6)
		if not dentro(c):
			out.append([c.x, c.y, p, "fuori"])
			return out
		out.append([c.x, c.y, p])
		if not madre_in(c).is_empty():
			return out   # schianto contro la nave base (o atterraggio fortunato nella baia)
	return out

## Risolve la manovra di tutti: ordini {id: {"piano": "...", "turbo": bool}}.
func risolvi_manovra(ordini: Dictionary) -> void:
	var ev := {"t": S["turno"], "mosse": {}, "boost": {}, "urti": [], "colpi": [], "pv": {}, "testi": [], "decolli": []}
	_orienta_torrette()
	for n in vive():
		if n["dove"] == "tubo":
			var o: Dictionary = ordini.get(n["id"], {})
			var via := percorso(n, str(o.get("piano", "")), true)
			if via.size() < 2:
				ev["mosse"][n["id"]] = [[n["q"], n["r"], n["prua"]]]
				continue
			n["dove"] = "volo"
			ev["decolli"].append(n["id"])
			ev["boost"][n["id"]] = 1
			_muovi(n, via, ev, true, false)
			continue
		if n["dove"] != "volo":
			continue
		var o: Dictionary = ordini.get(n["id"], {})
		var piano: String = str(o.get("piano", "A"))
		var t: bool = bool(o.get("turbo", false))
		var caso := a_caso(n)
		var via: Array
		if caso != "":
			var quante := piano.length()
			if caso != "stab":
				t = d6() >= 4 and turbo_possibile(n)
				quante = massimo(n, t)
				ev["testi"].append("%s vola alla cieca" % n["nome"])
			quante = clampi(quante, 0 if massimo(n, t) == 0 else 1, massimo(n, t))
			if quante > normale(n):
				t = turbo_possibile(n)
				quante = mini(quante, massimo(n, t))
			via = _movimento_a_caso(n, quante, t)
		else:
			via = percorso(n, piano, t)
			if via.is_empty():
				var tutti := piani(n)
				if tutti.is_empty():
					via = [[n["q"], n["r"], n["prua"]]]
				else:
					var scelto: Dictionary = tutti[0]
					for x in tutti:
						if not x["fuori"] and not x.get("schianto", false):
							scelto = x
							break
					piano = scelto["piano"]
					t = scelto["turbo"]
					via = percorso(n, piano, t)
					if via.is_empty():
						via = [[n["q"], n["r"], n["prua"]]]
		# carburante: 1 col motore normale, 2-4 col turbo, qualunque numero di mosse
		var spesa: int = TIPI[n["mk"]]["turbo"] if t else 1
		n["carb"] = maxi(0, n["carb"] - spesa)
		n["turbo_usato"] = 1 if t else 0
		n["mosse_fatte"] = via.size() - 1
		if t:
			ev["boost"][n["id"]] = 1
		_muovi(n, via, ev, false, caso != "")
	S["storia"].append(ev)
	S["fase"] = "fuoco"
	_controlla_fine(false)
	_chiudi_evento()

func _muovi(n: Dictionary, via: Array, ev: Dictionary, decollo: bool, caso: bool) -> void:
	ev["mosse"][n["id"]] = via
	var passati_fuoco := 0
	var vir := [0, 0]
	var mio := madre_di(n["lato"])
	for i in range(1, via.size()):
		var c := Vector2i(via[i][0], via[i][1])
		var k := ""
		var g := posmod(int(via[i][2]) - int(via[i - 1][2]) + 3, 6) - 3
		if absi(g) == 1:
			vir[0] += 1
		elif absi(g) == 2:
			vir[1] += 1
		n["q"] = c.x
		n["r"] = c.y
		n["prua"] = via[i][2]
		var quando := i / float(via.size() - 1)
		if via[i].size() > 3 and via[i][3] == "fuori":
			n["dove"] = "uscito"
			n["viva"] = 0
			n["perche"] = "uscito dal tavolo"
			ev["testi"].append("%s esce dal tavolo" % n["nome"])
			return
		if decollo and i <= 3:
			continue
		var md := madre_in(c)
		if not md.is_empty():
			var b := baia_in(md, c)
			if not mio.is_empty() and md["id"] == mio["id"] and b >= 0:
				if fuoco_in(md["baie"][b], c):
					passati_fuoco += 1
				if i == via.size() - 1:
					_atterra(n, md, b, i, vir, passati_fuoco, ev)
				continue
			_schianto(n, md, c, caso, quando, ev)
			return
		if roccia(c):
			var serve := bersaglio_abilita(n)
			var tiro := dadi()
			if tiro < serve:
				var tav := clampi(via.size() - 1, 1, 6)
				var e := _danno(n, tav, d6(), "asteroide", {})
				e["quando"] = quando
				e["pv"] = fusoliera(n) if n["viva"] else 0
				ev["urti"].append(e)
				if not n["viva"]:
					return

func _atterra(n: Dictionary, m: Dictionary, b: int, mosse: int, vir: Array, fuochi_passati: int, ev: Dictionary) -> void:
	var serve := 0
	var difficile: bool = n["turbo_usato"] or vir[0] + vir[1] > 0 or fuochi_passati > 0
	if n["lato"] == "L":
		difficile = difficile or n["ferite"] > 0
	else:
		difficile = difficile or pilota_cylon(n)["ferite"] > 0
	var testo := "%s atterra" % n["nome"]
	if difficile:
		serve = mosse - abilita(n) + vir[0] + vir[1] * 2 + fuochi_passati * 4
		serve += n["ferite"] if n["lato"] == "L" else (3 if pilota_cylon(n)["ferite"] > 0 else 0)
		var tiro := dadi()
		if tiro < serve:
			testo = "%s si schianta in atterraggio" % n["nome"]
			var bs := bersaglio_abilita(n)
			if n["lato"] == "L":
				if dadi() >= bs:
					n["ferite"] = mini(6, n["ferite"] + 2)
				else:
					n["ferite"] = 6
			else:
				for c in n["cyl"]:
					if c["ferite"] < 2:
						c["ferite"] = c["ferite"] + 1 if dadi() >= bs else 2
			var baia: Dictionary = m["baie"][b]
			if fuochi(baia) > 0 or dadi() < bs:
				_fuoco_baia(baia, 2, ev)
			if (n["lato"] == "L" and n["ferite"] >= 6) or (n["lato"] == "C" and n["cyl"].all(func(c): return c["ferite"] >= 2)):
				_perdi(n, "morto nell'atterraggio")
				ev["testi"].append(testo)
				ev["urti"].append({"nave": n["id"], "causa": "atterraggio", "quando": 1.0, "giu": 1, "testo": testo})
				return
	ev["testi"].append(testo)
	n["dove"] = "hangar"
	n["pronto"] = maxi(1, _lavori(n)) + 1
	n["q"] = m["centro"][0]
	n["r"] = m["centro"][1]
	n["cond"] = []
	n["svenuto"] = 0

## Turni di cantiere per rimettere in sesto un caccia atterrato (tabella dei tempi di riparazione).
func _lavori(n: Dictionary) -> int:
	var t := 0
	for i in 6:
		if n["fus"][i] < 4:
			t += 1
		if n["mot"][i] < 3:
			t += 1
		t += n["mira"][i]
	for x in n["rotta"]:
		t += x
	if n["aria"] >= 0:
		t += 1
	if n["turbo"] != "ok":
		t += 3
	for x in n["laser"]:
		if not x:
			t += 3
	if n["lato"] == "C":
		for c in n["cyl"]:
			if c["ferite"] == 1:
				t += 3
			elif c["ferite"] >= 2:
				t += 1
	elif n["ferite"] > 0:
		t += 1
	return t

func _ripara(n: Dictionary) -> void:
	n["fus"] = [4, 4, 4, 4, 4, 4]
	n["mot"] = [3, 3, 3, 3, 3, 3]
	n["mira"] = [0, 0, 0, 0, 0, 0]
	n["rotta"] = [0, 0, 0]
	n["carb"] = 30
	n["turbo"] = "ok"
	n["aria"] = -1
	n["ferite"] = 0
	n["svenuto"] = 0
	for i in n["laser"].size():
		n["laser"][i] = 1
	for i in n["siluri"].size():
		n["siluri"][i] = 1
	for c in n["cyl"]:
		if c["ferite"] >= 2:
			c["eff"] = 0
		c["ferite"] = 0
		c["dis"] = 0
	n["cond"] = []

func _schianto(n: Dictionary, m: Dictionary, c: Vector2i, caso: bool, quando: float, ev: Dictionary) -> void:
	var e := {"nave": n["id"], "causa": "schianto", "quando": quando, "giu": 1, "testo": "%s si schianta contro la %s" % [n["nome"], BASI[m["lato"]]]}
	_perdi(n, "schiantato")
	# contro torrette, tubi e baie il colpo è automatico; chi si sacrifica di proposito picchia più forte
	var piu := 0 if caso else 1
	for i in m["torrette"].size():
		var t: Dictionary = m["torrette"][i]
		if t["q"] == c.x and t["r"] == c.y:
			_colpo_torretta(t, mini(6, d6() + piu), true)
	for i in m["tubi"].size():
		var t: Dictionary = m["tubi"][i]
		if t["q"] == c.x and t["r"] == c.y:
			_colpo_tubo(t, mini(6, d6() + piu))
	var b := baia_in(m, c)
	if b >= 0:
		_colpo_baia(m["baie"][b], mini(6, d6() + piu), ev)
	ev["urti"].append(e)
	ev["testi"].append(e["testo"])

func _perdi(n: Dictionary, perche: String) -> void:
	n["viva"] = 0
	n["dove"] = "perso"
	n["perche"] = perche

## Le torrette di una nave base senza giocatore puntano a caso fra le direzioni utili (un dado), prima del movimento.
func _orienta_torrette() -> void:
	for m in S["madri"]:
		for t in m["torrette"]:
			var dd: Array = t["dirs"]
			if dd.size() == 1:
				t["dir"] = dd[0]
			elif dd.size() == 2:
				t["dir"] = dd[0] if d6() <= 3 else dd[1]
			else:
				var x := d6()
				t["dir"] = dd[0] if x <= 2 else dd[1] if x <= 4 else dd[2]
			if dd.size() > 3 and d6() >= 5:
				t["dir"] = dd[rng.randi() % dd.size()]

# ------------------------------------------------------------------ fuoco
## La linea di tiro è sbarrata dagli asteroidi solo se ci passa proprio in mezzo, e dalle navi base.
func libera(a: Vector2i, b: Vector2i, salvo := "") -> bool:
	var bloccata := [false, false]
	var spinte := [0.0001, -0.0001]
	for i in 2:
		for c in linea_esagoni(a, b, spinte[i]):
			if c == a or c == b:
				continue
			if roccia(c):
				bloccata[i] = true
			var m := madre_in(c)
			if not m.is_empty() and m["id"] != salvo:
				return false
	return not (bloccata[0] and bloccata[1])

## Numero da fare con due dadi per colpire; 99 vuol dire impossibile.
## turbo_io / turbo_lui: chi spara e chi è bersaglio hanno usato il turbo; div: ordine del bersaglio (0 il primo).
func soglia(n: Dictionary, arma: String, a: Vector2i, p: int, b: Vector2i, turbo_io: bool, turbo_lui: bool, div := 0, salvo := "") -> int:
	var T: Dictionary = TIPI[n["mk"]]
	var d := Hex.distanza(a, b)
	var gitt: int = T["gitt_l"] if arma == "laser" else T["gitt_s"]
	if d < 1 or d > gitt or not in_arco(a, p, b):
		return 99
	if not libera(a, b, salvo):
		return 99
	if roccia(a) and roccia(b):
		return 99
	var s: int = (T["base_l"] if arma == "laser" else T["base_s"]) + penalita_mira(n) + d - 1
	s += (1 if turbo_io else 0) + (1 if turbo_lui else 0) + div
	s += (1 if roccia(b) else 0) + (1 if roccia(a) else 0)
	s -= mira_abilita(n)
	return maxi(2, s)

## Chi può sparare in questo turno.
static func puo_sparare(n: Dictionary) -> bool:
	if not n["viva"] or n["dove"] != "volo" or n["carb"] <= 0:
		return false
	if n["lato"] == "L":
		return not n["svenuto"] and n["ferite"] < 6
	return cylon_ok(mitragliere_cylon(n)) or not cond(n, "gd").is_empty()

static func laser_ok(n: Dictionary) -> int:
	var c := 0
	for x in n["laser"]:
		c += x
	return c

static func siluri_ok(n: Dictionary) -> int:
	var c := 0
	for x in n["siluri"]:
		c += x
	return c

## Bersagli possibili: [{id, nome, dist, laser, siluro}] con le soglie per il primo bersaglio.
func bersagli(n: Dictionary) -> Array:
	var out := []
	if not puo_sparare(n):
		return out
	var me := pos(n)
	var tb: bool = n["turbo_usato"]
	var nl := laser_ok(n)
	var ns := siluri_ok(n)
	for o in in_volo():
		if o["lato"] == n["lato"]:
			continue
		var l := soglia(n, "laser", me, n["prua"], pos(o), tb, o["turbo_usato"]) if nl > 0 else 99
		var s := soglia(n, "siluro", me, n["prua"], pos(o), tb, o["turbo_usato"]) if ns > 0 else 99
		if l <= 12 or s <= 12:
			out.append({"id": o["id"], "nome": o["nome"], "dist": Hex.distanza(me, pos(o)), "laser": l, "siluro": s})
	for m in S["madri"]:
		if m["lato"] == n["lato"] or not m["viva"]:
			continue
		for i in m["torrette"].size():
			var t: Dictionary = m["torrette"][i]
			if t["laser"] <= 0:
				continue
			var l := soglia(n, "laser", me, n["prua"], pos(t), tb, false, 0, m["id"]) if nl > 0 else 99
			var s := soglia(n, "siluro", me, n["prua"], pos(t), tb, false, 0, m["id"]) if ns > 0 else 99
			if l <= 12 or s <= 12:
				out.append({"id": "%s:T%d" % [m["id"], i], "nome": "Torretta %d" % (i + 1), "dist": Hex.distanza(me, pos(t)), "laser": l, "siluro": s})
		if ns > 0:
			for i in m["tubi"].size():
				var t: Dictionary = m["tubi"][i]
				if t["fuoco"] == 0:
					var s := soglia(n, "siluro", me, n["prua"], pos(t), tb, false, 0, m["id"])
					if s <= 12:
						out.append({"id": "%s:U%d" % [m["id"], i], "nome": "Tubo di lancio %d" % (i + 1), "dist": Hex.distanza(me, pos(t)), "laser": 99, "siluro": s})
			for i in m["baie"].size():
				var b: Dictionary = m["baie"][i]
				var meglio := 99
				for j in 3:
					var c := Vector2i(b["hex"][j][0], b["hex"][j][1])
					meglio = mini(meglio, soglia(n, "siluro", me, n["prua"], c, tb, false, 0, m["id"]))
				if meglio <= 12 and b["perm"] < 5:
					out.append({"id": "%s:B%d" % [m["id"], i], "nome": "Baia d'atterraggio %d" % (i + 1), "dist": Hex.distanza(me, Vector2i(b["hex"][0][0], b["hex"][0][1])), "laser": 99, "siluro": meglio})
	if ns > 0:
		for x in S["rocce"]:
			if x[2] < 0:
				var c := Vector2i(x[0], x[1])
				var s := soglia(n, "siluro", me, n["prua"], c, tb, false)
				var occupata := in_volo().any(func(o): return pos(o) == c)
				if s <= 12 and not occupata:
					out.append({"id": "A:%d:%d" % [c.x, c.y], "nome": "Asteroide", "dist": Hex.distanza(me, c), "laser": 99, "siluro": s})
	out.sort_custom(func(a, b): return mini(a["laser"], a["siluro"]) < mini(b["laser"], b["siluro"]))
	return out

## Ordine di fuoco: {"tiri": [{"a": id, "arma": "laser"/"siluro"}...]}. Restituisce i tiri validi con la soglia.
func valida_fuoco(n: Dictionary, o: Dictionary) -> Array:
	var out := []
	var bs := bersagli(n)
	var per_id := {}
	for b in bs:
		per_id[b["id"]] = b
	var nl := laser_ok(n)
	var ns := siluri_ok(n)
	var ordine := []
	for t in o.get("tiri", []):
		var id := str(t.get("a", ""))
		var arma := str(t.get("arma", "laser"))
		if not per_id.has(id):
			continue
		if arma == "laser":
			if nl <= 0:
				continue
			nl -= 1
		else:
			if ns <= 0:
				continue
			ns -= 1
		if not id in ordine:
			ordine.append(id)
		var c := pos_di(id)
		var o2: Dictionary = nave(id)
		var tlui: bool = not o2.is_empty() and o2["turbo_usato"]
		var salvo: String = id.split(":")[0] if ":" in id and not id.begins_with("A:") else ""
		var s := soglia(n, arma, pos(n), n["prua"], c, n["turbo_usato"], tlui, ordine.find(id), salvo)
		if id.contains(":B"):
			s = int(per_id[id]["siluro"]) + ordine.find(id)
		if s <= 12:
			out.append({"da": n["id"], "a": id, "arma": arma, "s": s})
	return out

func risolvi_fuoco(ordini: Dictionary) -> void:
	var ev: Dictionary = S["storia"][-1]
	var tiri := []
	for n in in_volo():
		if not puo_sparare(n):
			continue
		var gd := not cond(n, "gd").is_empty()
		if gd:
			# mitragliere Cylon disturbato: con 1-3 i laser sparano al bersaglio più vicino, anche amico
			if d6() <= 3:
				var meglio := {}
				var md := 99
				for o in in_volo():
					if o["id"] == n["id"]:
						continue
					var d := Hex.distanza(pos(n), pos(o))
					if d < md and in_arco(pos(n), n["prua"], pos(o)) and d <= TIPI[n["mk"]]["gitt_l"] and libera(pos(n), pos(o)):
						md = d
						meglio = o
				if not meglio.is_empty():
					for _i in laser_ok(n):
						var s: int = TIPI[n["mk"]]["base_l"] + penalita_mira(n) + md - 1 + (1 if n["turbo_usato"] else 0) + (1 if meglio["turbo_usato"] else 0)
						tiri.append({"da": n["id"], "a": meglio["id"], "arma": "laser", "s": maxi(2, s), "impazzito": 1})
			continue
		var validi := valida_fuoco(n, ordini.get(n["id"], {}))
		for t in validi:
			tiri.append(t)
			if t["arma"] == "siluro":
				for i in n["siluri"].size():
					if n["siluri"][i]:
						n["siluri"][i] = 0
						break
	# torrette delle navi base: due laser, stesso bersaglio
	for m in S["madri"]:
		if not m["viva"]:
			continue
		for i in m["torrette"].size():
			var t: Dictionary = m["torrette"][i]
			t["sparato"] = 0
			if t["laser"] <= 0:
				continue
			var meglio := {}
			var bd := 99
			for o in in_volo():
				if o["lato"] == m["lato"]:
					continue
				var d := Hex.distanza(pos(t), pos(o))
				if d >= 1 and d <= 8 and d < bd and in_arco(pos(t), t["dir"], pos(o)) and libera(pos(t), pos(o), m["id"]):
					bd = d
					meglio = o
			if not meglio.is_empty():
				t["sparato"] = 1
				var s: int = TIRO_TORRETTA[bd] + (1 if meglio["turbo_usato"] else 0)
				for _k in t["laser"]:
					tiri.append({"da": "%s:T%d" % [m["id"], i], "a": meglio["id"], "arma": "laser", "s": s, "torretta": 1})
	# prima tutti i tiri, poi tutti i danni: il fuoco è simultaneo
	for t in tiri:
		t["dadi"] = [d6(), d6()]
		t["ok"] = 1 if t["dadi"][0] + t["dadi"][1] >= t["s"] else 0
		var io := nave(t["da"])
		if not io.is_empty():
			io["sparato"] = 1
		var lui := nave(t["a"])
		if not lui.is_empty():
			lui["bersagliato"] = 1
	for t in tiri:
		if t["ok"]:
			_applica(t, ev)
		ev["colpi"].append(t)
	_fine_turno(ev)
	_chiudi_evento()
	if not _controlla_fine(true):
		S["turno"] += 1
		S["fase"] = "manovra"

func _applica(t: Dictionary, ev: Dictionary) -> void:
	var id: String = t["a"]
	var siluro: bool = t["arma"] == "siluro" or t.get("torretta", 0)
	if id.begins_with("A:"):
		var c := pos_di(id)
		_togli_roccia(c)
		t["danno"] = "asteroide distrutto"
		t["giu"] = 1
		return
	if ":" in id:
		var x := parte(id)
		match id.split(":")[1][0]:
			"T":
				t["danno"] = _colpo_torretta(x, d6(), t["arma"] == "siluro")
				t["giu"] = 1 if x["laser"] <= 0 else 0
				t["pv"] = x["laser"]
			"U":
				t["danno"] = _colpo_tubo(x, d6())
			"B":
				t["danno"] = _colpo_baia(x["baia"], d6(), ev)
		return
	var n := nave(id)
	if n.is_empty() or not n["viva"]:
		t["danno"] = "già fuori combattimento"
		return
	var rosso := d6()
	var bianco := d6()
	var tav := mini(6, rosso + (1 if siluro else 0))
	t["tav"] = [tav, bianco]
	var e := _danno(n, tav, bianco, t["da"], nave(t["da"]))
	t["danno"] = e["testo"]
	t["giu"] = e["giu"]
	t["pv"] = fusoliera(n) if n["viva"] else 0
	if t["arma"] == "siluro" and roccia(pos(n)):
		_togli_roccia(pos(n))

func _togli_roccia(c: Vector2i) -> void:
	for x in S["rocce"].duplicate():
		if x[0] == c.x and x[1] == c.y:
			S["rocce"].erase(x)

func _colpo_torretta(t: Dictionary, d: int, siluro: bool) -> String:
	var tolti := 0
	if siluro:
		tolti = [0, 0, 1, 1, 1, 2, 2][d]
	else:
		tolti = [0, 0, 0, 0, 1, 1, 2][d]
	if tolti == 0:
		return "nessun effetto sulla torretta"
	t["laser"] = maxi(0, t["laser"] - tolti)
	t["rip"] = 0
	return "torretta distrutta" if t["laser"] == 0 else "un laser della torretta fuori uso"

func _colpo_tubo(t: Dictionary, d: int) -> String:
	if d == 1:
		return "nessun effetto sul tubo"
	if d == 6 or t["fuoco"] > 0:
		t["fuoco"] = 2
		return "incendio permanente nel tubo di lancio"
	t["fuoco"] = 1
	t["spegne"] = d6()
	return "incendio nel tubo di lancio"

func _colpo_baia(b: Dictionary, d: int, ev: Dictionary) -> String:
	if d == 1:
		return "nessun effetto sulla baia"
	return _fuoco_baia(b, 2 if d == 6 else 1, ev)

## tipo 1 temporaneo, 2 permanente. Un secondo fuoco temporaneo rende permanente il primo.
func _fuoco_baia(b: Dictionary, tipo: int, ev: Dictionary) -> String:
	if tipo == 1 and b["temp"] == 0:
		b["temp"] = 1
		b["spegne"] = d6()
		return "incendio nella baia"
	if tipo == 1:
		b["temp"] = 0
		b["perm"] += 2
	else:
		b["perm"] += 1
	if b["perm"] >= 5:
		ev["madre_colpita"] = 1
		return "il fuoco raggiunge i serbatoi"
	return "incendio permanente nella baia"

# ------------------------------------------------------------------ danni ai caccia
func _danno(n: Dictionary, tav: int, riga: int, causa: String, autore: Dictionary) -> Dictionary:
	var e := {"nave": n["id"], "causa": causa, "tav": tav, "riga": riga, "giu": 0, "voci": [], "testo": ""}
	if not n["viva"]:
		return e
	var r: Array = DANNI[tav][riga - 1]
	match r[0]:
		"F":
			_fusoliera(n, r[1], e)
		"E":
			_motori(n, r[1], e)
		"C":
			n["carb"] = maxi(0, n["carb"] - r[1])
			e["voci"].append("%d carburante perso" % r[1])
		"A":
			e["voci"].append("abitacolo distrutto")
			_giu(n, e, "abitacolo distrutto", autore)
		"B":
			e["voci"].append("esplode")
			_giu(n, e, "esploso", autore)
	if n["viva"] and r.size() > 2:
		_speciale(n, r[2], e, autore)
	if n["viva"] and n["carb"] <= 0:
		_giu(n, e, "senza carburante", autore)
	e["testo"] = ", ".join(e["voci"])
	return e

func _giu(n: Dictionary, e: Dictionary, perche: String, autore: Dictionary) -> void:
	if not n["viva"]:
		return
	_perdi(n, perche)
	e["giu"] = 1
	if not autore.is_empty() and autore["lato"] != n["lato"]:
		autore["abbatt"] += 1

func _fusoliera(n: Dictionary, punti: int, e: Dictionary) -> void:
	e["voci"].append("%d alla fusoliera" % punti)
	for _p in punti:
		for i in 6:
			if n["fus"][i] > 0:
				n["fus"][i] -= 1
				if n["fus"][i] == 0:
					_spazza(n, i, true, e)
				break
		if not n["viva"]:
			return

func _motori(n: Dictionary, punti: int, e: Dictionary) -> void:
	e["voci"].append("%d ai motori" % punti)
	for _p in punti:
		var i := arco_motori(n)
		if i >= 6:
			break
		n["mot"][i] -= 1
		if n["mot"][i] == 0:
			_spazza(n, i, false, e)
		if not n["viva"]:
			return

## Danno che gira in senso orario sulla ruota: arco di fusoliera -> motori e puntamento (e rotta ogni due archi).
func _spazza(n: Dictionary, i: int, da_fusoliera: bool, e: Dictionary) -> void:
	if i == 5:
		_giu(n, e, "esploso", {})
		e["voci"].append("esplode")
		return
	if da_fusoliera and n["mot"][i] > 0:
		n["mot"][i] = 0
	n["mira"][i] = 1
	if i % 2 == 1:
		n["rotta"][i / 2] = 1
	if da_fusoliera and arco_motori(n) >= 6:
		_giu(n, e, "esploso", {})

func _speciale(n: Dictionary, k: String, e: Dictionary, autore: Dictionary) -> void:
	var cyl: bool = n["lato"] == "C"
	match k:
		"P":
			if cyl:
				var i := _cylon_a_caso(n)
				if i >= 0:
					var c: Dictionary = n["cyl"][i]
					c["ferite"] += 1
					c["dis"] = 1
					c["eta"] = 0
					e["voci"].append("Cylon %s %s" % [CYLON[i], "distrutto" if c["ferite"] >= 2 else "danneggiato"])
					_controlla_cylon(n, e, autore)
			else:
				n["ferite"] += 1
				e["voci"].append("pilota ferito (%d)" % n["ferite"])
				if n["ferite"] >= 6:
					e["voci"].append("pilota morto")
					_giu(n, e, "pilota morto", autore)
				elif n["ferite"] >= 3:
					if dadi() >= SVENIMENTO[n["ferite"] - 3]:
						if n["svenuto"]:
							n["svenuto"] = 0
							e["voci"].append("il pilota rinviene")
					else:
						n["svenuto"] = 1
						n["sv_eta"] = 0
						e["voci"].append("pilota svenuto")
		"R":
			if cyl:
				_disturba(n, e)
			elif cond(n, "stab").is_empty():
				var s := cond(n, "sterzo")
				if s.is_empty() or int(s["eta"]) > 0:
					if not s.is_empty():
						n["cond"].erase(s)
					n["cond"].append({"k": "sterzo", "v": d6(), "eta": 0})
				e["voci"].append("sterzo inceppato")
		"Z":
			if cyl:
				_disturba(n, e)
			else:
				_togli_cond(n, "sterzo")
				_togli_cond(n, "stab")
				n["cond"].append({"k": "stab", "eta": 0})
				e["voci"].append("stabilizzatore guasto")
		"V":
			if cond(n, "vel").is_empty():
				n["cond"].append({"k": "vel", "v": n["mosse_fatte"], "t": n["turbo_usato"], "eta": -1 if not cond(n, "mezza").is_empty() else 0})
			e["voci"].append("velocità bloccata")
		"T":
			if n["turbo"] == "ok" and cond(n, "turbo").is_empty():
				n["cond"].append({"k": "turbo", "eta": 0})
			var h := cond(n, "mezza")
			if h.is_empty():
				n["cond"].append({"k": "mezza", "v": 1, "eta": 0})
			else:
				h["v"] += 1
			var v := cond(n, "vel")
			if not v.is_empty():
				v["eta"] = -1
			e["voci"].append("turbo guasto, mezza velocità")
		"W":
			var d := d6()
			var mk: int = n["mk"]
			var nome := ""
			if mk == 1:
				var i := (d - 1) / 2
				nome = "laser %s" % ["A", "B", "C"][i]
				n["laser"][i] = 0
			elif mk == 2:
				if d <= 4:
					var i := (d - 1) / 2
					nome = "laser %s" % ["A", "B"][i]
					n["laser"][i] = 0
				else:
					nome = "sistema dei siluri"
					for j in n["siluri"].size():
						n["siluri"][j] = 0
			else:
				if d <= 2:
					nome = "laser"
					n["laser"][0] = 0
				else:
					var a := 0 if d <= 4 else 2
					nome = "siluri %d e %d" % [a + 1, a + 2]
					n["siluri"][a] = 0
					n["siluri"][a + 1] = 0
			e["voci"].append(nome + " distrutto")
		"K":
			for i in 6:
				if not n["mira"][i]:
					n["mira"][i] = 1
					break
			e["voci"].append("computer di puntamento colpito")
		"L":
			if cyl:
				var i := _cylon_a_caso(n)
				if i >= 0:
					n["cyl"][i]["ferite"] = 2
					e["voci"].append("Cylon %s distrutto" % CYLON[i])
					_controlla_cylon(n, e, autore)
			elif n["aria"] < 0:
				n["aria"] = 6 if S["modo"] == "duello" else 10
				e["voci"].append("supporto vitale colpito: %d turni d'aria" % n["aria"])
		"X":
			n["turbo"] = "distrutto"
			_togli_cond(n, "turbo")
			e["voci"].append("turbo distrutto")

func _togli_cond(n: Dictionary, k: String) -> void:
	for c in n["cond"].duplicate():
		if c["k"] == k:
			n["cond"].erase(c)

func _cylon_a_caso(n: Dictionary) -> int:
	if n["cyl"].all(func(c): return c["ferite"] >= 2):
		return -1
	while true:
		var i := (d6() - 1) / 2
		if n["cyl"][i]["ferite"] < 2:
			return i
	return -1

func _disturba(n: Dictionary, e: Dictionary) -> void:
	var i := (d6() - 1) / 2
	var c: Dictionary = n["cyl"][i]
	if c["dis"] or c["ferite"] >= 2:
		e["voci"].append("disturbo senza effetto")
		return
	c["dis"] = 1
	c["eta"] = 0
	var ruolo: String = ["pilota", "mitragliere", "riserva"][n["ruoli"].find(i)]
	e["voci"].append("Cylon %s (%s) disturbato" % [CYLON[i], ruolo])
	if ruolo == "mitragliere":
		n["cond"].append({"k": "gd", "eta": 0})

func _controlla_cylon(n: Dictionary, e: Dictionary, autore: Dictionary) -> void:
	if n["cyl"].all(func(c): return c["ferite"] >= 2):
		e["voci"].append("equipaggio distrutto")
		_giu(n, e, "equipaggio distrutto", autore)
	elif not cylon_ok(mitragliere_cylon(n)) and cond(n, "gd").is_empty():
		n["cond"].append({"k": "gd", "eta": 0})

# ------------------------------------------------------------------ fine del turno
func _fine_turno(ev: Dictionary) -> void:
	var avanzate: bool = S["avanzate"]
	for n in vive():
		if n["dove"] == "volo":
			# aria del supporto vitale
			if n["aria"] > 0:
				n["aria"] -= 1
				if n["aria"] == 0:
					_perdi(n, "senza aria")
					ev["testi"].append("%s resta senz'aria" % n["nome"])
					continue
			if n["carb"] <= 0:
				_perdi(n, "alla deriva senza carburante")
				ev["testi"].append("%s resta alla deriva" % n["nome"])
				continue
			_restrizioni(n, avanzate, ev)
		elif n["dove"] == "hangar":
			n["pronto"] = maxi(0, n["pronto"] - 1)
			if n["pronto"] == 0:
				_al_tubo(n, ev)
	for m in S["madri"]:
		if m["viva"]:
			_cantiere(m, ev)
	_ripara_hangar()

func _ripara_hangar() -> void:
	for n in vive():
		if n["dove"] == "hangar" and n["pronto"] <= 1:
			_ripara(n)

func _al_tubo(n: Dictionary, ev: Dictionary) -> void:
	var m := madre_di(n["lato"])
	if m.is_empty() or not m["viva"]:
		return
	for t in m["tubi"]:
		if t["fuoco"] > 0:
			continue
		var occupato := vive().any(func(o): return o["dove"] == "tubo" and o["q"] == t["q"] and o["r"] == t["r"])
		if not occupato:
			_ripara(n)
			n["dove"] = "tubo"
			n["q"] = t["q"]
			n["r"] = t["r"]
			n["prua"] = t["dir"]
			n["turbo_usato"] = 0
			ev["testi"].append("%s è sul tubo di lancio" % n["nome"])
			return

## Restrizioni del turno passato: nelle regole base durano un turno; in quelle avanzate finché un tiro di abilità non le toglie.
func _restrizioni(n: Dictionary, avanzate: bool, ev: Dictionary) -> void:
	var bs := bersaglio_abilita(n)
	var tirato := false
	for k in ["stab", "sterzo", "vel", "turbo"]:
		var c := cond(n, k)
		if c.is_empty() or int(c["eta"]) < 1:
			continue
		if not avanzate:
			n["cond"].erase(c)
		elif not tirato:
			tirato = true
			if dadi() >= bs:
				n["cond"].erase(c)
	for k in ["mezza", "gd"]:
		var c := cond(n, k)
		if not c.is_empty() and int(c["eta"]) >= 1:
			n["cond"].erase(c)
	for c in n["cond"]:
		c["eta"] = int(c["eta"]) + 1
	if n["lato"] == "L":
		if n["svenuto"]:
			if n["sv_eta"] >= 1:
				if not avanzate or dadi() >= SVENIMENTO[clampi(n["ferite"], 3, 5) - 3]:
					n["svenuto"] = 0
					ev["testi"].append("%s riprende i sensi" % n["nome"])
			n["sv_eta"] += 1
	else:
		for c in n["cyl"]:
			if c["dis"] and c["ferite"] < 2:
				if c["eta"] >= 1 and (not avanzate or dadi() >= 7 - c["eff"]):
					c["dis"] = 0
			if not cylon_ok(c):
				c["eta"] += 1
		# un Cylon fuori uso da almeno un turno viene sostituito da uno in grado, prima il pilota
		for ruolo in [0, 1]:
			var i: int = n["ruoli"][ruolo]
			var c: Dictionary = n["cyl"][i]
			if not cylon_ok(c) and c["eta"] >= 2:
				for altro in range(ruolo + 1, 3):
					var j: int = n["ruoli"][altro]
					if cylon_ok(n["cyl"][j]):
						n["ruoli"][ruolo] = j
						n["ruoli"][altro] = i
						break
		var g := mitragliere_cylon(n)
		if cylon_ok(g):
			_togli_cond(n, "gd")
		elif g["ferite"] < 2 and cond(n, "gd").is_empty():
			n["cond"].append({"k": "gd", "eta": 1})

## Incendi, spegnimento e riparazione delle torrette di una nave base.
func _cantiere(m: Dictionary, ev: Dictionary) -> void:
	for t in m["tubi"]:
		if t["fuoco"] == 1:
			t["spegne"] -= 1
			if t["spegne"] <= 0 or dadi() >= 8:
				t["fuoco"] = 0
		elif t["fuoco"] == 2 and dadi() >= 8:
			t["fuoco"] = 1
			t["spegne"] = d6()
	for b in m["baie"]:
		var f := fuochi(b)
		if b["temp"]:
			b["spegne"] -= 1
			if b["spegne"] <= 0:
				b["temp"] = 0
				f -= 1
		if f > 0 and b["perm"] < 5:
			if dadi() >= [0, 8, 9, 10, 11, 12][mini(f, 5)]:
				if b["temp"]:
					b["temp"] = 0
				elif b["perm"] > 0:
					b["perm"] -= 1
					b["temp"] = 1
					b["spegne"] = d6()
		if b["perm"] >= 5:
			m["viva"] = 0
	for t in m["torrette"]:
		if t["laser"] < 2 and not t["sparato"]:
			t["rip"] += 1
			if dadi() >= 11 - t["rip"]:
				t["laser"] += 1
				t["rip"] = 0
	if not m["viva"]:
		ev["madre"] = m["id"]
		ev["testi"].append("La %s esplode" % BASI[m["lato"]])
		for n in vive(m["lato"]):
			if n["dove"] != "volo":
				_perdi(n, "perso con la nave base")

func _chiudi_evento() -> void:
	var ev: Dictionary = S["storia"][-1]
	for n in S["navi"]:
		ev["pv"][n["id"]] = fusoliera(n) if n["viva"] else 0

func _controlla_fine(limite: bool) -> bool:
	var v := ""
	var perche := ""
	var modo: String = S["modo"]
	for m in S["madri"]:
		if not m["viva"]:
			v = "C" if m["lato"] == "L" else "L"
			perche = BASI[m["lato"]] + " distrutta"
	if v == "":
		var l := vive("L").size()
		var c := vive("C").size()
		var att: String = "C" if S["bersaglio"] == "L" else "L"
		if modo == "attacco" and (l if att == "L" else c) == 0:
			v = S["bersaglio"]
			perche = "nessun attaccante rimasto in battaglia"
		elif l == 0 and c == 0:
			v = "P"
			perche = "nessun caccia rimasto in battaglia"
		elif l == 0 or c == 0:
			v = "C" if l == 0 else "L"
			perche = "nessun caccia avversario rimasto in battaglia"
			# nell'attacco chi attacca vince solo distruggendo la nave base
			if modo == "attacco" and v != S["bersaglio"]:
				v = ""
	if v == "" and limite and S["turno"] >= TURNI_MAX.get(modo, 40):
		perche = "tempo scaduto"
		if modo == "attacco":
			v = S["bersaglio"]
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
		t += fusoliera(n) + n["carb"]
	return t

## Tutti i piani validi (non solo uno per arrivo), per i telefoni: {"n": [...], "t": [...], "caso": "..."}.
var _cache_tutti := {}
func tutti_i_piani(n: Dictionary) -> Dictionary:
	piani(n)   # rinnova le cache se lo stato è cambiato
	if _cache_piani.is_empty():
		_cache_tutti = {}
	var k := "%s|%d|%d|%d|%s" % [n["id"], n["q"], n["r"], n["prua"], _cache_chiave]
	if not _cache_tutti.has(k):
		_cache_tutti[k] = _tutti(n)
	return _cache_tutti[k]

func _tutti(n: Dictionary) -> Dictionary:
	var out := {"n": [], "t": [], "caso": a_caso(n), "tubo": 1 if n["dove"] == "tubo" else 0}
	if out["caso"] != "":
		for x in piani(n):
			out["n"].append(x["piano"])
		return out
	for t in ([true] if n["dove"] == "tubo" else ([false, true] if turbo_possibile(n) else [false])):
		var mx := massimo(n, t)
		var pila := ["AAA" if n["dove"] == "tubo" else ""]
		while not pila.is_empty():
			var s: String = pila.pop_back()
			var pr := _percorso(n, s, t) if s != "" else [[], ""]
			if s != "" and pr[1] == "taglia":
				continue
			if s != "" and not pr[0].is_empty():
				out["t" if t else "n"].append(s)
				var fine: Array = pr[0][-1]
				if fine.size() > 3:
					continue
			var cc := 0
			for k in s:
				cc += MOSSE[k]
			for k in ["A", "S", "D", "X", "Y"]:
				if cc + MOSSE[k] <= mx:
					pila.append(s + k)
	return out
