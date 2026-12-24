class_name Menu
extends Control
## Menu: modo, squadriglie, comandi, stanza online, regole.
const MODI := [["duello", "Duello", "Caccia contro caccia nello spazio aperto"], ["assalto", "Assalto", "La Lega attacca la Guglia del Coro"], ["difesa", "Difesa", "Il Coro assalta il Cantiere della Lega"], ["guerra", "Guerra dell'Orlo", "Due navi madri, hangar e riparazioni"]]
var main
var modo := "duello"
var navi := [{"lato": "L", "classe": "maglio", "ctrl": "locale"}, {"lato": "L", "classe": "cesello", "ctrl": "ia"}, {"lato": "C", "classe": "canone", "ctrl": "ia"}, {"lato": "C", "classe": "eco", "ctrl": "ia"}]
var rocce := 10
var livello := 1
var gente := {}       # uid -> nome
var stanza := false
var corpo: VBoxContainer
var velo: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	main.rete.evento.connect(_evento)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for x in ["left", "right"]:
		m.add_theme_constant_override("margin_" + x, 56)
	m.add_theme_constant_override("margin_top", 26)
	m.add_theme_constant_override("margin_bottom", 26)
	add_child(m)
	corpo = VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 16)
	m.add_child(corpo)
	disegna()

func _exit_tree() -> void:
	main.rete.evento.disconnect(_evento)

func disegna() -> void:
	for c in corpo.get_children():
		corpo.remove_child(c)
		c.queue_free()
	var h := HBoxContainer.new()
	corpo.add_child(h)
	var tt := Tema.et("ORLO NERO", 104, Tema.LEGA, Tema.titolo)
	h.add_child(tt)
	var st := Tema.et("Manovre segrete, fuoco simultaneo,\nnavi madri ai margini del buio", 25, Tema.TESTO)
	st.size_flags_horizontal = SIZE_EXPAND_FILL
	st.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(st)
	var gd := HBoxContainer.new()
	gd.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(gd)
	if main.rete.carica("orlonero_partita") != "":
		gd.add_child(Tema.bott("Continua", _continua, 150, 58))
	gd.add_child(Tema.bott("Come si gioca", _regole, 180, 58))
	gd.add_child(Tema.bott("Scansioni", func(): Scansioni.apri(self), 145, 58))
	if main.rete.web:
		gd.add_child(Tema.bott("Entra in una stanza", _entra, 230, 58))
		gd.add_child(Tema.bott("Schermo intero", func(): main.rete.schermo_intero(), 180, 58))
	var hm := HBoxContainer.new()
	corpo.add_child(hm)
	for x in MODI:
		var b := Tema.bott(x[1] + "\n" + x[2], func(): modo = x[0]; disegna(), 0, 88)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = modo == x[0]
		hm.add_child(b)
	var sq := HBoxContainer.new()
	sq.add_theme_constant_override("separation", 20)
	sq.size_flags_vertical = SIZE_EXPAND_FILL
	corpo.add_child(sq)
	for l in ["L", "C"]:
		sq.add_child(_squadra(l))
	if stanza:
		sq.add_child(_stanza())
	var b := HBoxContainer.new()
	corpo.add_child(b)
	b.add_child(Tema.bott("Campi di rocce: %d" % rocce, func(): rocce = {0: 6, 6: 10, 10: 16, 16: 24, 24: 0}[rocce]; disegna(), 230, 66))
	b.add_child(Tema.bott("Computer: " + ["recluta", "veterano", "asso"][livello], func(): livello = (livello + 1) % 3; disegna(), 250, 66))
	if main.rete.web and not stanza:
		b.add_child(Tema.bott("Apri stanza: telefoni e online", func(): stanza = true; main.rete.avvia(); disegna(), 330, 66))
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_child(sp)
	var v := Tema.bott("Si parte", _parti, 320, 66)
	v.add_theme_font_override("font", Tema.titolo)
	v.add_theme_font_size_override("font_size", 40)
	v.add_theme_stylebox_override("normal", Tema.box(Color("a8500f"), Tema.GIALLO, 3, 14, 10))
	b.add_child(v)

