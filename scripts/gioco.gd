class_name Gioco
extends Control
## La partita: chi ospita tiene lo stato e risolve; gli ospiti e i telefoni mandano solo i loro ordini.
signal uscita
var R := Regole.new()
var mondo: Mondo
var tavolo: Tavolo
var rete: Rete
var regia := Regia.new()
var ospite := false
var livello := 1
var ordini := {}
var sel := ""
var piano := ""
var turbo := false
var fatte := {}          # navi locali che hanno già confermato
var lato_ora := ""       # lato mostrato quando si gioca in due sullo stesso schermo
var attesa_ia := []
var seq := 0
var vista2d := false
var tv := false
var arrivi := []
var auto := false
var robot := false
var stato_l: Label
var turno_l: Label
var schede := {}
var sin: VBoxContainer
var pannello: PanelContainer
var pan: VBoxContainer
var scheda: Scheda
var velo: Control
var diario: Label
var in_attesa := {}      # stato ricevuto mentre un'animazione è in corso
var mira := {}           # fuoco in preparazione: {id bersaglio: {"laser": k, "siluro": j}}
var mira_ordine := []    # ordine dei bersagli (il secondo costa +1, il terzo +2...)
var coda_azioni := []    # ordini arrivati mentre qui si guarda ancora l'animazione

func avvia(m: Mondo, r: Rete, stato: Dictionary, opz := {}) -> void:
	mondo = m
	rete = r
	R.S = stato
	Regole.usa(stato)
	R.rng.randomize()
	ospite = opz.get("ospite", false)
	livello = opz.get("livello", 1)
	tv = opz.get("tv", false)
	vista2d = opz.get("2d", true)
	auto = opz.get("auto", false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_PASS
	add_child(regia)
	regia.imposta(R)
	regia.finito.connect(_dopo_animazione)
	regia.scoppio.connect(func(_a, _b): _aggiorna_schede())
	tavolo = Tavolo.new()
	add_child(tavolo)
	tavolo.prepara(regia)
	mondo.prepara(regia)
	mondo.toccato.connect(_toccato)
	tavolo.toccato.connect(_toccato)
	rete.evento.connect(_evento)
	_costruisci()
	_vista(vista2d)
	resized.connect(_misura)
	_misura.call_deferred()
	if not ospite:
		_fase()
	else:
		_mostra_fase()

func _exit_tree() -> void:
	mondo.toccato.disconnect(_toccato)
	rete.evento.disconnect(_evento)
	mondo.segna([], [])

func _gui_input(e: InputEvent) -> void:
	(tavolo if vista2d else mondo).gestisci(e)

var tutto := false   # inquadratura: tutto il tavolo oppure la zona dei caccia

func _misura(rifai := true) -> void:
	var dx := 410.0 if pannello.visible else 20.0
	tavolo.margini = Rect2(296, 80, size.x - 296 - dx, size.y - 80 - 56)
	if not rifai:
		return
	var z := Rect2() if tutto else _zona()
	tavolo.inquadra(z)
	mondo.inquadra(z)

## La zona dove si combatte: caccia in volo e sui tubi, con un po' di spazio attorno; mai meno di un foglio.
func _zona() -> Rect2:
	var punti := []
	for n in R.vive():
		if n["dove"] in ["volo", "tubo"]:
			punti.append(Hex.centro(Regole.pos(n)))
	if punti.is_empty() or Regole.W <= Regole.FOGLIO:
		return Rect2()
	var r := Rect2(punti[0], Vector2.ZERO)
	for p in punti:
		r = r.expand(p)
	r = r.grow(5.0)
	var largo := Hex.S3 * (Regole.FOGLIO + 0.5)
	if r.size.x < largo:
		r = r.grow_individual((largo - r.size.x) / 2, 0, (largo - r.size.x) / 2, 0)
	var tot := Rect2(Vector2(-Hex.S3 / 2, -1), Vector2(Hex.S3 * (Regole.W + 0.5), 1.5 * Regole.H + 0.5))
	r.position.y = tot.position.y
	r.size.y = tot.size.y
	if r.position.x < tot.position.x:
		r.position.x = tot.position.x
	if r.end.x > tot.end.x:
		r.position.x = tot.end.x - r.size.x
	return r.intersection(tot) if r.size.x < tot.size.x else Rect2()

func _vista(due: bool) -> void:
	vista2d = due
	tavolo.visible = due
	mondo.visible = not due
	_segni()

# ------------------------------------------------------------ interfaccia
func _costruisci() -> void:
	var alto := PanelContainer.new()
	add_child(alto)
	alto.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	alto.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.LINEA, 0, 0, 9))
	var h := HBoxContainer.new()
	alto.add_child(h)
	turno_l = Tema.et("", 30, Tema.GIALLO, Tema.titolo)
	turno_l.custom_minimum_size.x = 280
	h.add_child(turno_l)
	stato_l = Tema.et("", 24, Tema.TESTO, Tema.forte)
	stato_l.size_flags_horizontal = SIZE_EXPAND_FILL
	stato_l.clip_text = true
	stato_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(stato_l)
	h.add_child(Tema.bott("Vista 2D / 3D", func(): _vista(not vista2d), 170, 46))
	h.add_child(Tema.bott("Inquadra i caccia", func(): tutto = false; _misura(), 200, 46))
	if Regole.W > Regole.FOGLIO:
		h.add_child(Tema.bott("Tutto il tavolo", func(): tutto = true; _misura(), 180, 46))
	if rete.codice != "" and not ospite:
		h.add_child(Tema.bott("Codice QR", _mostra_qr, 130, 46))
	h.add_child(Tema.bott("Menu", _chiedi_uscita, 100, 46))
	var fondo := PanelContainer.new()
	add_child(fondo)
	fondo.position = Vector2(8, 76)
	fondo.add_theme_stylebox_override("panel", Tema.box(Color(0.02, 0.03, 0.06, 0.9), Tema.LINEA, 2, 6, 8))
	sin = VBoxContainer.new()
	sin.add_theme_constant_override("separation", 4)
	fondo.add_child(sin)
	sin.custom_minimum_size.x = 272
	sin.mouse_filter = MOUSE_FILTER_IGNORE
	var quante: int = R.S["navi"].size()
	var alta := clampi(int((1080 - 200 - R.S["madri"].size() * 50 - 2 * 34) / maxf(1, quante)) - 4, 40, 64)
	for l in ["L", "C"]:
		sin.add_child(Tema.et(Regole.LATI[l].to_upper(), 22, Tema.lato(l), Tema.titolo))
		for m in R.S["madri"]:
			if m["lato"] == l:
				var c := Tema.et("", 16, Tema.TESTO, null, 268)
				sin.add_child(c)
				schede[m["id"]] = c
		for n in R.S["navi"]:
			if n["lato"] == l:
				var s := Schedina.new()
				s.id = n["id"]
				s.g = self
				s.custom_minimum_size = Vector2(272, alta)
				sin.add_child(s)
				schede[n["id"]] = s
	pannello = PanelContainer.new()
	add_child(pannello)
	pannello.anchor_left = 1
	pannello.anchor_right = 1
	pannello.offset_left = -404
	pannello.offset_right = -8
	pannello.offset_top = 76
	pannello.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.LINEA, 2, 6, 10))
	pan = VBoxContainer.new()
	pan.add_theme_constant_override("separation", 7)
	pan.custom_minimum_size.x = 372
	pannello.add_child(pan)
	pannello.visible = false
	var basso := PanelContainer.new()
	add_child(basso)
	basso.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	basso.offset_top = -50
	basso.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.LINEA, 0, 0, 8))
	diario = Tema.et("", 19, Tema.TENUE)
	diario.clip_text = true
	diario.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	basso.add_child(diario)

