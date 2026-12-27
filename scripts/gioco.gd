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
var boost := false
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
var col_l: VBoxContainer
var col_c: VBoxContainer
var pannello: PanelContainer
var pan: VBoxContainer
var velo: Control
var diario: Label
var in_attesa := {}      # stato ricevuto mentre un'animazione è in corso
var occhio := {}
var coda_azioni := []   # ordini arrivati mentre qui si guarda ancora l'animazione

func avvia(m: Mondo, r: Rete, stato: Dictionary, opz := {}) -> void:
	mondo = m
	rete = r
	R.S = stato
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
	tavolo.imposta_mappa(1 if stato.get("attaccante", "L") == "L" and stato.get("modo") == "assalto" else 0)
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

func _misura() -> void:
	var dx := 400.0 if pannello.visible else 30.0
	tavolo.margini = Rect2(300, 84, size.x - 300 - dx, size.y - 84 - 64)
	tavolo.inquadra()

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
	alto.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.LINEA, 0, 0, 10))
	var h := HBoxContainer.new()
	alto.add_child(h)
	turno_l = Tema.et("", 32, Tema.GIALLO, Tema.titolo)
	turno_l.custom_minimum_size.x = 270
	h.add_child(turno_l)
	stato_l = Tema.et("", 25, Tema.TESTO, Tema.forte)
	stato_l.size_flags_horizontal = SIZE_EXPAND_FILL
	stato_l.clip_text = true
	stato_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(stato_l)
	h.add_child(Tema.bott("Vista 2D / 3D", func(): _vista(not vista2d), 170, 46))
	var sfondo := OptionButton.new()
	sfondo.custom_minimum_size = Vector2(180, 46)
	sfondo.add_theme_font_size_override("font_size", 20)
	for nome in MappaScansione.NOMI:
		sfondo.add_item("Mappa: " + nome)
	sfondo.select(tavolo.mappa)
	sfondo.item_selected.connect(func(i):
		tavolo.imposta_mappa(i)
		_vista(true))
	h.add_child(sfondo)
	h.add_child(Tema.bott("Scheda", _mostra_scheda, 110, 46))
	h.add_child(Tema.bott("Inquadra", func(): mondo.inquadra(); tavolo.inquadra(), 120, 46))
	if rete.codice != "" and not ospite:
		h.add_child(Tema.bott("Codice QR", _mostra_qr, 130, 46))
	h.add_child(Tema.bott("Menu", _chiedi_uscita, 100, 46))
	var fondo := PanelContainer.new()
	add_child(fondo)
	fondo.position = Vector2(8, 80)
	fondo.add_theme_stylebox_override("panel", Tema.box(Color(0.03, 0.07, 0.085, 0.9), Tema.LINEA, 2, 12, 9))
	var sin := VBoxContainer.new()
	sin.add_theme_constant_override("separation", 7)
	fondo.add_child(sin)
	sin.custom_minimum_size.x = 272
	sin.mouse_filter = MOUSE_FILTER_IGNORE
	for l in ["L", "C"]:
		sin.add_child(Tema.et(Regole.LATI[l].to_upper(), 24, Tema.lato(l), Tema.titolo))
		for m in R.S["madri"]:
			if m["lato"] == l:
				var c := Tema.et("", 18, Tema.TESTO)
				sin.add_child(c)
				schede[m["id"]] = c
		for n in R.S["navi"]:
			if n["lato"] == l:
				var s := Schedina.new()
				s.id = n["id"]
				s.g = self
				sin.add_child(s)
				schede[n["id"]] = s
	pannello = PanelContainer.new()
	add_child(pannello)
	pannello.anchor_left = 1
	pannello.anchor_right = 1
	pannello.offset_left = -386
	pannello.offset_right = -14
	pannello.offset_top = 84
	pan = VBoxContainer.new()
	pan.custom_minimum_size.x = 340
	pannello.add_child(pan)
	pannello.visible = false
	var basso := PanelContainer.new()
	add_child(basso)
	basso.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	basso.offset_top = -48
	basso.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.LINEA, 0, 0, 8))
	diario = Tema.et("", 20, Tema.TENUE)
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
					schede[id].text = "Nuclei %s   Torrette %s" % [_pv3(id + ":N"), _pv3(id + ":T")]

