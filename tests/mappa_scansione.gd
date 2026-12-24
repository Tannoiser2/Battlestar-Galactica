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
	var r := Regole.new()
	r.nuova({"modo": "duello", "navi": [], "rocce": 0, "seme": 1})
	var reg := Regia.new()
	add_child(reg)
	reg.imposta(r)
	t.prepara(reg)
	for i in MappaScansione.NOMI.size():
		t.imposta_mappa(i)
		esito = esito and t._texture_mappa != null and t._texture_mappa.get_width() > 1000
		var p: Vector2 = MappaScansione.CENTRI[i]
		var ra := MappaScansione.RAGGIO_PX
		var passi := [Vector2(0, -Hex.S3 * ra), Vector2(1.5 * ra, -Hex.S3 * ra / 2), Vector2(1.5 * ra, Hex.S3 * ra / 2)]
		for px in passi:
			var v := w + MappaScansione.offset_mondo(i, p + px)
			var rr := v.y / 1.5
			var c := Regole.arrotonda(v.x / Hex.S3 - rr / 2, rr)
			esito = esito and Hex.distanza(centro, c) == 1 and Hex.centro(c).distance_to(v) < 0.001
		await get_tree().process_frame
		await get_tree().process_frame
	for nome in Regole.CLASSI:
		esito = esito and Tavolo.pedina(nome) != null
		var modello := Materiali.modello(nome, Regole.CLASSI[nome]["lato"])
		add_child(modello)
		esito = esito and not modello.find_children("*", "MeshInstance3D", true, false).is_empty()
		modello.queue_free()
	for nome in ["cantiere", "guglia"]:
		var modello := Materiali.modello(nome, "L")
		add_child(modello)
		esito = esito and not modello.find_children("*", "MeshInstance3D", true, false).is_empty()
		modello.queue_free()
	var selezionate: Array[Vector2i] = []
	t.toccato.connect(func(c): selezionate.append(c))
	t._tocca(t.sch(w))
	t._zoom(1.5, Vector2(600, 450))
	t.orig += Vector2(45, 50)
	t._tocca(t.sch(w))
	esito = esito and selezionate == [centro, centro]
	print("RISORSE: ", "OK (2 mappe, 6 pedine, 8 istanze 3D, zoom e selezione)" if esito else "ERRORE")
	get_tree().quit(0 if esito else 1)
