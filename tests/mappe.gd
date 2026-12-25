extends SceneTree
## Il disegno delle navi madri copre proprio gli esagoni delle regole? Confronta immagine 2D e modello 3D con regole.gd.
func _init() -> void:
	var male := 0
	for tipo in ["cantiere", "guglia"]:
		var hex: Array = Regole.madre_forma(tipo)["hex"]
		var im: Image = load("res://assets/img/%s.png" % tipo).get_image()
		if im.is_compressed():
			im.decompress()
		var px := im.get_width() / 16.0
		var vuoti := 0
		var fuori := 0
		for h in hex:
			var c := Hex.centro(h) * px + Vector2.ONE * im.get_width() / 2.0
			var pieni := 0
			for i in 49:
				var q := c + Vector2(i % 7 - 3, i / 7 - 3) * px * 0.2
				pieni += 1 if im.get_pixelv(Vector2i(q)).a > 0.3 else 0
			if pieni < 12:
				vuoti += 1
				print(tipo, " esagono poco coperto ", h, " ", pieni)
		for y in range(0, im.get_height(), 4):
			for x in range(0, im.get_width(), 4):
				if im.get_pixel(x, y).a > 0.5:
					var v := (Vector2(x, y) - Vector2.ONE * im.get_width() / 2.0) / px
					if not Regole.arrotonda(v.x / Hex.S3 - v.y / 3.0, v.y / 1.5) in hex:
						fuori += 1
		var tot := im.get_width() * im.get_height() / 16
		var box := AABB()
		for m in load("res://assets/modelli/%s.glb" % tipo).instantiate().find_children("*", "MeshInstance3D", true, false):
			box = box.merge(m.mesh.get_aabb())
		print(tipo, ": esagoni ", hex.size(), ", scoperti ", vuoti, ", disegno fuori sagoma ", snappedf(100.0 * fuori / tot, 0.1), "% , ingombro 3D ", box.size)
		male += vuoti
	quit(1 if male else 0)
