extends Node
## Scatta l'immagine per la copertina della ludoteca (/tmp/cop.png).
func _ready() -> void:
	var m := Mondo.new()
	add_child(m)
	var R := Regole.new()
	R.nuova({"modo": "guerra", "rocce": 12, "seme": 8, "navi": [{"lato": "L", "classe": "trivella"}, {"lato": "L", "classe": "maglio"}, {"lato": "C", "classe": "canone"}, {"lato": "C", "classe": "eco"}]})
	for x in [[0, 12, 9, 5], [1, 10, 11, 5], [2, 13, 5, 2], [3, 16, 7, 3]]:
		var c := Regole.da_colonna(x[1], x[2])
		R.S["navi"][x[0]].merge({"q": c.x, "r": c.y, "prua": x[3]}, true)
	var g := Regia.new()
	add_child(g)
	g.imposta(R)
	m.prepara(g)
	m.fissi.get_child(0).visible = false
	m.centro = Mondo.p3(Hex.centro(Regole.da_colonna(13, 8)))
	m.dist = 15
	m.incl = 27
	m.giro = 118
	for c in [["L0", "C0", "laser"], ["L1", "C1", "missile"], ["C1", "L1", "laser"]]:
		m._sparo({"da": c[0], "a": c[1], "arma": c[2], "ok": 1}, 0.9)
	m._scoppio("C0", 2)
	await get_tree().create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/cop.png")
	get_tree().quit()
