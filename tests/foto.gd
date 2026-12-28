extends Node
## Gioca da sola e fotografa le schermate in /tmp/foto. Uso: godot --path . res://tests/foto.tscn
## Variabili: MODO (duello, attacco, campagna), BERS (L, C).
var m
func foto(n: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/foto/%s.jpg" % n, 0.85)
	print("foto ", n)
func _ready() -> void:
	DirAccess.make_dir_absolute("/tmp/foto")
	var modo := OS.get_environment("MODO") if OS.get_environment("MODO") != "" else "attacco"
	var bers := OS.get_environment("BERS") if OS.get_environment("BERS") != "" else "C"
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await get_tree().create_timer(0.5).timeout
	await foto("1_menu")
	m.menu._regole()
	await foto("2_regole")
	m.menu._chiudi()
	var R := Regole.new()
	var navi := [{"lato": "L", "classe": "viper2", "ctrl": "locale"}, {"lato": "L", "classe": "viper3"}, {"lato": "L", "classe": "viper1"}, {"lato": "C", "classe": "raider1"}, {"lato": "C", "classe": "raider2"}, {"lato": "C", "classe": "raider3"}]
	R.nuova({"modo": modo, "bersaglio": bers, "asteroidi": 12, "seme": 3, "navi": navi})
	m.avvia(R.S, {"livello": 1})
	var g: Gioco = m.gioco
	await get_tree().create_timer(0.8).timeout
	if g.sel != "":
		var n := g.R.nave(g.sel)
		var x := IA.manovra(g.R, n, 1, g.R.rng)
		g.piano = x["piano"]
		g.turbo = x["turbo"]
		g._pannello(); g._segni()
	await foto("3_manovra2d")
	g._vista(false)
	await get_tree().process_frame
	await foto("4_manovra3d")
	m.mondo.inquadra()
	await get_tree().create_timer(0.6).timeout
	await foto("4b_tavolo3d")
	m.mondo.giro = 40.0
	m.mondo.incl = 30.0
	m.mondo.dist = 30.0
	await get_tree().create_timer(0.6).timeout
	await foto("4c_basestar3d")
	g._vista(true)
	var fatte := {}
	var giri := 0
	while g.R.S["fase"] != "fine" and giri < 6000:
		giri += 1
		await get_tree().process_frame
		if g.regia.occupata():
			if not g.regia.attivi.is_empty() and not fatte.has("s"):
				fatte["s"] = 1
				await foto("6_spari2d")
			if not g.regia.attivi.is_empty() and fatte.has("s") and not fatte.has("s3") and g.R.S["turno"] >= 3:
				fatte["s3"] = 1
				g._vista(false)
				m.mondo.dist = 22
				await foto("6_spari3d")
				m.mondo.inquadra()
				g._vista(true)
			continue
		if g.velo: break
		if g.sel != "" and g.pannello.visible:
			var n := g.R.nave(g.sel)
			if g.R.S["fase"] == "manovra":
				var x := IA.manovra(g.R, n, 1, g.R.rng)
				g.piano = x["piano"]
				g.turbo = x["turbo"]
				g._conferma()
			elif not g.fatte.has(g.sel):
				if not fatte.has("f"):
					fatte["f"] = 1
					await foto("5_fuoco")
				g._conferma()
		if g.R.S["turno"] > 12: break
	print("turno ", g.R.S["turno"], " fase ", g.R.S["fase"])
	while g.regia.occupata(): await get_tree().process_frame
	await foto("7_situazione")
	g.attesa_ia = []
	g.R.S["fase"] = "fine"; g.R.S["vincitore"] = "L"; g.R.S["motivo"] = "Base Stella Cylon distrutta"
	g._mostra_fase()
	await foto("8_fine")
	g._replay()
	g.set_process(false)
	var visti := 0
	while g.regia.occupata() and visti < 4:
		await get_tree().process_frame
		if g.regia.tempo > 1.5 + visti * 0.9:
			visti += 1
			g._vista(visti % 2 == 0)
			await get_tree().process_frame
			await foto("9_replay%d" % visti)
	print("FINITO")
	get_tree().quit()