func _aggiorna_schede() -> void:
	for id in schede:
		if schede[id] is Schedina:
			schede[id].queue_redraw()
		else:
			for m in R.S["madri"]:
				if m["id"] == id:
					schede[id].text = _riassunto_base(m)
	if scheda and sel != "" and not R.nave(sel).is_empty():
		scheda.mostra(R.nave(sel))

func _riassunto_base(m: Dictionary) -> String:
	if regia.caduti.has(m["id"]) or not m["viva"]:
		return Regole.BASI[m["lato"]] + ": distrutta"
	var t := 0
	for i in m["torrette"].size():
		t += 1 if regia.pv.get("%s:T%d" % [m["id"], i], 2) > 0 else 0
	var f := []
	for b in m["baie"]:
		f.append(str(Regole.fuochi(b)))
	var tubi: int = m["tubi"].filter(func(x): return x["fuoco"] == 0).size()
	return "%s\ntorrette %d/%d   tubi %d/%d   fuochi %s" % [Regole.BASI[m["lato"]], t, m["torrette"].size(), tubi, m["tubi"].size(), "-".join(f)]

class Schedina extends Control:
	var id := ""
	var g: Gioco
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			g.scegli(id)
			accept_event()
	func _draw() -> void:
		var n := g.R.nave(id)
		if n.is_empty():
			return
		var c := Tema.lato(n["lato"])
		var pv: int = g.regia.pv.get(id, Regole.fusoliera(n))
		var viva: bool = not g.regia.caduti.has(id) and n["viva"]
		var h := size.y
		draw_style_box(Tema.box(Color(c.darkened(0.75), 0.95) if g.sel == id else Tema.PANN, c if g.sel == id else Tema.LINEA, 2, 5, 0), Rect2(Vector2.ZERO, size))
		var lato := h - 8
		draw_set_transform(Vector2(4 + lato / 2, h / 2), -PI / 2)
		draw_texture_rect(Tavolo.pedina(n["classe"]), Rect2(-lato / 2, -lato / 2, lato, lato), false, Color.WHITE if viva else Color(1, 1, 1, 0.2))
		draw_set_transform(Vector2.ZERO)
		var x0 := lato + 10
		var fs := 18 if h >= 54 else 16 if h >= 48 else 14
		var ps := 14 if h >= 48 else 12
		draw_string(Tema.forte, Vector2(x0, fs + 2), "%s  Mk %s" % [n["nome"], "I".repeat(n["mk"])], 0, 150, fs, Tema.TESTO if viva else Tema.TENUE)
		var chi: String = n["gioc"] if n["ctrl"] == "remoto" else "computer" if n["ctrl"] == "ia" else "tu"
		if not viva:
			chi = n["perche"] if n["perche"] != "" else "fuori gioco"
		draw_string(Tema.testo, Vector2(x0 + 140, fs + 1), chi, HORIZONTAL_ALIGNMENT_RIGHT, size.x - x0 - 146, 14, Tema.TENUE)
		if not viva:
			return
		var bw := (size.x - x0 - 8) / 24.0
		var y := maxf(h * 0.52, fs + 5)
		for i in 24:
			draw_rect(Rect2(x0 + i * bw, y, bw - 1.5, 6 if h >= 48 else 4), (c if pv > 12 else Tema.ROSSO) if i < pv else Color("1b2334"))
		var stato := "carburante %d" % n["carb"]
		if n["siluri"].size() > 0:
			stato += ", siluri %d" % Regole.siluri_ok(n)
		match n["dove"]:
			"hangar": stato = "in hangar, %d turni" % n["pronto"]
			"tubo": stato = "sul tubo di lancio" if n["pronto"] == 0 else "sul tubo, %d" % n["pronto"]
		var guai := ""
		if not n["cond"].is_empty() or n.get("svenuto", 0) or n["aria"] >= 0:
			guai = " !"
		draw_string(Tema.testo, Vector2(x0, h - 4), stato + guai, 0, 150, ps, Tema.ROSSO if guai != "" else Tema.TENUE)
		if g.fatte.has(id):
			draw_string(Tema.forte, Vector2(size.x - 64, h - 4), "pronta", HORIZONTAL_ALIGNMENT_RIGHT, 58, ps, Tema.GIALLO)

