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
	t.imposta_scansione(-1)
	esito = esito and t._texture_scansione == null
	var selezionate: Array[Vector2i] = []
	t.toccato.connect(func(c): selezionate.append(c))
	t._tocca(t.sch(w))
	t._zoom(1.5, Vector2(600, 450))
	t.orig += Vector2(45, 50)
	t._tocca(t.sch(w))
	esito = esito and selezionate == [centro, centro]
	print("MAPPA: ", "OK (8 immagini, allineamento, zoom, pan, selezione)" if esito else "ERRORE")
	get_tree().quit(0 if esito else 1)
