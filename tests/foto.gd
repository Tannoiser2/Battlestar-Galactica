extends Node
## Gioca da sola e fotografa ogni schermata in /tmp/foto. Uso: godot --path . res://tests/foto.tscn
var m
func foto(n: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/foto/%s.jpg" % n, 0.85)
	print("foto ", n)
func fine_anim() -> void:
	while m.gioco.regia.occupata(): await get_tree().process_frame
func _ready() -> void:
	DirAccess.make_dir_absolute("/tmp/foto")
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await get_tree().create_timer(0.5).timeout
	await foto("1_menu")
	m.menu._regole()
	await foto("2_regole")
	m.menu._chiudi()
	var R := Regole.new()
	R.nuova({"modo": "guerra", "attaccante": "L", "rocce": 8, "seme": 3, "navi": [{"lato": "L", "classe": "trivella", "ctrl": "locale"}, {"lato": "L", "classe": "maglio"}, {"lato": "L", "classe": "cesello"}, {"lato": "C", "classe": "requiem"}, {"lato": "C", "classe": "canone"}, {"lato": "C", "classe": "eco"}]})
	m.avvia(R.S, {"livello": 0})
	var g: Gioco = m.gioco
	await get_tree().create_timer(0.8).timeout
	g.piano = "AS"
	g._pannello(); g._segni()
	await foto("3_manovra3d")
	g._vista(true)
	await get_tree().process_frame
	await foto("4_manovra2d")
	g._vista(false)
	var fatte := {}
	var giri := 0
	while g.R.S["fase"] != "fine" and giri < 4000:
		giri += 1
		await get_tree().process_frame
		if g.regia.occupata():
			if not g.regia.attivi.is_empty() and not fatte.has("s"):
				fatte["s"] = 1
				m.mondo.dist = 20
				await foto("6_spari")
				m.mondo.inquadra()
			continue
		if g.velo: break
		if g.sel != "" and g.pannello.visible:
			if g.R.S["fase"] == "manovra":
				var x := IA.manovra(g.R, g.R.nave(g.sel), 1, g.R.rng)
				g.piano = x.get("piano", "AAA")
				g.turbo = x.get("turbo", false)
				g._conferma()
			elif not g.fatte.has(g.sel):
				if not fatte.has("f"):
					fatte["f"] = 1
					await foto("5_fuoco")
				g._conferma()
		if g.R.S["turno"] > 9: break
	print("turno ", g.R.S["turno"], " fase ", g.R.S["fase"])
	await fine_anim()
	g.attesa_ia = []
	g.R.S["fase"] = "fine"; g.R.S["vincitore"] = "L"; g.R.S["motivo"] = "nave madre distrutta"
	g._mostra_fase()
	await foto("7_fine")
	g._replay()
	g.set_process(false)
	var visti := 0
	while g.regia.occupata() and visti < 3:
		await get_tree().process_frame
		if g.regia.tempo > 2.4 + visti * 1.7:
			visti += 1
			m.mondo.dist = 24
			g._vista(visti == 2)
			await get_tree().process_frame
			await foto("8_replay%d" % visti)
	print("FINITO")
	get_tree().quit()