# ------------------------------------------------------------ fasi
func mia(n: Dictionary) -> bool:
	if auto or tv:
		return false
	if ospite:
		return n["ctrl"] == "remoto" and n["uid"] == rete.uid
	return n["ctrl"] == "locale"

func mie() -> Array:
	return R.vive().filter(mia)

## Questa nave deve dare un ordine in questa fase?
func _serve(n: Dictionary) -> bool:
	if R.S["fase"] == "manovra":
		if n["dove"] == "tubo":
			return n["pronto"] == 0 and R.piani(n).size() > 1
		if n["dove"] != "volo":
			return false
		var caso := Regole.a_caso(n)
		return caso == "" or caso == "stab"
	if R.S["fase"] == "fuoco":
		if not Regole.puo_sparare(n) or not Regole.cond(n, "gd").is_empty():
			return false
		return not R.bersagli(n).is_empty()
	return false

func _fase() -> void:
	ordini = {}
	fatte = {}
	attesa_ia = []
	if R.S["fase"] == "fine":
		_salva()
		_pubblica()
		_fine()
		return
	for n in R.vive():
		if not _serve(n):
			ordini[n["id"]] = {}
			fatte[n["id"]] = true
		elif n["ctrl"] == "ia" or auto:
			attesa_ia.append(n["id"])
	if R.S["fase"] == "manovra":
		_salva()
	_pubblica()
	_mostra_fase()
	var c := coda_azioni
	coda_azioni = []
	for e in c:
		_evento(e)

func _process(_d: float) -> void:
	if robot and not regia.occupata() and pannello.visible and sel != "" and mia(R.nave(sel)) and not fatte.has(sel):
		if R.S["fase"] == "manovra":
			var x := IA.manovra(R, R.nave(sel), 0, R.rng)
			piano = x["piano"]
			turbo = x["turbo"]
		else:
			_mira_da(IA.fuoco(R, R.nave(sel)))
		print("ROBOT ", R.S["turno"], R.S["fase"])
		_conferma()
	if ospite or regia.occupata():
		return
	if not attesa_ia.is_empty():
		var n := R.nave(attesa_ia.pop_back())
		if not n.is_empty() and n["viva"]:
			ordini[n["id"]] = IA.manovra(R, n, livello, R.rng) if R.S["fase"] == "manovra" else IA.fuoco(R, n, livello)
			fatte[n["id"]] = true
			_aggiorna_schede()
		_forse_risolvi()
	elif R.S["fase"] != "fine" and ordini.size() >= R.vive().size() and ordini.size() > 0:
		_forse_risolvi()