func _squadra(l: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.lato(l), 2, 18, 20))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(Tema.et(Regole.LATI[l].to_upper(), 38, Tema.lato(l), Tema.titolo))
	v.add_child(Tema.et("Minatori diventati piloti: una volta a partita ritirano un laser mancato di poco." if l == "L" else "Tre menti per nave: persa la terza, la nave si spegne.", 19, Tema.TENUE, null, 420))
	var mie := navi.filter(func(n): return n["lato"] == l)
	for n in mie:
		var h := HBoxContainer.new()
		v.add_child(h)
		var t := TextureRect.new()
		t.texture = Tavolo.pedina(n["classe"])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(100, 100)
		h.add_child(t)
		var K: Dictionary = Regole.CLASSI[n["classe"]]
		var cl := Regole.CLASSI.keys().filter(func(k): return Regole.CLASSI[k]["lato"] == l)
		var b := Tema.bott("%s: scafo %d, spinta %d\nlaser %d, missili %d" % [K["nome"], K["scafo"], K["spinta"], K["laser"], K["missili"]], func(): n["classe"] = cl[(cl.find(n["classe"]) + 1) % 3]; disegna(), 260, 100)
		b.add_theme_font_size_override("font_size", 22)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(b)
		var chi: String = {"locale": "Tu", "ia": "Computer"}.get(n["ctrl"], gente.get(n["ctrl"], "Computer"))
		var c := Tema.bott(chi, _cambia.bind(n), 150, 100)
		c.clip_text = true
		h.add_child(c)
	var h := HBoxContainer.new()
	v.add_child(h)
	var piu := Tema.bott("Aggiungi nave", func(): navi.append({"lato": l, "classe": "maglio" if l == "L" else "canone", "ctrl": "ia"}); disegna(), 170, 46)
	piu.disabled = mie.size() >= 4
	h.add_child(piu)
	var men := Tema.bott("Togli nave", func(): navi.erase(mie[-1]); disegna(), 140, 46)
	men.disabled = mie.size() <= 1
	h.add_child(men)
	return p

func _cambia(n: Dictionary) -> void:
	var o := ["ia", "locale"] + gente.keys()
	n["ctrl"] = o[(o.find(n["ctrl"]) + 1) % o.size()]
	disegna()

func _stanza() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.GIALLO, 2, 18, 20))
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(Tema.et("STANZA " + main.rete.codice if main.rete.codice != "" else "APRO LA STANZA", 38, Tema.GIALLO, Tema.titolo))
	if main.rete.codice != "":
		v.add_child(Riquadro.qr(main.rete, 270))
		v.add_child(Tema.et("Inquadra col telefono. Chi ha un computer usa «Entra in una stanza».", 19, Tema.TESTO, null, 300))
		v.add_child(Tema.et("A bordo: " + (", ".join(gente.values()) if gente else "ancora nessuno"), 21, Tema.LEGA, Tema.forte, 300))
	return p

func _evento(e: Dictionary) -> void:
	match e.get("e"):
		"stanza":
			print("STANZA ", e["codice"])
			disegna()
		"entra":
			if not gente.has(e["uid"]):
				# il nuovo arrivato prende la prima nave del computer, dal lato con meno persone
				var lib := navi.filter(func(n): return n["ctrl"] == "ia")
				var um := func(l): return navi.filter(func(n): return n["lato"] == l and n["ctrl"] != "ia").size()
				lib.sort_custom(func(a, b): return um.call(a["lato"]) < um.call(b["lato"]))
				if not lib.is_empty():
					lib[0]["ctrl"] = e["uid"]
			gente[e["uid"]] = e.get("nome", "Pilota")
			disegna()
		"esce":
			gente.erase(e["uid"])
			for n in navi:
				if n["ctrl"] == e["uid"]:
					n["ctrl"] = "ia"
			disegna()
		"dentro":
			_apri("Sei a bordo", "Stanza %s. La battaglia comincia quando chi ospita preme «Si parte»." % e["codice"], [["Esci", func(): main.rete.chiudi(); _chiudi()]])
		"errore":
			stanza = stanza and main.rete.codice != ""
			_apri("Collegamento non riuscito", str(e.get("msg", "")), [["Chiudi", _chiudi]])
		"stato":
			var j = JSON.parse_string(e["j"])
			if j is Dictionary and j.has("S"):
				j = Regole.interi(j)
				main.avvia(j["S"], {"ospite": true})

