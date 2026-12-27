class_name Menu
extends Control
## Menu: gioco, squadriglie, comandi, stanza online, regole.
const MODI := [
	["duello", "C", "Duello tra caccia", "Un solo foglio di stelle, caccia contro caccia"],
	["attacco", "C", "Attacco alla Base Stella", "I Viper contro le torrette e le baie Cylon"],
	["attacco", "L", "Difesa del Galactica", "I Raider attaccano il Battlestar"],
	["campagna", "C", "Campagna", "Tre fogli, due navi base, decolli e atterraggi"]]
var main
var modo := 0
var navi := [{"lato": "L", "classe": "viper1", "ctrl": "locale"}, {"lato": "L", "classe": "viper2", "ctrl": "ia"}, {"lato": "C", "classe": "raider1", "ctrl": "ia"}, {"lato": "C", "classe": "raider2", "ctrl": "ia"}]
var asteroidi := 10
var livello := 1
var avanzate := false
var esperti := false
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
		m.add_theme_constant_override("margin_" + x, 48)
	m.add_theme_constant_override("margin_top", 22)
	m.add_theme_constant_override("margin_bottom", 22)
	add_child(m)
	corpo = VBoxContainer.new()
	corpo.add_theme_constant_override("separation", 14)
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
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	h.add_child(tv)
	tv.add_child(Tema.et("BATTLESTAR", 40, Tema.TESTO, Tema.titolo))
	tv.add_child(Tema.et("GALACTICA", 92, Tema.COLONIALI, Tema.titolo))
	var st := Tema.et("Il gioco di combattimento fra caccia stellari (FASA, 1979).\nViper contro Raider, manovre segrete, fuoco simultaneo.", 22, Tema.TESTO)
	st.size_flags_horizontal = SIZE_EXPAND_FILL
	st.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(st)
	var gd := HBoxContainer.new()
	gd.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(gd)
	if main.rete.carica("battlestar_partita") != "":
		gd.add_child(Tema.bott("Continua", _continua, 150, 58))
	gd.add_child(Tema.bott("Come si gioca", _regole, 180, 58))
	if main.rete.web:
		gd.add_child(Tema.bott("Entra in una stanza", _entra, 230, 58))
		gd.add_child(Tema.bott("Schermo intero", func(): main.rete.schermo_intero(), 180, 58))
	var hm := HBoxContainer.new()
	corpo.add_child(hm)
	for i in MODI.size():
		var x: Array = MODI[i]
		var b := Tema.bott(x[2] + "\n" + x[3], func(): modo = i; disegna(), 0, 86)
		b.add_theme_font_size_override("font_size", 20)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = modo == i
		hm.add_child(b)
	var sq := HBoxContainer.new()
	sq.add_theme_constant_override("separation", 18)
	sq.size_flags_vertical = SIZE_EXPAND_FILL
	corpo.add_child(sq)
	for l in ["L", "C"]:
		sq.add_child(_squadra(l))
	if stanza:
		sq.add_child(_stanza())
	var b := HBoxContainer.new()
	corpo.add_child(b)
	var ast := Tema.bott("Asteroidi: %d" % asteroidi if asteroidi > 0 else "Asteroidi: nessuno", func(): asteroidi = {0: 6, 6: 10, 10: 15, 15: 20, 20: 0}[asteroidi]; disegna(), 210, 64)
	ast.disabled = MODI[modo][0] == "campagna" and false
	b.add_child(ast)
	b.add_child(Tema.bott("Regole: " + ("avanzate" if avanzate or MODI[modo][0] == "campagna" else "base"), func(): avanzate = not avanzate; disegna(), 220, 64))
	b.add_child(Tema.bott("Piloti: " + ("esperti" if esperti else "novellini"), func(): esperti = not esperti; disegna(), 210, 64))
	b.add_child(Tema.bott("Computer: " + ["recluta", "veterano", "asso"][livello], func(): livello = (livello + 1) % 3; disegna(), 230, 64))
	if main.rete.web and not stanza:
		b.add_child(Tema.bott("Apri stanza: telefoni e online", func(): stanza = true; main.rete.avvia(); disegna(), 320, 64))
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_child(sp)
	var v := Tema.bott("Decollo!", _parti, 260, 64)
	v.add_theme_font_override("font", Tema.titolo)
	v.add_theme_font_size_override("font_size", 40)
	v.add_theme_stylebox_override("normal", Tema.box(Color("8a5a10"), Tema.GIALLO, 3, 8, 10))
	b.add_child(v)