func _pv3(b: String) -> String:
	return "%d %d %d" % [regia.pv.get(b + "0", 0), regia.pv.get(b + "1", 0), regia.pv.get(b + "2", 0)]

class Schedina extends Control:
	var id := ""
	var g: Gioco
	func _init() -> void:
		custom_minimum_size = Vector2(272, 62)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			g.scegli(id)
			accept_event()
	func _draw() -> void:
		var n := g.R.nave(id)
		if n.is_empty():
			return
		var c := Tema.lato(n["lato"])
		var K: Dictionary = Regole.CLASSI[n["classe"]]
		var pv: int = g.regia.pv.get(id, n["pv"])
		var viva: bool = not g.regia.caduti.has(id)
		draw_style_box(Tema.box(Color(c.darkened(0.7), 0.95) if g.sel == id else Tema.PANN, c if g.sel == id else Tema.LINEA, 2, 9, 0), Rect2(Vector2.ZERO, size))
		draw_texture_rect(Tavolo.pedina(n["classe"]), Rect2(4, 5, 52, 52), false, Color.WHITE if viva else Color(1, 1, 1, 0.2))
		draw_string(Tema.forte, Vector2(62, 22), n["nome"], 0, 128, 19, Tema.TESTO if viva else Tema.TENUE)
		var chi: String = "distrutta" if not viva else n["gioc"] if n["ctrl"] == "remoto" else "computer" if n["ctrl"] == "ia" else "tu"
		draw_string(Tema.testo, Vector2(190, 21), chi, HORIZONTAL_ALIGNMENT_RIGHT, 74, 16, Tema.TENUE)
		if viva:
			for i in K["scafo"]:
				draw_rect(Rect2(62 + i * 11, 30, 9, 9), (c if pv > K["scafo"] * 0.45 else Tema.ROSSO) if i < pv else Color("1b2d33"))
			draw_string(Tema.testo, Vector2(62, 56), "calore %d   missili %d" % [n["calore"], n["miss"]], 0, 150, 16, Tema.ROSSO if n["calore"] > 7 else Tema.TENUE)
			if g.fatte.has(id):
				draw_string(Tema.forte, Vector2(204, 56), "pronta", HORIZONTAL_ALIGNMENT_RIGHT, 60, 16, Tema.GIALLO)

# ------------------------------------------------------------ fasi
func mia(n: Dictionary) -> bool:
	if auto or tv:
		return false
	if ospite:
		return n["ctrl"] == "remoto" and n["uid"] == rete.uid
	return n["ctrl"] == "locale"

func mie() -> Array:
	return R.vive().filter(mia)

func _serve(n: Dictionary) -> bool:
	return R.S["fase"] == "manovra" or not R.bersagli(n).is_empty()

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
			boost = x["boost"]
		print("ROBOT ", R.S["turno"], R.S["fase"])
		_conferma()
	if ospite or regia.occupata():
		return
	if not attesa_ia.is_empty():
		var n := R.nave(attesa_ia.pop_back())
		if not n.is_empty() and n["viva"]:
			ordini[n["id"]] = IA.manovra(R, n, livello, R.rng) if R.S["fase"] == "manovra" else IA.fuoco(R, n, livello)
			fatte[n["id"]] = true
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
		_dici("Tutte le navi si muovono insieme")
	elif R.S["fase"] == "fuoco":
		var c := 0
		R.risolvi_fuoco(o)
		c = R.S["storia"][-1]["colpi"].size()
		_pubblica()
		_racconta()
		if c == 0 and not R.S["storia"][-1].has("madre"):
			_dopo_animazione()
		else:
			regia.fuoco()
			_dici("Fuoco simultaneo")