func _parti() -> void:
	var cfg := {"modo": "assalto" if modo == "difesa" else modo, "attaccante": "C" if modo == "difesa" else "L", "navi": [], "rocce": rocce, "seme": randi()}
	for n in navi:
		cfg["navi"].append({"lato": n["lato"], "classe": n["classe"], "ctrl": "remoto" if gente.has(n["ctrl"]) else n["ctrl"]})
	var R := Regole.new()
	R.nuova(cfg)
	var solo_tel := true
	for i in navi.size():
		if gente.has(navi[i]["ctrl"]):
			var c := 0
			for j in i:
				c += 1 if navi[j]["lato"] == navi[i]["lato"] else 0
			var n := R.nave(navi[i]["lato"] + str(c))
			n["uid"] = navi[i]["ctrl"]
			n["gioc"] = gente[navi[i]["ctrl"]]
		if navi[i]["ctrl"] == "locale":
			solo_tel = false
	main.avvia(R.S, {"livello": livello, "2d": solo_tel and stanza})

func _continua() -> void:
	var j = JSON.parse_string(main.rete.carica("orlonero_partita"))
	if j is Dictionary:
		j = Regole.interi(j)
		if main.rete.codice == "":
			for n in j["S"]["navi"]:   # senza stanza, le navi dei telefoni passano a chi è allo schermo
				if n["ctrl"] == "remoto":
					n["ctrl"] = "locale"
		main.avvia(j["S"], {"livello": j["livello"]})

func _entra() -> void:
	var v := HBoxContainer.new()
	var n := LineEdit.new()
	n.placeholder_text = "Il tuo nome"
	n.max_length = 16
	var c := LineEdit.new()
	c.placeholder_text = "Codice"
	c.max_length = 4
	for x in [n, c]:
		x.custom_minimum_size = Vector2(300, 60)
		v.add_child(x)
	_apri("Entra in una stanza", "Scrivi il tuo nome e le quattro lettere che vedi sullo schermo di chi ospita.", [["Chiudi", _chiudi], ["Entra", func(): main.rete.entra(c.text.to_upper(), n.text if n.text != "" else "Pilota")]], v)

func _apri(t: String, s: String, b: Array, extra: Control = null) -> void:
	_chiudi()
	velo = Riquadro.new(t, s, b, extra)
	add_child(velo)

func _chiudi() -> void:
	if velo:
		velo.queue_free()
		velo = null

func _regole() -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	g.add_theme_constant_override("v_separation", 14)
	for x in [
		["Manovra segreta", "Ogni nave ha punti spinta. Avanti e virata costano 1; virata stretta e scivolata 2. Tutti si muovono insieme."],
		["Ribaltamento", "Al posto di ogni altra mossa: mezzo giro sul posto. Scalda di 2."],
		["Boost e calore", "Il boost dà 2 spinta e 3 calore. Sopra 6 non si usa; oltre 10 lo scafo cede. Ogni turno ne smaltisci 2."],
		["Laser", "Linea stretta davanti, fino a 8 esagoni. Più vicino è meglio; in coda al nemico è molto meglio."],
		["Missili", "Arco largo, fino a 11 esagoni. Contro le navi serve l'aggancio: il nemico era davanti a te alla fine del turno prima."],
		["Danni", "Ogni colpo toglie scafo e può guastare motori, armi, sensori o cabina."],
		["Rocce", "Fermano il tiro. Chi le attraversa rischia l'urto, di più col boost."],
		["Navi madri", "Cadono se perdono i 3 nuclei. Le torrette sparano da sole. Chi finisce in un hangar amico può fermarsi, riparare e ricaricare."]]:
		var v := VBoxContainer.new()
		v.add_child(Tema.et(x[0], 25, Tema.GIALLO, Tema.forte))
		v.add_child(Tema.et(x[1], 20, Tema.TESTO, null, 560))
		g.add_child(v)
	_apri("Come si gioca", "Si programma in segreto, si vola insieme, si spara insieme.", [["Ho capito", _chiudi]], g)