func _squadra(l: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.lato(l), 2, 8, 16))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if navi.size() <= 12 else 3)
	p.add_child(v)
	var testa := HBoxContainer.new()
	v.add_child(testa)
	testa.add_child(Tema.et(Regole.LATI[l].to_upper(), 36, Tema.lato(l), Tema.titolo))
	var nota := Tema.et("Viper: un pilota umano che fa anche da mitragliere." if l == "L" else "Raider: tre Cylon a bordo, pilota, mitragliere e riserva.", 18, Tema.TENUE, null, 380)
	nota.size_flags_horizontal = SIZE_EXPAND_FILL
	testa.add_child(nota)
	var mie := navi.filter(func(n): return n["lato"] == l)
	var alto := 86 if mie.size() <= 4 else 64 if mie.size() <= 6 else 40
	for n in mie:
		var h := HBoxContainer.new()
		v.add_child(h)
		var t := TextureRect.new()
		t.texture = Tavolo.pedina(n["classe"])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(alto, alto)
		h.add_child(t)
		var mk: int = Regole.CLASSI[n["classe"]]["mk"]
		var T: Dictionary = Regole.TIPI[mk]
		var base := "viper" if l == "L" else "raider"
		var testo := "%s Mk %s: %d laser%s\n%s" % ["Viper" if l == "L" else "Raider", "I".repeat(mk), T["laser"], ", %d siluri" % T["siluri"] if T["siluri"] else "", "turbo: %d di carburante" % T["turbo"]]
		var b := Tema.bott(testo, func(): n["classe"] = base + str(mk % 3 + 1); disegna(), 240, alto)
		b.add_theme_font_size_override("font_size", 20 if alto > 50 else 15)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(b)
		var chi: String = {"locale": "Tu", "ia": "Computer"}.get(n["ctrl"], gente.get(n["ctrl"], "Computer"))
		var c := Tema.bott(chi, _cambia.bind(n), 140, alto)
		if alto < 50:
			c.add_theme_font_size_override("font_size", 17)
		c.clip_text = true
		h.add_child(c)
	var h := HBoxContainer.new()
	v.add_child(h)
	var piu := Tema.bott("Aggiungi caccia", func(): navi.append({"lato": l, "classe": "viper1" if l == "L" else "raider1", "ctrl": "ia"}); disegna(), 190, 46)
	piu.disabled = mie.size() >= 9
	h.add_child(piu)
	var men := Tema.bott("Togli caccia", func(): navi.erase(mie[-1]); disegna(), 160, 46)
	men.disabled = mie.size() <= 1
	h.add_child(men)
	return p

func _cambia(n: Dictionary) -> void:
	var o := ["ia", "locale"] + gente.keys()
	n["ctrl"] = o[(o.find(n["ctrl"]) + 1) % o.size()]
	disegna()

func _stanza() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.GIALLO, 2, 8, 18))
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(Tema.et("STANZA " + main.rete.codice if main.rete.codice != "" else "APRO LA STANZA", 36, Tema.GIALLO, Tema.titolo))
	if main.rete.codice != "":
		v.add_child(Riquadro.qr(main.rete, 260))
		v.add_child(Tema.et("Inquadra col telefono. Chi ha un computer usa «Entra in una stanza».", 19, Tema.TESTO, null, 290))
		v.add_child(Tema.et("A bordo: " + (", ".join(gente.values()) if gente else "ancora nessuno"), 21, Tema.COLONIALI, Tema.forte, 290))
	return p

