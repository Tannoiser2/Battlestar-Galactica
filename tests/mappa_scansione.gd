extends Node
const GiocoScript = preload("res://scripts/gioco.gd")
func _ready() -> void:
	var t := Tavolo.new()
	add_child(t)
	t.margini = Rect2(300, 84, 1250, 850)
	t.inquadra()
	var centro := Regole.da_colonna(Regole.W / 2, Regole.H / 2)
	var w := Hex.centro(centro)
	var esito := true
	for i in MappaScansione.CENTRI.size():
		t.imposta_scansione(i)
		esito = esito and t._texture_scansione != null
		var p: Vector2 = MappaScansione.CENTRI[i]
		esito = esito and MappaScansione.offset_mondo(i, p).length() < 0.001
		var r := MappaScansione.RAGGIO_PX
		var passi := [Vector2(0, -Hex.S3 * r), Vector2(1.5 * r, -Hex.S3 * r / 2), Vector2(1.5 * r, Hex.S3 * r / 2)]
		for px in passi:
			var v := w + MappaScansione.offset_mondo(i, p + px)
			var rr := v.y / 1.5
			var c := Regole.arrotonda(v.x / Hex.S3 - rr / 2, rr)
			esito = esito and Hex.distanza(centro, c) == 1 and Hex.centro(c).distance_to(v) < 0.001
	for i in MappaScansione.COMPOSIZIONI.size():
		t.imposta_scansione(MappaScansione.CENTRI.size() + i)
		esito = esito and t._texture_scansione == null and t._textures_pannelli.size() == 4
		for j in t._pannelli_scansione.size():
			var p: Dictionary = t._pannelli_scansione[j]
			var taglio := MappaScansione.ritaglio(p)
			esito = esito and taglio.has_area() and t._textures_pannelli[j] != null
			var centro_p: Vector2 = p["centro"]
			var rif: Vector2 = MappaScansione.CENTRI[p["indice"]]
			var settore: Rect2 = p["settore"].grow(0.001)
			for xy in [taglio.position, taglio.end]:
				var v := centro_p + (Vector2(xy) - rif).rotated(p["angolo"]) / MappaScansione.RAGGIO_PX
				esito = esito and settore.has_point(v)
	# Esegue realmente il callback di disegno in una partita vuota per entrambi i fondi.
	var r := Regole.new()
	r.nuova({"modo": "duello", "navi": [], "rocce": 0, "seme": 1})
	var reg := Regia.new()
	add_child(reg)
	reg.imposta(r)
	t.prepara(reg)
	for i in MappaScansione.COMPOSIZIONI.size():
		t.imposta_scansione(MappaScansione.CENTRI.size() + i)
		await get_tree().process_frame
		await get_tree().process_frame
	t.imposta_scansione(-1)
	esito = esito and t._texture_scansione == null and t._textures_pannelli.is_empty()
	var selezionate: Array[Vector2i] = []
	t.toccato.connect(func(c): selezionate.append(c))
	t._tocca(t.sch(w))
	t._zoom(1.5, Vector2(600, 450))
	t.orig += Vector2(45, 50)
	t._tocca(t.sch(w))
	esito = esito and selezionate == [centro, centro]
	print("MAPPA: ", "OK (8 immagini, 2 composizioni, allineamento, ritaglio, zoom, pan, selezione)" if esito else "ERRORE")
	get_tree().quit(0 if esito else 1)