func _racconta() -> void:
	var t := []
	var ok := 0
	for c in R.S["storia"][-1]["colpi"]:
		ok += c["ok"]
		if c["ok"]:
			if c.get("giu", 0):
				t.push_front("%s abbatte %s" % [_nome(c["da"]), _nome(c["a"])])
			else:
				t.append("%s colpisce %s (%s%d)" % [_nome(c["da"]), _nome(c["a"]), c.get("sez", "") + ", " if c.get("sez", "") != "" else "", c.get("danno", 0)])
	var tot: int = R.S["storia"][-1]["colpi"].size()
	diario.text = "Nessuno spara in questo turno" if tot == 0 else (("Un colpo, a vuoto" if tot == 1 else "%d colpi, nessuno a segno" % tot) if t.is_empty() else ("Un colpo a segno:   " if tot == 1 else "%d colpi, %d a segno:   " % [tot, ok]) + "   /   ".join(t.slice(0, 4)))

func _nome(id: String) -> String:
	if ":" in id:
		return ("il nucleo " if ":N" in id else "la torretta ") + str(int(id.right(1)) + 1)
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
	turno_l.text = "TURNO %d / %s" % [R.S["turno"], {"manovra": "MANOVRA", "fuoco": "FUOCO", "fine": "FINE"}[R.S["fase"]]]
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
		_dici("In attesa di " + ", ".join(chi) if not chi.is_empty() else "Le altre navi stanno decidendo")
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
		_velo("Tocca a: " + Regole.LATI[l], "Le mosse sono segrete: passa lo schermo e poi continua.", [["Continua", func(): _via_velo(); scegli(da_fare[0]["id"])]])
		return
	scegli(da_fare[0]["id"])

var _pan_prima := false
func _misura_forse() -> void:
	if _pan_prima != pannello.visible:
		_pan_prima = pannello.visible
		_misura()

func scegli(id: String) -> void:
	var n := R.nave(id)
	if n.is_empty() or regia.occupata() or not n["viva"]:
		return
	sel = id
	piano = ""
	boost = false
	arrivi = []
	if mia(n) and not fatte.has(id) and R.S["fase"] in ["manovra", "fuoco"]:
		if R.S["fase"] == "manovra":
			arrivi = R.piani(n)
		else:
			occhio = IA.fuoco(R, n)
		_dici("%s: %s" % [n["nome"], "programma la manovra" if R.S["fase"] == "manovra" else "scegli i bersagli"])
	_pannello()
	_segni()
	_aggiorna_schede()

func _pannello() -> void:
	for c in pan.get_children():
		pan.remove_child(c)
		c.queue_free()
	var n := R.nave(sel)
	pannello.visible = not n.is_empty() and not tv
	_misura_forse()
	if n.is_empty():
		return
	var K: Dictionary = Regole.CLASSI[n["classe"]]
	pan.add_child(Tema.et(n["nome"].to_upper(), 34, Tema.lato(n["lato"]), Tema.titolo))
	pan.add_child(Tema.et("%s, %s" % [K["nome"], K["ruolo"]], 19, Tema.TENUE))
	var guai := []
	for x in [["motori", "motori -%d"], ["armi", "laser -%d"], ["sensori", "mira +%d"]]:
		if n[x[0]]:
			guai.append(x[1] % n[x[0]])
	if n["stordito"]:
		guai.append("pilota stordito: niente boost")
	if n["lato"] == "C":
		guai.append("Centurioni %d di 3" % n["menti"])
	elif n["sangue"]:
		guai.append("sangue freddo pronto")
	pan.add_child(Tema.et("Scafo %d di %d    Calore %d di 10    Missili %d" % [n["pv"], K["scafo"], n["calore"], n["miss"]], 19))
	pan.add_child(Tema.et(", ".join(guai) if guai else "nessun danno ai sistemi", 18, Tema.ROSSO if n["motori"] + n["armi"] + n["sensori"] else Tema.TENUE, null, 340))
	if not mia(n) or fatte.has(sel):
		return
	if R.S["fase"] == "manovra":
		_pan_manovra(n)
	elif R.S["fase"] == "fuoco":
		_pan_fuoco(n)
	else:
		return

func _resto(n: Dictionary) -> int:
	var t := Regole.spinta(n, boost)
	for k in piano:
		t -= Regole.MOSSE.get(k, 9)
	return maxi(0, t)

