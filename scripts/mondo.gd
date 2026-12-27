class_name Mondo
extends Node3D
## Vista 3D: esagoni appena accennati, miniature delle navi, effetti.
signal toccato(c: Vector2i)
var regia: Regia
var cam := Camera3D.new()
var giro := -90.0       # la camera guarda da sud
var incl := 52.0
var dist := 27.0
var centro := Vector3.ZERO
var navi := {}
var madri := {}
var rocce := {}
var torrette := {}
var fissi := Node3D.new()
var segni := Node3D.new()
var fx := Node3D.new()
var tocco := ToccoMappa.new()
var _tasto := 0
var _mosso := 0.0
var spari := []
var stelle: ShaderMaterial

func _ready() -> void:
	add_child(cam)
	cam.fov = 42
	cam.far = 400
	for x in [fissi, segni, fx]:
		add_child(x)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	stelle = ShaderMaterial.new()
	stelle.shader = Shader.new()
	stelle.shader.code = "shader_type sky;
float h(vec3 p){ return fract(sin(dot(p, vec3(12.9, 78.2, 37.7))) * 43758.5); }
float n3(vec3 p){ vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z); }
void sky(){ vec3 d = EYEDIR; float neb = n3(d*2.2)*0.55 + n3(d*5.0+3.0)*0.3 + n3(d*11.0)*0.15; neb = smoothstep(0.48, 0.85, neb);
 vec3 c = vec3(0.008,0.02,0.026) + mix(vec3(0.02,0.11,0.12), vec3(0.16,0.07,0.02), n3(d*1.4+7.0)) * neb;
 vec3 g = d*130.0; vec3 i = floor(g); float s = h(i); if (s > 0.985) { vec3 f = fract(g)-0.5; c += vec3(0.9,0.95,1.0) * smoothstep(0.28,0.0,length(f)) * (s-0.985)*50.0; }
 COLOR = c; }"
	env.sky.sky_material = stelle
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7f9aa6")
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l in [[Vector3(-48, -35, 0), Color("ffe2c0"), 0.95], [Vector3(-20, 150, 0), Color("58b0b4"), 0.35]]:
		var s := DirectionalLight3D.new()
		s.rotation_degrees = l[0]
		s.light_color = l[1]
		s.light_energy = l[2]
		add_child(s)
	inquadra()

static func p3(v: Vector2, y := 0.0) -> Vector3:
	return Vector3(v.x, y, v.y)