func _forse_risolvi() -> void:
	for n in R.vive():
		if not ordini.has(n["id"]):
			return
	var o := ordini
	ordini = {}
	pannello.visible = false
	sel = ""
	_segni()
	if R.S["fase"] == "manovra":
		R.risolvi_manovra(o)
		_pubblica()
		regia.manovra()
		_dici("Tutti i caccia si muovono insieme")
		var t: Array = R.S["storia"][-1]["testi"]
		diario.text = "   /   ".join(t.slice(0, 5)) if not t.is_empty() else ""
	elif R.S["fase"] == "fuoco":
		R.risolvi_fuoco(o)
		var c: int = R.S["storia"][-1]["colpi"].size()
		_pubblica()
		_racconta()
		if c == 0 and not R.S["storia"][-1].has("madre"):
			_dopo_animazione()
		else:
			regia.fuoco()
			_dici("Fuoco")

func _racconta() -> void:
	var ev: Dictionary = R.S["storia"][-1]
	var t := []
	var ok := 0
	for c in ev["colpi"]:
		ok += c["ok"]
		if c["ok"]:
			var x := "%s su %s: %s" % [_nome(c["da"]), _nome(c["a"]), c.get("danno", "")]
			if c.get("giu", 0):
				t.push_front(x)
			else:
				t.append(x)
	var tot: int = ev["colpi"].size()
	var testa := "Nessuno spara in questo turno" if tot == 0 else (("Un colpo, a vuoto" if tot == 1 else "%d colpi, nessuno a segno" % tot) if t.is_empty() else ("Un colpo a segno.   " if tot == 1 else "%d colpi, %d a segno.   " % [tot, ok]))
	var fine := []
	for s in ev["testi"]:
		if not "atterra" in s and not "cieca" in s and not "esce" in s:
			fine.append(s)
	diario.text = testa + "   /   ".join(t.slice(0, 3) + fine.slice(0, 2))

func _nome(id: String) -> String:
	if id.begins_with("A:"):
		return "un asteroide"
	if ":" in id:
		var p := id.split(":")
		var base: String = "Galactica" if p[0] == "ML" else "Base Stella"
		match p[1][0]:
			"T": return "torretta %d (%s)" % [int(p[1].substr(1)) + 1, base]
			"U": return "tubo di lancio (%s)" % base
			"B": return "baia (%s)" % base
	return R.nave(id).get("nome", id)

func _dopo_animazione() -> void:
	_aggiorna_schede()
	if ospite:
		if not in_attesa.is_empty():
			var s := in_attesa
			in_attesa = {}
			_ricevi(s)
		else:
			fatte = {}
			_mostra_fase()
		return
	regia.imposta(R)
	_fase()

func _mostra_fase() -> void:
	_aggiorna_schede()
	turno_l.text = "TURNO %d  %s" % [R.S["turno"], {"manovra": "MANOVRA", "fuoco": "FUOCO", "fine": "FINE"}[R.S["fase"]]]
	if R.S["fase"] == "fine":
		_fine()
		return
	var da_fare := mie().filter(func(n): return not fatte.has(n["id"]) and _serve(n))
	if da_fare.is_empty():
		pannello.visible = false
		sel = ""
		_segni()
		var chi := []
		for n in R.vive():
			if n["ctrl"] == "remoto" and not fatte.has(n["id"]) and _serve(n) and n["gioc"] not in chi:
				chi.append(n["gioc"])
		_dici("In attesa di " + ", ".join(chi) if not chi.is_empty() else "Gli altri piloti stanno decidendo")
		_misura_forse()
		return
	Suoni.suona("avviso", -8.0)
	var lati := {}
	for n in mie():
		lati[n["lato"]] = true
	var l: String = da_fare[0]["lato"]
	if lati.size() > 1 and lato_ora != l + str(R.S["turno"]) + R.S["fase"]:
		lato_ora = l + str(R.S["turno"]) + R.S["fase"]
		pannello.visible = false
		sel = ""
		_segni()
		_velo("Tocca ai " + Regole.LATI[l], "Le manovre sono segrete: passa lo schermo e poi continua.", [["Continua", func(): _via_velo(); scegli(da_fare[0]["id"])]])
		return
	scegli(da_fare[0]["id"])

var _pan_prima := false
func _misura_forse() -> void:
	if _pan_prima != pannello.visible:
		_pan_prima = pannello.visible
		_misura(false)

func scegli(id: String) -> void:
	var n := R.nave(id)
	if n.is_empty() or regia.occupata() or not n["viva"]:
		return
	sel = id
	piano = ""
	turbo = false
	arrivi = []
	mira = {}
	mira_ordine = []
	if mia(n) and not fatte.has(id) and R.S["fase"] in ["manovra", "fuoco"]:
		if R.S["fase"] == "manovra":
			arrivi = R.piani(n)
			if n["dove"] == "tubo":
				piano = "AAA"
				turbo = true
		else:
			_mira_da(IA.fuoco(R, n))
		_dici("%s: %s" % [n["nome"], "registra la manovra" if R.S["fase"] == "manovra" else "dichiara il fuoco"])
	_pannello()
	_segni()
	_aggiorna_schede()