func _pan_manovra(n: Dictionary) -> void:
	pan.add_child(Tema.et("Spinta rimasta: %d" % _resto(n), 24, Tema.GIALLO, Tema.forte))
	var gr := GridContainer.new()
	gr.columns = 3
	gr.add_theme_constant_override("h_separation", 12)
	gr.add_theme_constant_override("v_separation", 10)
	pan.add_child(gr)
	for k in ["S", "A", "D", "X", "V", "Y", "L", "", "R"]:
		if k == "":
			gr.add_child(Control.new())
			continue
		var b := Icona.new(k)
		b.custom_minimum_size.x = 105
		b.disabled = R.percorso(n, piano + k, boost).is_empty()
		b.tooltip_text = {"A": "Avanti", "S": "Virata a sinistra", "D": "Virata a destra", "X": "Virata stretta a sinistra", "Y": "Virata stretta a destra", "L": "Scivolata a sinistra", "R": "Scivolata a destra", "V": "Ribaltamento"}[k]
		b.pressed.connect(func(): Suoni.suona("clic"); piano += k; _pannello(); _segni())
		gr.add_child(b)
	var bb := Tema.bott("Boost: +2 spinta, +3 calore", func(): boost = not boost; piano = ""; _pannello(); _segni(), 340)
	bb.toggle_mode = true
	bb.button_pressed = boost
	bb.disabled = not Regole.puo_boost(n)
	pan.add_child(bb)
	if n["approdo"]:
		pan.add_child(Tema.bott("Resta nell'hangar e ripara", func(): piano = "H"; boost = false; _conferma(), 340))
	var h := HBoxContainer.new()
	pan.add_child(h)
	h.add_child(Tema.bott("Annulla", func(): piano = piano.left(-1); _pannello(); _segni(), 130, 60))
	var c := Tema.bott("Conferma", _conferma, 200, 60)
	c.disabled = piano == ""
	h.add_child(c)
	pan.add_child(Tema.et("Tocca anche un esagono acceso sulla mappa; toccalo di nuovo per cambiare prua.", 17, Tema.TENUE, null, 340))

func _pan_fuoco(n: Dictionary) -> void:
	for b in R.bersagli(n).slice(0, 5):
		pan.add_child(Tema.et("%s, distanza %d" % [b["nome"], b["dist"]], 21, Tema.TESTO, Tema.forte))
		var h := HBoxContainer.new()
		pan.add_child(h)
		for a in ["laser", "missile"]:
			var s: int = b[a]
			var x := Tema.bott("%s %s" % [a.capitalize(), "no" if s > 12 else "%d%%" % roundi(Regole.prob(s) * 100)], func(): occhio[a] = "" if occhio[a] == b["id"] else b["id"]; _pannello(); _segni(), 165)
			x.toggle_mode = true
			x.disabled = s > 12
			x.button_pressed = occhio.get(a, "") == b["id"]
			h.add_child(x)
	pan.add_child(Tema.et("Il laser scalda di 1. I missili si consumano e sulle navi vogliono l'aggancio del turno prima.", 17, Tema.TENUE, null, 340))
	pan.add_child(Tema.bott("Fuoco" if occhio["laser"] + occhio["missile"] != "" else "Non sparare", _conferma, 340, 60))

func _conferma() -> void:
	var o: Dictionary = {"piano": piano, "boost": boost} if R.S["fase"] == "manovra" else occhio.duplicate()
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
	if attivo and R.S["fase"] == "manovra":
		var qui := arrivi.filter(func(x): return x["c"] == c and x["piano"] != "H" and x["piano"] != "V")
		if not qui.is_empty():
			qui.sort_custom(func(a, b): return int(a["boost"]) * 10 + a["piano"].length() < int(b["boost"]) * 10 + b["piano"].length())
			var senza := qui.filter(func(x): return not x["boost"])
			if not senza.is_empty():
				qui = senza
			var i := 0
			for j in qui.size():
				if qui[j]["piano"] == piano:
					i = (j + 1) % qui.size()
			piano = qui[i]["piano"]
			boost = qui[i]["boost"]
			_pannello()
			_segni()
			return
	if attivo and R.S["fase"] == "fuoco":
		for b in R.bersagli(n):
			var p := Regole.pos(R.parte(b["id"])) if ":" in b["id"] else Regole.pos(R.nave(b["id"]))
			if p == c:
				var a := "laser" if b["laser"] <= 12 else "missile"
				occhio[a] = "" if occhio[a] == b["id"] else b["id"]
				_pannello()
				_segni()
				return
	for x in R.vive():
		if Regole.pos(x) == c:
			scegli(x["id"])
			return