func _evento(e: Dictionary) -> void:
	match e.get("e"):
		"stanza":
			print("STANZA ", e["codice"])
			disegna()
		"entra":
			if not gente.has(e["uid"]):
				# il nuovo arrivato prende il primo caccia del computer, dal lato con meno persone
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
			_apri("Sei a bordo", "Stanza %s. La battaglia comincia quando chi ospita preme «Decollo!»." % e["codice"], [["Esci", func(): main.rete.chiudi(); _chiudi()]])
		"errore":
			stanza = stanza and main.rete.codice != ""
			_apri("Collegamento non riuscito", str(e.get("msg", "")), [["Chiudi", _chiudi]])
		"stato":
			var j = JSON.parse_string(e["j"])
			if j is Dictionary and j.has("S"):
				j = Regole.interi(j)
				main.avvia(j["S"], {"ospite": true})

func _parti() -> void:
	var x: Array = MODI[modo]
	var cfg := {"modo": x[0], "bersaglio": x[1], "navi": [], "asteroidi": asteroidi, "avanzate": avanzate or x[0] == "campagna", "esperti": esperti, "seme": randi()}
	for n in navi:
		cfg["navi"].append({"lato": n["lato"], "classe": n["classe"], "ctrl": "remoto" if gente.has(n["ctrl"]) else n["ctrl"]})
	var R := Regole.new()
	R.nuova(cfg)
	for i in navi.size():
		if gente.has(navi[i]["ctrl"]):
			var c := 0
			for j in i:
				c += 1 if navi[j]["lato"] == navi[i]["lato"] else 0
			var n := R.nave(navi[i]["lato"] + str(c))
			n["uid"] = navi[i]["ctrl"]
			n["gioc"] = gente[navi[i]["ctrl"]]
	main.avvia(R.S, {"livello": livello, "2d": true})

func _continua() -> void:
	var j = JSON.parse_string(main.rete.carica("battlestar_partita"))
	if j is Dictionary:
		j = Regole.interi(j)
		if main.rete.codice == "":
			for n in j["S"]["navi"]:   # senza stanza, i caccia dei telefoni passano a chi è allo schermo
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
	g.add_theme_constant_override("h_separation", 36)
	g.add_theme_constant_override("v_separation", 10)
	for x in [
		["Sequenza del turno", "Tutti registrano in segreto la manovra; i caccia si muovono insieme; si dichiara il fuoco e lo si risolve tutto insieme; poi danni, restrizioni e tiri di abilità."],
		["Movimento", "Avanti costa 1 movimento, una virata dolce 1, una stretta 2: prima si avanza, poi si gira la prua. Senza danni: 3 movimenti, oppure 6 col turbo, e al massimo 3 virate."],
		["Carburante", "30 punti. Il motore normale costa 1 a turno, il turbo 2, 3 o 4 secondo il tipo. A secco il caccia resta alla deriva."],
		["Fuoco", "Tutte le armi sparano dritte davanti, su tre file di esagoni. Base dell'arma nell'esagono davanti, +1 per ogni esagono in più; +1 se chi spara o chi è bersaglio ha usato il turbo; +1 per ogni bersaglio oltre il primo."],
		["Danni", "Dado rosso: la tabella (i siluri aggiungono 1). Dado bianco: la riga. Il danno gira sulla ruota della scheda: fusoliera, motori, puntamento, rotta."],
		["Viper e Raider", "Il pilota coloniale può essere ferito, svenire e perdere il supporto vitale. I tre Cylon possono essere disturbati, danneggiati o distrutti e darsi il cambio."],
		["Asteroidi", "Fermano il tiro che ci passa in mezzo. Chi li attraversa tira per non urtarli (7 o più per un novellino). Un siluro spazza via un asteroide piccolo."],
		["Navi base", "Le torrette sparano da sole (2 laser, gittata 8). Solo i siluri incendiano tubi e baie: cinque fuochi permanenti in una baia fanno saltare la nave base."]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.add_child(Tema.et(x[0], 23, Tema.GIALLO, Tema.forte))
		v.add_child(Tema.et(x[1], 19, Tema.TESTO, null, 600))
		g.add_child(v)
	_apri("Come si gioca", "Il regolamento FASA di Battlestar Galactica, tutto calcolato dal computer.", [["Ho capito", _chiudi]], g)