func _mira_da(o: Dictionary) -> void:
	mira = {}
	mira_ordine = []
	for t in o.get("tiri", []):
		var id: String = t["a"]
		if not mira.has(id):
			mira[id] = {"laser": 0, "siluro": 0}
			mira_ordine.append(id)
		mira[id][t["arma"]] += 1

func _pannello() -> void:
	for c in pan.get_children():
		pan.remove_child(c)
		c.queue_free()
	scheda = null
	var n := R.nave(sel)
	pannello.visible = not n.is_empty() and not tv
	_misura_forse()
	if n.is_empty():
		return
	var K: Dictionary = Regole.CLASSI[n["classe"]]
	var T: Dictionary = Regole.TIPI[n["mk"]]
	var h := HBoxContainer.new()
	pan.add_child(h)
	var tt := Tema.et(n["nome"].to_upper(), 32, Tema.lato(n["lato"]), Tema.titolo)
	tt.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(tt)
	h.add_child(Tema.et(K["nome"], 19, Tema.TENUE))
	pan.add_child(Tema.et(T["ruolo"].capitalize().substr(0, 1) + T["ruolo"].substr(1), 17, Tema.TENUE, null, 372))
	scheda = Scheda.new()
	pan.add_child(scheda)
	scheda.mostra(n)
	var guai := _guai(n)
	if not guai.is_empty():
		pan.add_child(Tema.et(", ".join(guai), 17, Tema.ROSSO, null, 372))
	if not mia(n) or fatte.has(sel):
		return
	if R.S["fase"] == "manovra":
		_pan_manovra(n)
	elif R.S["fase"] == "fuoco":
		_pan_fuoco(n)

func _guai(n: Dictionary) -> Array:
	var g := []
	for c in n["cond"]:
		match c["k"]:
			"sterzo": g.append(Regole.STERZO[int(c["v"])])
			"stab": g.append("stabilizzatore guasto: direzione a caso")
			"vel": g.append("velocità bloccata a %d movimenti" % int(c["v"]))
			"mezza": g.append("mezza velocità")
			"turbo": g.append("turbo guasto")
			"gd": g.append("mitragliere disturbato: spara a caso")
	if n.get("svenuto", 0):
		g.append("pilota svenuto: vola alla cieca")
	if n["lato"] == "C" and not Regole.cylon_ok(Regole.pilota_cylon(n)):
		g.append("pilota Cylon fuori uso: vola alla cieca")
	if n["aria"] >= 0:
		g.append("aria per %d turni: esci dal tavolo o atterra" % n["aria"])
	return g

func _costo() -> int:
	var t := 0
	for k in piano:
		t += Regole.MOSSE[k]
	return t

func _pan_manovra(n: Dictionary) -> void:
	var tubo: bool = n["dove"] == "tubo"
	var caso := Regole.a_caso(n)
	var mx := Regole.massimo(n, turbo or tubo)
	var vir := piano.length() - piano.count("A")
	if caso == "stab":
		pan.add_child(Tema.et("Lo stabilizzatore è guasto: scegli solo quanti movimenti, la direzione la decide il dado.", 18, Tema.TESTO, null, 372))
		var hh := HBoxContainer.new()
		pan.add_child(hh)
		for i in range(1, maxi(1, Regole.massimo(n, false)) + 1):
			var b := Tema.bott(str(i), func(): piano = "A".repeat(i); _pannello(); _segni(), 64, 56)
			b.toggle_mode = true
			b.button_pressed = piano.length() == i
			hh.add_child(b)
	else:
		var info := "Movimenti %d di %d   Virate %d di %d" % [_costo(), mx, vir, Regole.virate(n)]
		if tubo:
			info = "Decollo: tre movimenti dritti, poi fino a tre a scelta. " + info
		pan.add_child(Tema.et(info, 19, Tema.GIALLO, Tema.forte, 372))
		var gr := GridContainer.new()
		gr.columns = 3
		gr.add_theme_constant_override("h_separation", 10)
		gr.add_theme_constant_override("v_separation", 8)
		pan.add_child(gr)
		for k in ["S", "A", "D", "X", "", "Y"]:
			if k == "":
				var an := Tema.bott("Annulla", func():
					piano = piano.left(-1)
					if tubo and piano.length() < 3:
						piano = "AAA"
					_pannello(); _segni(), 110, 78)
				an.disabled = piano == "" or (tubo and piano.length() <= 3)
				gr.add_child(an)
				continue
			var b := Icona.new(k)
			b.custom_minimum_size.x = 110
			b.disabled = R.percorso(n, piano + k, turbo).is_empty() and not _prefisso(n, piano + k)
			b.tooltip_text = {"A": "Avanti", "S": "Virata dolce a sinistra", "D": "Virata dolce a destra", "X": "Virata stretta a sinistra", "Y": "Virata stretta a destra"}[k]
			b.pressed.connect(func(): Suoni.suona("clic"); piano += k; _pannello(); _segni())
			gr.add_child(b)
		if not tubo:
			var costo: int = Regole.TIPI[n["mk"]]["turbo"]
			var bb := Tema.bott("Turbo: fino a %d movimenti, %d di carburante" % [Regole.turbo_max(n), costo], func(): turbo = not turbo; piano = ""; _pannello(); _segni(), 372)
			bb.toggle_mode = true
			bb.button_pressed = turbo
			bb.disabled = not Regole.turbo_possibile(n)
			pan.add_child(bb)
	var hb := HBoxContainer.new()
	pan.add_child(hb)
	if tubo:
		hb.add_child(Tema.bott("Resta sul tubo", func(): piano = ""; turbo = false; _conferma(), 170, 60))
	var c := Tema.bott("Conferma", _conferma, 190, 60)
	c.disabled = R.percorso(n, piano, turbo or tubo).is_empty()
	hb.add_child(c)
	pan.add_child(Tema.et("Tocca anche un esagono acceso sulla mappa; toccalo ancora per cambiare la prua.", 16, Tema.TENUE, null, 372))

