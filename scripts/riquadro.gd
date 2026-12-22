class_name Riquadro
extends ColorRect
## Finestra al centro con titolo, testo e pulsanti.
func _init(titolo: String, testo: String, bott: Array, extra: Control = null) -> void:
	color = Color(0.01, 0.03, 0.04, 0.72)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.box(Tema.PANN, Tema.GIALLO, 3, 22, 34))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	p.add_child(v)
	v.add_child(Tema.et(titolo.to_upper(), 52, Tema.GIALLO, Tema.titolo))
	v.add_child(Tema.et(testo, 25, Tema.TESTO, null, 720))
	if extra:
		v.add_child(extra)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	for b in bott:
		h.add_child(Tema.bott(b[0], b[1], 230, 64))

static func qr(rete: Rete, lato := 340) -> Control:
	var t := TextureRect.new()
	var s := rete.qr(rete.url)
	if s != "":
		var n := int(sqrt(s.length()))
		var im := Image.create(n + 6, n + 6, false, Image.FORMAT_RGB8)
		im.fill(Color.WHITE)
		for i in s.length():
			if s[i] == "1":
				im.set_pixel(i % n + 3, i / n + 3, Color.BLACK)
		t.texture = ImageTexture.create_from_image(im)
	t.texture_filter = TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(lato, lato)
	return t