func _segni() -> void:
	var e := []
	var l := []
	var s := []
	var n := R.nave(sel)
	if not n.is_empty() and not regia.occupata():
		var col := Tema.lato(n["lato"])
		e.append({"c": Regole.pos(n), "col": Color(Tema.GIALLO, 0.8), "pieno": false})
		if mia(n) and not fatte.has(sel) and R.S["fase"] == "manovra":
			var visti := {}
			for x in arrivi:
				if x["piano"] not in ["V", "H"] and not visti.get(x["c"], false):
					visti[x["c"]] = not x["boost"]
			for c in visti:
				e.append({"c": c, "col": Color(col, 0.2) if visti[c] else Color(Tema.GIALLO, 0.09)})
			var via := R.percorso(n, piano, boost) if piano != "" else []
			for i in range(1, via.size()):
				l.append([Hex.centro(Vector2i(via[i - 1][0], via[i - 1][1])), Hex.centro(Vector2i(via[i][0], via[i][1])), Color(Tema.GIALLO, 0.9)])
			if via.size() > 1:
				s.append({"c": Vector2i(via[-1][0], via[-1][1]), "p": via[-1][2], "classe": n["classe"], "lato": n["lato"]})
		elif mia(n) and not fatte.has(sel) and R.S["fase"] == "fuoco":
			for b in R.bersagli(n):
				var p := Regole.pos(R.parte(b["id"])) if ":" in b["id"] else Regole.pos(R.nave(b["id"]))
				var scelto: bool = b["id"] in [occhio["laser"], occhio["missile"]]
				e.append({"c": p, "col": Color(Tema.ROSSO, 0.5 if scelto else 0.18)})
				if scelto:
					l.append([Hex.centro(Regole.pos(n)), Hex.centro(p), Color(Tema.ROSSO, 0.8)])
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
	if R.S["fase"] == "fuoco":
		for n in R.vive():
			b[n["id"]] = R.bersagli(n)
	rete.stato({"seq": seq, "S": R.S, "fatte": fatte.keys(), "bers": b})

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
				for n in R.S["navi"]:   # chi si ricollega con lo stesso nome riprende le sue navi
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
	fatte = {}
	for k in j["fatte"]:
		fatte[k] = true
	pannello.visible = false
	if nuovo["storia"].size() > prima:
		regia.manovra()
		_dici("Tutte le navi si muovono insieme")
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
	rete.salva("orlonero_partita", t)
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

## La scheda di volo stampata del lato che sta giocando.
func _mostra_scheda(lato := "") -> void:
	if lato == "":
		var n := R.nave(sel) if sel != "" else {}
		lato = n.get("lato", "L")
	var foglio := TextureRect.new()
	foglio.texture = load("res://assets/schede/%s.webp" % ("viper" if lato == "L" else "raider"))
	foglio.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foglio.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foglio.custom_minimum_size = Vector2(500, 620)
	_velo("Scheda di volo " + ("Viper" if lato == "L" else "Cylon Raider"), "", [["Viper", _mostra_scheda.bind("L")], ["Raider", _mostra_scheda.bind("C")], ["Chiudi", _via_velo]], foglio)

func _chiedi_uscita() -> void:
	_velo("Tornare al menu?", "La partita resta salvata: la riprendi con «Continua».", [["Resta", _via_velo], ["Esci", func(): uscita.emit()]])

func _fine() -> void:
	pannello.visible = false
	var v: String = R.S["vincitore"]
	var righe := []
	for n in R.S["navi"]:
		if n["abbatt"]:
			righe.append("%s: %d" % [n["nome"], n["abbatt"]])
	_velo("Pareggio" if v == "P" else "Vincono i " + Regole.LATI[v], "%s, al turno %d.%s" % [str(R.S["motivo"]).capitalize().substr(0, 1) + str(R.S["motivo"]).substr(1), R.S["turno"], "\nAbbattimenti: " + ", ".join(righe) if righe else ""],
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