## Il piano può ancora crescere fino a diventare valido (es. con la velocità bloccata servono più movimenti).
func _prefisso(n: Dictionary, s: String) -> bool:
	for x in R.tutti_i_piani(n)["t" if turbo or n["dove"] == "tubo" else "n"]:
		if x.begins_with(s):
			return true
	return false

func _pan_fuoco(n: Dictionary) -> void:
	var nl := Regole.laser_ok(n)
	var ns := Regole.siluri_ok(n)
	var usati_l := 0
	var usati_s := 0
	for id in mira:
		usati_l += mira[id]["laser"]
		usati_s += mira[id]["siluro"]
	pan.add_child(Tema.et("Laser %d di %d" % [usati_l, nl] + ("   Siluri %d di %d" % [usati_s, ns] if ns > 0 else ""), 19, Tema.GIALLO, Tema.forte))
	var bs := R.bersagli(n)
	for b in bs.slice(0, 5):
		var id: String = b["id"]
		var div := mira_ordine.find(id)
		if div < 0:
			div = mira_ordine.size()
		var h := HBoxContainer.new()
		pan.add_child(h)
		var et := Tema.et("%s, a %d" % [b["nome"], b["dist"]], 18, Tema.TESTO, Tema.forte)
		et.custom_minimum_size.x = 150
		et.clip_text = true
		h.add_child(et)
		for a in (["laser", "siluro"] if ns > 0 else ["laser"]):
			var s: int = b[a] + (div if b[a] <= 12 else 0)
			var k: int = mira.get(id, {}).get(a, 0)
			var libero: int = (nl - usati_l) if a == "laser" else (ns - usati_s)
			var testo := "%s %s" % ["Laser" if a == "laser" else "Siluro", "no" if s > 12 else "%d%%" % roundi(Regole.prob(s) * 100)]
			if k > 0:
				testo += " x%d" % k
			var x := Tema.bott(testo, func(): _assegna(id, a, nl if a == "laser" else ns), 104, 48)
			x.add_theme_font_size_override("font_size", 18)
			x.toggle_mode = true
			x.button_pressed = k > 0
			x.disabled = s > 12 or ((nl if a == "laser" else ns) == 0) or (k == 0 and libero == 0)
			h.add_child(x)
	if bs.size() > 1:
		pan.add_child(Tema.et("Il secondo bersaglio costa +1, il terzo +2. I siluri si consumano.", 16, Tema.TENUE, null, 372))
	pan.add_child(Tema.bott("Fuoco" if not mira.is_empty() else "Non sparare", _conferma, 372, 60))

## Un tocco aggiunge un'arma su quel bersaglio; quando le armi sono finite, il tocco la toglie.
func _assegna(id: String, arma: String, tot: int) -> void:
	var usati := 0
	for x in mira:
		usati += mira[x][arma]
	if not mira.has(id):
		mira[id] = {"laser": 0, "siluro": 0}
		mira_ordine.append(id)
	if usati < tot:
		mira[id][arma] += 1
	else:
		mira[id][arma] = 0
	if mira[id]["laser"] + mira[id]["siluro"] == 0:
		mira.erase(id)
		mira_ordine.erase(id)
	_pannello()
	_segni()

func _ordine_fuoco() -> Dictionary:
	var tiri := []
	for id in mira_ordine:
		for a in ["laser", "siluro"]:
			for _i in mira[id][a]:
				tiri.append({"a": id, "arma": a})
	return {"tiri": tiri}

