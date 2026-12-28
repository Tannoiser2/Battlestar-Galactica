extends Node
## Primi piani delle navi madri in 3D: godot --path . res://tests/basi.tscn  (foto in /tmp/basi)
func foto(n: String) -> void:
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/basi/%s.jpg" % n, 0.85)
func _ready() -> void:
	DirAccess.make_dir_absolute("/tmp/basi")
	var m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await get_tree().create_timer(0.3).timeout
	for b in ["C", "L"]:
		var R := Regole.new()
		R.nuova({"modo": "attacco", "bersaglio": b, "asteroidi": 0, "seme": 3, "navi": [{"lato": "L", "classe": "viper2", "ctrl": "locale"}, {"lato": "C", "classe": "raider1"}]})
		m.avvia(R.S, {"livello": 1})
		await get_tree().create_timer(0.5).timeout
		m.gioco._vista(false)
		var mo = m.mondo
		var md = R.S["madri"][0]
		mo.centro = Mondo.p3(Hex.centro(Vector2i(md["centro"][0], md["centro"][1])))
		for v in [[90.0, 50.0, 24.0], [10.0, 14.0, 22.0], [200.0, 28.0, 16.0]]:
			mo.giro = v[0]; mo.incl = v[1]; mo.dist = v[2]
			await foto("%s_%d" % [b, int(v[0])])
	get_tree().quit()