static func mat(c: Color, somma := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if somma:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

static func esagono(r := 1.0, bordo := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var a := PI / 6 + k * PI / 3
		var b := a + PI / 3
		var A := Vector3(cos(a), 0, sin(a))
		var B := Vector3(cos(b), 0, sin(b))
		if bordo > 0:
			for v in [A * r, B * r, B * (r - bordo), A * r, B * (r - bordo), A * (r - bordo)]:
				st.add_vertex(v)
		else:
			for v in [Vector3.ZERO, A * r, B * r]:
				st.add_vertex(v)
	return st.commit()

func prepara(reg: Regia) -> void:
	if regia:
		regia.sparo.disconnect(_sparo)
		regia.scoppio.disconnect(_scoppio)
	regia = reg
	regia.sparo.connect(_sparo)
	regia.scoppio.connect(_scoppio)
	for x in [fissi, segni, fx]:
		for c in x.get_children():
			c.queue_free()
	navi.clear()
	madri.clear()
	rocce.clear()
	torrette.clear()
	spari.clear()
	var S := regia.R.S
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for r in Regole.H:
		for col in regia.R.larghezza():
			var c := Hex.centro(Regole.da_colonna(col, r))
			for k in 6:
				if k < 3 or col == 0 or r == 0 or col == regia.R.larghezza() - 1 or r == Regole.H - 1:
					var a := PI / 6 + k * PI / 3
					im.surface_add_vertex(p3(c + Vector2(cos(a), sin(a))))
					im.surface_add_vertex(p3(c + Vector2(cos(a + PI / 3), sin(a + PI / 3))))
	im.surface_end()
	var g := MeshInstance3D.new()
	g.mesh = im
	g.material_override = mat(Color(0.35, 0.6, 0.66, 0.2))
	fissi.add_child(g)
	for m in S["madri"]:
		var n := Materiali.modello("cantiere" if m["lato"] == "L" else "guglia", m["lato"])
		fissi.add_child(n)
		n.position = p3(Hex.centro(Regole.pos(m)))
		madri[m["id"]] = n
		for i in m["torrette"].size():
			var h := MeshInstance3D.new()
			h.mesh = esagono(0.62, 0.14)
			h.position = p3(Hex.centro(Regole.pos(m["torrette"][i])), 0.03)
			h.material_override = mat(Color(Tema.lato(m["lato"]), 0.9))
			fissi.add_child(h)
			torrette["%s:T%d" % [m["id"], i]] = h
		# le stesse caselle segnate in 2D: tubi di lancio e baie d'atterraggio
		var caselle := []
		for t in m["tubi"]:
			caselle.append([Regole.pos(t), Color(Tema.ROSSO if t["rotto"] else Tema.GIALLO, 0.8), 0.78])
		for b in m["baie"]:
			for x in b["hex"]:
				caselle.append([Vector2i(x[0], x[1]), Color(0.35, 0.9, 0.5, 0.8), 0.86])
		for x in caselle:
			var h := MeshInstance3D.new()
			h.mesh = esagono(x[2], 0.09)
			h.position = p3(Hex.centro(x[0]), 0.02)
			h.material_override = mat(x[1])
			fissi.add_child(h)
	for x in S["rocce"]:
		var h := absi(x[0] * 7 + x[1] * 13)
		var gruppo := Node3D.new()
		fissi.add_child(gruppo)
		rocce[Vector2i(x[0], x[1])] = gruppo
		for i in 3:
			var n := Materiali.modello("roccia%d" % ((h + i) % 3), "L", true)
			gruppo.add_child(n)
			n.position = p3(Hex.centro(Vector2i(x[0], x[1]))) + Vector3(cos(h + i * 2.1) * 0.42, 0.25 + 0.3 * sin(h * 1.7 + i * 2.0), sin(h + i * 2.1) * 0.42)
			n.rotation = Vector3(h, i * 2, h * 0.3)
			n.scale = Vector3.ONE * (0.95 if i == 0 else 0.5)
	for s in S["navi"]:
		var o := Node3D.new()
		fissi.add_child(o)
		var corpo := Materiali.modello(s["classe"], s["lato"])
		corpo.scale = Vector3.ONE * 1.12
		o.add_child(corpo)
		var asta := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.012
		cy.bottom_radius = 0.012
		cy.height = 0.75
		cy.radial_segments = 4
		asta.mesh = cy
		asta.position.y = 0.37
		asta.material_override = mat(Color(Tema.lato(s["lato"]), 0.45))
		o.add_child(asta)
		var base := MeshInstance3D.new()
		base.mesh = esagono(0.84, 0.09)
		base.position.y = 0.02
		base.material_override = mat(Color(Tema.lato(s["lato"]), 0.75))
		o.add_child(base)
		var fiamme := []
		var zz: Array = {"cesello": [-0.36, 0.36], "maglio": [-0.44, 0.44], "trivella": [-0.42, 0.42]}.get(s["classe"], [0.0])
		for z in zz:
			var f := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.09
			cm.height = 1.0
			cm.radial_segments = 8
			f.mesh = cm
			f.rotation_degrees.z = 90
			f.material_override = mat(Color(1.0, 0.5, 0.16, 0.5) if s["lato"] == "L" else Color(0.25, 0.85, 0.68, 0.5), true)
			f.set_meta("z", z)
			corpo.add_child(f)
			fiamme.append(f)
		var fumo := _particelle(26, 0.9, Color(0.35, 0.33, 0.32, 0.4), 0.16, false)
		fumo.local_coords = false
		fumo.emitting = false
		o.add_child(fumo)
		fumo.position.y = 0.75
		navi[s["id"]] = {"n": o, "corpo": corpo, "fiamme": fiamme, "fumo": fumo, "max": Regole.CLASSI[s["classe"]]["scafo"]}
	inquadra()

func _particelle(n: int, vita: float, c: Color, dim: float, somma := true) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = vita
	var q := SphereMesh.new()
	q.radius = dim / 2
	q.height = dim
	q.radial_segments = 6
	q.rings = 3
	var m := mat(Color.WHITE, somma)
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	p.color = c
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = g
	p.gravity = Vector3.ZERO
	p.spread = 180
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.25
	return p

func inquadra() -> void:
	var larga: int = regia.R.larghezza() if regia else Regole.FOGLIO
	centro = p3(Hex.centro(Regole.da_colonna(larga / 2, Regole.H / 2)))
	giro = 90.0
	incl = 54.0
	dist = 20.0 + larga * 1.1
	centro += Vector3(0.9, 0, 2.0)

func _process(d: float) -> void:
	var a := deg_to_rad(giro)
	var i := deg_to_rad(incl)
	cam.position = centro + Vector3(cos(a) * cos(i), sin(i), sin(a) * cos(i)) * dist
	cam.look_at(centro)
	if regia == null or not visible:
		return
	for id in navi:
		var x: Dictionary = navi[id]
		var o := regia.dove(id)
		x["n"].visible = o["vista"]
		x["n"].position = p3(o["p"])
		var c: Node3D = x["corpo"]
		c.position.y = 0.75 + sin(regia.orologio * 1.6 + hash(id) % 7) * 0.03 + sin(deg_to_rad(o["bec"])) * 0.8
		c.basis = (Basis(Vector3.UP, -deg_to_rad(o["a"])) * Basis(Vector3.BACK, deg_to_rad(o["bec"])) * Basis(Vector3.RIGHT, deg_to_rad(o["roll"]))).scaled(Vector3.ONE * 1.12)
		for f in x["fiamme"]:
			var l: float = (0.9 + o["boost"] * 0.9 if o["vola"] else 0.22) * randf_range(0.88, 1.1)
			f.scale = Vector3(1, l, 1)
			f.position = Vector3((-0.78 if f.get_meta("z") != 0.0 else -0.42) - l / 2, 0, f.get_meta("z"))
		x["fumo"].emitting = o["vista"] and regia.pv.get(id, 99) <= x["max"] * 0.45
	for id in madri:
		madri[id].visible = not regia.caduti.has(id)
	for id in torrette:
		torrette[id].visible = regia.pv.get(id, 0) > 0
	for c in rocce:
		if rocce[c].visible and not regia.occupata() and not regia.R.roccia(c):
			rocce[c].visible = false
	for s in spari.duplicate():
		s["t"] += d
		var u: float = s["t"] / s["d"]
		if u >= 1.0:
			s["n"].queue_free()
			spari.erase(s)
			continue
		var da: Vector3 = s["da"]
		var pa: Vector3 = _punto(s["a"]) if not s["ok"] == false else s["fuori"]
		var q := da.lerp(pa, u)
		if s["arma"] == "missile":
			q += s["arco"] * sin(PI * u)
		var prec: Vector3 = s["n"].position
		s["n"].position = q
		var dir := (pa - da) if s["arma"] == "laser" else (q - prec)
		if dir.length() > 0.001:
			s["n"].look_at(q + dir, Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT)

func _punto(id: String) -> Vector3:
	return p3(regia.dove(id)["p"], 0.75 if not ":" in id else 0.6)

func _sparo(c: Dictionary, dur: float) -> void:
	if not visible:
		return
	var n := Node3D.new()
	fx.add_child(n)
	var da := _punto(c["da"])
	n.position = da
	var lega: bool = c["da"][0] == "L" or c["da"].begins_with("ML")
	var col := Color(1.0, 0.45, 0.12) if lega else Color(0.2, 0.95, 0.7)
	if c["arma"] == "laser":
		for z in [-0.2, 0.2]:
			for w in [[0.16, 0.3], [0.05, 0.95]]:
				var b := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(w[0], w[0], 1.5)
				b.mesh = bm
				b.material_override = mat(Color(col if w[0] > 0.1 else col.lerp(Color.WHITE, 0.5), w[1]), true)
				b.position.x = z
				n.add_child(b)
	else:
		var b := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.06
		cm.height = 0.42
		b.mesh = cm
		b.rotation_degrees.x = 90
		b.material_override = mat(col.lerp(Color.WHITE, 0.4))
		n.add_child(b)
		var p := _particelle(60, 0.55, Color(col, 0.55), 0.17)
		p.local_coords = false
		n.add_child(p)
	var pa := _punto(c["a"])
	var lato := (pa - da).cross(Vector3.UP).normalized()
	spari.append({"n": n, "t": 0.0, "d": dur * (1.0 if c["ok"] else 1.5), "da": da, "a": c["a"], "ok": bool(c["ok"]), "arma": c["arma"],
		"fuori": pa + (pa - da) * 0.6 + lato * (0.9 if randf() < 0.5 else -0.9), "arco": lato * randf_range(-1.6, 1.6) + Vector3.UP * randf_range(0.4, 1.4)})

func _scoppio(id: String, g: int) -> void:
	if not visible:
		return
	var p := _punto(id)
	if g == 3:
		for m in regia.R.S["madri"]:
			if m["id"] == id:
				for i in m["hex"].size():
					var h := p3(Hex.centro(Vector2i(m["hex"][i][0], m["hex"][i][1])), 0.4)
					get_tree().create_timer(i * 0.07).timeout.connect(_botto.bind(h, 2.0))
		return
	_botto(p, 0.45 if g == 1 else 1.5)

func _botto(p: Vector3, f: float) -> void:
	var n := Node3D.new()
	fx.add_child(n)
	n.position = p
	for x in [[Color(1.0, 0.5, 0.15, 0.6), 0.2, 2.4, 26], [Color(1.0, 0.8, 0.45, 0.8), 0.06, 4.5, 30], [Color(0.3, 0.27, 0.25, 0.5), 0.34, 1.0, 14]]:
		var q := _particelle(int(x[3] * minf(f, 1.3)) + 4, 0.9 + f * 0.35, x[0], x[1] * f, x[0].r > 0.5)
		q.one_shot = true
		q.explosiveness = 0.95
		q.initial_velocity_min = x[2] * f * 0.25
		q.initial_velocity_max = x[2] * f
		q.damping_min = 1.0
		q.damping_max = 2.0
		n.add_child(q)
		q.emitting = true
	var pa := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	pa.mesh = s
	var m1 := mat(Color(1.0, 0.72, 0.4, 0.7), true)
	pa.material_override = m1
	n.add_child(pa)
	var on := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	on.mesh = t
	var m2 := mat(Color(1.0, 0.65, 0.35, 0.5), true)
	on.material_override = m2
	n.add_child(on)
	pa.scale = Vector3.ONE * 0.2
	on.scale = Vector3.ONE * 0.1
	var tw := create_tween().set_parallel()
	tw.tween_property(pa, "scale", Vector3.ONE * f * 1.5, 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(m1, "albedo_color:a", 0.0, 0.35)
	tw.tween_property(on, "scale", Vector3(f * 2, 0.3, f * 2), 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(m2, "albedo_color:a", 0.0, 0.6)
	tw.chain().tween_interval(1.6)
	tw.chain().tween_callback(n.queue_free)

## Segni sul tavolo: [{c, col, pieno}], frecce [[da, a, col]]
func segna(esag: Array, linee: Array, sagome := []) -> void:
	for c in segni.get_children():
		c.queue_free()
	for e in esag:
		var m := MeshInstance3D.new()
		m.mesh = esagono(0.94) if e.get("pieno", true) else esagono(0.95, 0.1)
		m.material_override = mat(e["col"])
		m.position = p3(Hex.centro(e["c"]), 0.015)
		segni.add_child(m)
	for l in linee:
		var a := p3(l[0], 0.1)
		var b := p3(l[1], 0.1)
		if a.distance_to(b) < 0.01:
			continue
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, 0.02, a.distance_to(b))
		m.mesh = bm
		m.material_override = mat(l[2])
		segni.add_child(m)
		m.position = (a + b) / 2
		m.look_at(b)
	for s in sagome:
		var n := Materiali.modello(s["classe"], s["lato"])
		var mm := mat(Color(Tema.lato(s["lato"]), 0.35), true)
		for x in n.find_children("*", "MeshInstance3D", true, false):
			x.material_override = mm
		segni.add_child(n)
		n.position = p3(Hex.centro(s["c"]), 0.75)
		n.rotation_degrees.y = -60.0 * s["p"]
		n.scale = Vector3.ONE * 1.12

func _limita() -> void:
	dist = clampf(dist, 6.0, 110.0)
	incl = clampf(incl, 12.0, 89.0)
	centro.x = clampf(centro.x, 0, Hex.S3 * ((regia.R.larghezza() if regia else 20) + 2))
	centro.z = clampf(centro.z, 0, 25)

func _sposta(v: Vector2) -> void:
	var k := dist * 0.00095
	var a := deg_to_rad(giro)
	centro -= (Vector3(sin(a), 0, -cos(a)) * v.x + Vector3(cos(a), 0, sin(a)) * v.y / maxf(0.35, sin(deg_to_rad(incl)))) * k

func _tocca(p: Vector2) -> void:
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	if d.y < -0.01:
		var h := o - d * (o.y / d.y)
		var r := h.z / 1.5
		toccato.emit(Regole.arrotonda(h.x / Hex.S3 - r / 2, r))

func gestisci(e: InputEvent) -> void:
	if ToccoMappa.mouse_finto(e):
		return
	var g := tocco.evento(e)
	if not g.is_empty():
		_sposta(g["sposta"] if g["dita"] < 2 else Vector2(g["sposta"].x, 0))
		dist /= g["zoom"]
		giro -= rad_to_deg(g["ruota"])
		incl += g["inclina"] * 0.25
		if g["clic"]:
			_tocca(g["centro"])
		_limita()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist *= 0.92
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist *= 1.09
		elif e.pressed:
			_tasto = e.button_index
			_mosso = 0.0
		else:
			if _tasto == MOUSE_BUTTON_LEFT and _mosso < 8.0:
				_tocca(e.position)
			_tasto = 0
		_limita()
	elif e is InputEventMouseMotion and _tasto:
		_mosso += e.relative.length()
		if _tasto == MOUSE_BUTTON_LEFT:
			_sposta(e.relative)
		else:
			giro += e.relative.x * 0.25
			incl += e.relative.y * 0.2
		_limita()