func _conferma() -> void:
	var n := R.nave(sel)
	var o: Dictionary = {"piano": piano, "turbo": turbo} if R.S["fase"] == "manovra" else _ordine_fuoco()
	if R.S["fase"] == "manovra" and not n.is_empty() and n["dove"] == "tubo":
		o["turbo"] = true
	var id := sel
	fatte[id] = true
	if ospite:
		rete.azione("ordine", {"t": R.S["turno"], "f": R.S["fase"], "nave": id, "o": o})
	else:
		ordini[id] = o
		_pubblica()
	_mostra_fase()

func _toccato(c: Vector2i) -> void:
	if regia.occupata() or velo:
		return
	var n := R.nave(sel)
	var attivo := not n.is_empty() and mia(n) and not fatte.has(sel)
	if attivo and R.S["fase"] == "manovra" and Regole.a_caso(n) == "":
		var qui := arrivi.filter(func(x): return x["c"] == c and x["piano"] != "")
		if not qui.is_empty():
			qui.sort_custom(func(a, b): return int(a["turbo"]) * 10 + a["piano"].length() < int(b["turbo"]) * 10 + b["piano"].length())
			var senza := qui.filter(func(x): return not x["turbo"])
			if not senza.is_empty() and (not turbo or n["dove"] == "tubo"):
				qui = senza
			var i := 0
			for j in qui.size():
				if qui[j]["piano"] == piano and qui[j]["turbo"] == turbo:
					i = (j + 1) % qui.size()
			piano = qui[i]["piano"]
			turbo = qui[i]["turbo"]
			_pannello()
			_segni()
			return
	if attivo and R.S["fase"] == "fuoco":
		for b in R.bersagli(n):
			var p := R.pos_di(b["id"])
			if p == c or (":B" in b["id"] and Regole.baia_in(R.madre_in(c), c) >= 0 and b["id"].ends_with(str(Regole.baia_in(R.madre_in(c), c)))):
				var a := "laser" if b["laser"] <= 12 and Regole.laser_ok(n) > 0 else "siluro"
				_assegna(b["id"], a, Regole.laser_ok(n) if a == "laser" else Regole.siluri_ok(n))
				return
	for x in R.vive():
		if Regole.pos(x) == c and x["dove"] != "hangar":
			scegli(x["id"])
			return

func _segni() -> void:
	var e := []
	var l := []
	var s := []
	var n := R.nave(sel)
	if not n.is_empty() and not regia.occupata() and n["viva"]:
		var col := Tema.lato(n["lato"])
		e.append({"c": Regole.pos(n), "col": Color(Tema.GIALLO, 0.85), "pieno": false})
		if mia(n) and not fatte.has(sel) and R.S["fase"] == "manovra":
			var visti := {}
			for x in arrivi:
				if x["piano"] == "" or x["fuori"]:
					continue
				var k: Vector2i = x["c"]
				if x.get("schianto", false):
					if not visti.has(k):
						visti[k] = 2
				elif not x["turbo"]:
					visti[k] = 0
				elif not visti.has(k) or visti[k] == 2:
					visti[k] = 1
			for c in visti:
				e.append({"c": c, "col": [Color(col, 0.22), Color(Tema.GIALLO, 0.1), Color(Tema.ROSSO, 0.25)][visti[c]]})
			var via := R.percorso(n, piano, turbo or n["dove"] == "tubo") if piano != "" else []
			for i in range(1, via.size()):
				l.append([Hex.centro(Vector2i(via[i - 1][0], via[i - 1][1])), Hex.centro(Vector2i(via[i][0], via[i][1])), Color(Tema.GIALLO, 0.9)])
			if via.size() > 1 and Regole.a_caso(n) == "":
				s.append({"c": Vector2i(via[-1][0], via[-1][1]), "p": via[-1][2], "classe": n["classe"], "lato": n["lato"]})
		elif mia(n) and not fatte.has(sel) and R.S["fase"] == "fuoco":
			# l'arco di tiro, poi i bersagli
			for dd in range(1, 12):
				for lat in [-1, 0, 1]:
					var c: Vector2i = Regole.pos(n) + Hex.DIR[n["prua"]] * dd + (Vector2i.ZERO if lat == 0 else Hex.DIR[posmod(n["prua"] + lat, 6)])
					if Regole.dentro(c) and Hex.distanza(c, Regole.pos(n)) <= Regole.TIPI[n["mk"]]["gitt_l"]:
						e.append({"c": c, "col": Color(Tema.ROSSO, 0.06)})
			for b in R.bersagli(n):
				var p := R.pos_di(b["id"])
				var scelto: bool = mira.has(b["id"])
				e.append({"c": p, "col": Color(Tema.ROSSO, 0.55 if scelto else 0.22)})
				if scelto:
					l.append([Hex.centro(Regole.pos(n)), Hex.centro(p), Color(Tema.ROSSO, 0.85)])
	mondo.segna(e, l, s)
	tavolo.segna(e, l, s)

func _dici(t: String) -> void:
	stato_l.text = t

# ------------------------------------------------------------ rete
func _pubblica() -> void:
	if ospite or rete.codice == "":
		return
	seq += 1
	var b := {}
	var p := {}
	for n in R.vive():
		if n["ctrl"] != "remoto":
			continue
		if R.S["fase"] == "fuoco":
			b[n["id"]] = R.bersagli(n) if _serve(n) else []
		elif R.S["fase"] == "manovra" and _serve(n):
			p[n["id"]] = R.tutti_i_piani(n)
	rete.stato({"seq": seq, "S": R.S, "fatte": fatte.keys(), "bers": b, "piani": p})

func _evento(e: Dictionary) -> void:
	match e.get("e"):
		"azione":
			if ospite:
				return
			if regia.occupata():
				coda_azioni.append(e)
				return
			var a = JSON.parse_string(str(e["p"]))
			if not a is Dictionary:
				return
			a = Regole.interi(a)
			var n := R.nave(str(a.get("nave", "")))
			if n.is_empty() or not n["viva"] or n["uid"] != e["uid"] or a.get("t") != R.S["turno"] or a.get("f") != R.S["fase"] or fatte.has(n["id"]) or not a.get("o") is Dictionary:
				return
			ordini[n["id"]] = a["o"]
			fatte[n["id"]] = true
			_aggiorna_schede()
			_pubblica()
			if sel == "":
				_mostra_fase()
		"entra":
			if not ospite:
				for n in R.S["navi"]:   # chi si ricollega con lo stesso nome riprende i suoi caccia
					if n["ctrl"] == "remoto" and n["gioc"] == e.get("nome", ""):
						n["uid"] = e["uid"]
				_pubblica()
		"stato":
			if ospite:
				var j = JSON.parse_string(e["j"])
				if j is Dictionary:
					j = Regole.interi(j)
					if regia.occupata():
						in_attesa = j
					else:
						_ricevi(j)

func _ricevi(j: Dictionary) -> void:
	if not j.has("S"):
		return
	var prima: int = R.S["storia"].size()
	var pf: String = R.S["fase"]
	var nuovo: Dictionary = j["S"]
	if nuovo["storia"].size() < prima:
		return
	R.S = nuovo
	Regole.usa(nuovo)
	fatte = {}
	for k in j["fatte"]:
		fatte[k] = true
	pannello.visible = false
	if nuovo["storia"].size() > prima:
		regia.manovra()
		_dici("Tutti i caccia si muovono insieme")
		if nuovo["fase"] != "fuoco":
			in_attesa = j
	elif pf == "fuoco" and nuovo["fase"] != "fuoco" and not nuovo["storia"][-1]["colpi"].is_empty():
		_racconta()
		regia.fuoco()
	else:
		var s := sel
		var tengo: bool = s != "" and not fatte.has(s) and pf == nuovo["fase"]
		if tengo:
			pannello.visible = true
			_aggiorna_schede()
		else:
			regia.imposta(R)
			_mostra_fase()

func _salva() -> void:
	var t := JSON.stringify({"S": R.S, "livello": livello}) if R.S["fase"] != "fine" else ""
	rete.salva("battlestar_partita", t)
	rete.salva_remoto(t)

# ------------------------------------------------------------ riquadri
func _via_velo() -> void:
	if velo:
		velo.queue_free()
		velo = null

func _velo(titolo: String, testo: String, bott: Array, extra: Control = null) -> void:
	_via_velo()
	velo = Riquadro.new(titolo, testo, bott, extra)
	add_child(velo)

func _mostra_qr() -> void:
	_velo("Entra col telefono", "Inquadra il codice, oppure apri la pagina dei telefoni e scrivi " + rete.codice + ".", [["Chiudi", _via_velo]], Riquadro.qr(rete))

func _chiedi_uscita() -> void:
	_velo("Tornare al menu?", "La partita resta salvata: la riprendi con «Continua».", [["Resta", _via_velo], ["Esci", func(): uscita.emit()]])

func _fine() -> void:
	pannello.visible = false
	var v: String = R.S["vincitore"]
	var righe := []
	for n in R.S["navi"]:
		if n["abbatt"]:
			righe.append("%s %d" % [n["nome"], n["abbatt"]])
	var titolo: String = "Pareggio" if v == "P" else "Vincono i " + Regole.LATI[v]
	_velo(titolo, "%s, al turno %d.%s" % [str(R.S["motivo"]).capitalize().substr(0, 1) + str(R.S["motivo"]).substr(1), R.S["turno"], "\nAbbattimenti: " + ", ".join(righe) if righe else ""],
		[["Rivedi la battaglia", _replay], ["Menu", func(): uscita.emit()]])

func _replay() -> void:
	_via_velo()
	mondo.segna([], [])
	tavolo.segna([], [])
	turno_l.text = "REPLAY"
	_dici("Tutta la battaglia, senza soste")
	diario.text = ""
	regia.avvia_replay()
	_aggiorna_schede()
