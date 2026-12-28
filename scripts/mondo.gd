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
	suolo.clear()   # le quote degli scafi della partita precedente non devono restare
	spari.clear()
	torrette.clear()
	fuochi.clear()
	rocce_nodi.clear()
	var S := regia.R.S
	Regole.usa(S)
	# i fogli stampati sul tavolo
	var fogli: Array = S.get("fogli", ["vuoto"])
	for k in fogli.size():
		var r := MappaScansione.rettangolo(k)
		var pm := PlaneMesh.new()
		pm.size = r.size
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = MappaScansione.texture("vuoto")  # le navi madri sono i modelli 3D
		m.albedo_color = Color(0.82, 0.84, 0.9)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mi.material_override = m
		mi.position = p3(r.position + r.size / 2, -0.01)
		fissi.add_child(mi)
	for m in S["madri"]:
		var nodo := Node3D.new()
		fissi.add_child(nodo)
		madri[m["id"]] = nodo
		if m["tipo"] == "galactica":
			# lungo l'asse x del modello, girato per avere la prua verso est come sul foglio; metà sopra e metà sotto il piano
			_nave_madre(nodo, m, "galactica", Basis(Vector3.UP, PI), 0.5, false)
		else:
			# due piatti uniti: metà sopra e metà sotto il piano della mappa
			_nave_madre(nodo, m, "basestar", Basis.IDENTITY, 0.5, true)
		_campiona(nodo)
		for i in m["torrette"].size():
			var t: Dictionary = m["torrette"][i]
			var tr := _torretta(m["lato"])
			# attaccata al modello: sul punto dello scafo più vicino al centro dell'esagono
			tr.position = attacca(Hex.centro(Regole.pos(t))) - Vector3(0, 0.04, 0)
			nodo.add_child(tr)
			torrette["%s:T%d" % [m["id"], i]] = tr
		for i in m["baie"].size():
			for j in 5:
				var f := _particelle(22, 0.9, Color(1.0, 0.5, 0.15, 0.7), 0.28)
				f.direction = Vector3.UP
				f.spread = 25
				f.initial_velocity_min = 0.4
				f.initial_velocity_max = 1.1
				f.emitting = false
				var hb := Hex.centro(Vector2i(m["baie"][i]["hex"][j][0], m["baie"][i]["hex"][j][1]))
				f.position = attacca(hb) + Vector3(0, 0.1, 0)
				nodo.add_child(f)
				fuochi["%s:B%d:%d" % [m["id"], i, j]] = f
		for i in m["tubi"].size():
			var f := _particelle(22, 0.9, Color(1.0, 0.5, 0.15, 0.7), 0.28)
			f.direction = Vector3.UP
			f.spread = 25
			f.initial_velocity_min = 0.4
			f.initial_velocity_max = 1.1
			f.emitting = false
			f.position = attacca(Hex.centro(Regole.pos(m["tubi"][i]))) + Vector3(0, 0.1, 0)
			nodo.add_child(f)
			fuochi["%s:U%d" % [m["id"], i]] = f
	_rocce(S)
	for s in S["navi"]:
		var o := Node3D.new()
		fissi.add_child(o)
		var corpo := Materiali.modello(s["classe"], s["lato"])
		o.add_child(corpo)
		var base := MeshInstance3D.new()
		base.mesh = esagono(0.95, 0.07)
		base.position.y = 0.03
		base.material_override = mat(Color(Tema.lato(s["lato"]), 0.85))
		o.add_child(base)
		var fiamme := []
		var zz: Array = [-0.17, 0.17] if s["lato"] == "L" else [0.0]
		for z in zz:
			var f := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.07
			cm.height = 1.0
			cm.radial_segments = 8
			f.mesh = cm
			f.rotation_degrees.z = 90
			f.material_override = mat(Color(1.0, 0.55, 0.2, 0.5) if s["lato"] == "L" else Color(1.0, 0.3, 0.2, 0.45), true)
			f.set_meta("z", z)
			corpo.add_child(f)
			fiamme.append(f)
		var fumo := _particelle(26, 0.9, Color(0.35, 0.33, 0.32, 0.4), 0.16, false)
		fumo.local_coords = false
		fumo.emitting = false
		o.add_child(fumo)
		fumo.position.y = QUOTA
		var scia := MeshInstance3D.new()
		scia.mesh = ImmediateMesh.new()
		scia.material_override = _mat_scia(Tema.lato(s["lato"]))
		scia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(scia)
		navi[s["id"]] = {"n": o, "corpo": corpo, "fiamme": fiamme, "fumo": fumo, "scia": scia, "y": QUOTA}
	inquadra()

## quota di volo dei caccia, appena sopra il tavolo (sopra le navi madri salgono sullo scafo)
const QUOTA := 0.55
## altezza delle navi madri, a celle di un quarto d'unità (dal modello 3D)
const RES := 4.0
var suolo := {}
var torrette := {}
var fuochi := {}
var rocce_nodi := []

func _torretta(lato: String) -> Node3D:
	var n := Node3D.new()
	var cupola := MeshInstance3D.new()
	var sf := SphereMesh.new()
	sf.radius = 0.32
	sf.height = 0.32
	sf.is_hemisphere = true
	cupola.mesh = sf
	cupola.material_override = Materiali.dai("scafo", lato)
	n.add_child(cupola)
	for z in [-0.08, 0.08]:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.035
		cm.height = 0.55
		c.mesh = cm
		c.rotation_degrees.z = 90
		c.position = Vector3(0.3, 0.16, z)
		c.material_override = Materiali.dai("scuro", lato)
		c.name = "canna"
		n.add_child(c)
	var luce := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.07
	lm.height = 0.14
	luce.mesh = lm
	luce.position.y = 0.3
	luce.material_override = mat(Tema.lato(lato))
	luce.name = "luce"
	n.add_child(luce)
	var fumo := _particelle(18, 1.2, Color(0.25, 0.24, 0.24, 0.5), 0.22, false)
	fumo.direction = Vector3.UP
	fumo.spread = 20
	fumo.initial_velocity_min = 0.3
	fumo.initial_velocity_max = 0.7
	fumo.emitting = false
	fumo.name = "fumo"
	n.add_child(fumo)
	return n

func _rocce(S: Dictionary) -> void:
	for x in rocce_nodi:
		x.queue_free()
	rocce_nodi.clear()
	for x in S["rocce"]:
		var h := absi(x[0] * 7 + x[1] * 13)
		for i in 3:
			var n := Materiali.modello("roccia%d" % ((h + i) % 3), "L", true)
			fissi.add_child(n)
			rocce_nodi.append(n)
			n.position = p3(Hex.centro(Vector2i(x[0], x[1]))) + Vector3(cos(h + i * 2.1) * 0.42, 0.25 + 0.3 * sin(h * 1.7 + i * 2.0), sin(h + i * 2.1) * 0.42)
			n.rotation = Vector3(h, i * 2, h * 0.3)
			n.scale = Vector3.ONE * (0.95 if i == 0 else 0.5)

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

func inquadra(zona := Rect2()) -> void:
	giro = 90.0
	incl = 58.0
	if zona.size == Vector2.ZERO:
		centro = p3(Hex.centro(Regole.da_colonna(Regole.W / 2, Regole.H / 2)))
		dist = 30.0 + Regole.W * 1.05
	else:
		centro = p3(zona.position + zona.size / 2)
		dist = clampf(maxf(zona.size.x * 1.05, zona.size.y * 1.6) + 8.0, 16.0, 100.0)
	centro += Vector3(1.5, 0, 2.5)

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
		x["n"].get_child(0).rotation.y = -deg_to_rad(o["a"])
		var c: Node3D = x["corpo"]
		# sopra uno scafo il caccia sale dolcemente, poi riscende
		var voluta := maxf(QUOTA, altezza(o["p"], false) + 0.45)
		x["y"] = lerpf(x["y"], voluta, 1.0 - exp(-d * 6.0)) if o["vola"] else voluta
		c.position.y = x["y"]
		c.basis = (Basis(Vector3.UP, -deg_to_rad(o["a"])) * Basis(Vector3.RIGHT, deg_to_rad(o["roll"]))).scaled(Vector3.ONE * 1.25)
		# fiamma lunga quanto il movimento del turno: più caselle, più spinta
		var lf: float = (0.3 + 0.2 * mini(int(o["passi"]), 9) if o["vola"] else 0.15) * randf_range(0.9, 1.08)
		for f in x["fiamme"]:
			f.scale = Vector3(1, lf, 1)
			f.position = Vector3(-0.62 - lf / 2, 0, f.get_meta("z"))
		_scia(x, id)
		x["fumo"].emitting = o["vista"] and regia.pv.get(id, 99) <= 12
	var S := regia.R.S
	for m in S["madri"]:
		var giu := regia.caduti.has(m["id"])
		for ti in m["torrette"].size():
			var k := "%s:T%d" % [m["id"], ti]
			var tr: Node3D = torrette.get(k)
			if tr == null:
				continue
			var las: int = regia.pv.get(k, 2)
			tr.rotation.y = -deg_to_rad(Hex.angolo(m["torrette"][ti]["dir"]))
			tr.get_node("luce").visible = las > 0 and not giu
			tr.get_node("fumo").emitting = (las < 2 or giu) and visible
			for c in tr.get_children():
				if c.name.begins_with("canna"):
					c.visible = las > 0
		for bi in m["baie"].size():
			var b: Dictionary = m["baie"][bi]
			for j in 5:
				var f: CPUParticles3D = fuochi.get("%s:B%d:%d" % [m["id"], bi, j])
				if f:
					f.emitting = visible and (giu or j < Regole.fuochi(b))
		for ui in m["tubi"].size():
			var f: CPUParticles3D = fuochi.get("%s:U%d" % [m["id"], ui])
			if f:
				f.emitting = visible and (giu or m["tubi"][ui]["fuoco"] > 0)
	if rocce_nodi.size() != S["rocce"].size() * 3:
		_rocce(S)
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
		if s["arma"] == "siluro":
			q += s["arco"] * sin(PI * u) * 0.4
		var prec: Vector3 = s["n"].position
		s["n"].position = q
		var dir := (pa - da) if s["arma"] == "laser" else (q - prec)
		if dir.length() > 0.001:
			s["n"].look_at(q + dir, Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT)

func _punto(id: String) -> Vector3:
	var p: Vector2 = regia.dove(id)["p"]
	if navi.has(id):
		return p3(p, navi[id]["y"])
	return p3(p, altezza(p) + 0.3)

func _sparo(c: Dictionary, dur: float) -> void:
	if not visible:
		return
	var n := Node3D.new()
	fx.add_child(n)
	var da := _punto(c["da"])
	n.position = da
	var lega: bool = str(c["da"])[0] == "L" or str(c["da"]).begins_with("ML")
	var col := Color(1.0, 0.7, 0.28) if lega else Color(1.0, 0.22, 0.16)
	if c["arma"] == "laser":
		for z in [-0.12, 0.12]:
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
					if i % 2 == 0:
						var h := p3(Hex.centro(Vector2i(m["hex"][i][0], m["hex"][i][1])), 0.4)
						get_tree().create_timer(i * 0.04).timeout.connect(_botto.bind(h, 2.0))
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
		n.position = p3(Hex.centro(s["c"]), maxf(QUOTA, altezza(Hex.centro(s["c"])) + 0.45))
		n.rotation_degrees.y = -60.0 * s["p"]
		n.scale = Vector3.ONE * 1.25

func _limita() -> void:
	dist = clampf(dist, 6.0, 110.0)
	incl = clampf(incl, 12.0, 89.0)
	centro.x = clampf(centro.x, 0, Hex.S3 * Regole.W + 1)
	centro.z = clampf(centro.z, 0, 26)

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


## Sagome delle navi madri sul foglio (unità del tavolo dall'angolo del foglio): dove deve stare il modello.
const SAGOMA := {"galactica": Rect2(6.125, 7.55, 25.0, 10.85), "basestar": Rect2(7.95, 3.375, 20.5, 19.175)}

## Modello di una nave madre girato con `giro`, in scala uniforme sulla sagoma disegnata, centrato su di essa.
## `fondo` è la frazione dell'altezza che resta sotto il piano della mappa. Con `disegno` il dorso riceve la
## scansione FASA proiettata dall'alto (per i modelli senza texture).
func _nave_madre(nodo: Node3D, m: Dictionary, file: String, giro: Basis, fondo: float, disegno: bool) -> void:
	var radice := Node3D.new()
	nodo.add_child(radice)
	var g: Node3D = load("res://assets/mesh/%s.glb" % file).instantiate()
	radice.add_child(g)
	g.basis = giro
	var box := AABB()
	var primo := true
	for x in g.find_children("*", "MeshInstance3D", true, false):
		var mi := x as MeshInstance3D
		var b := (Transform3D(giro, Vector3.ZERO) * _relativa(mi, g)) * mi.get_aabb()
		box = b if primo else box.merge(b)
		primo = false
	var r: Rect2 = SAGOMA[file]
	# la base stella in scala uniforme; il Galactica lungo e largo quanto il disegno (altezza in proporzione alla lunghezza)
	var k := maxf(r.size.x / box.size.x, r.size.y / box.size.z)
	var sc := Vector3.ONE * k
	if file == "galactica":
		sc = Vector3(r.size.x / box.size.x, r.size.x / box.size.x, r.size.y / box.size.z)
	g.basis = Basis.from_scale(sc) * giro
	var dove := MappaScansione.rettangolo(int(m["foglio"])).position + r.get_center()
	var c := box.get_center() * sc
	radice.position = p3(dove, 0.0) - Vector3(c.x, (box.position.y + box.size.y * fondo) * sc.y, c.z)
	if disegno:
		var mat := ShaderMaterial.new()
		mat.shader = _shader_dorso()
		var fr := MappaScansione.rettangolo(int(m["foglio"]))
		mat.set_shader_parameter("scansione", MappaScansione.sagoma("cylon"))
		mat.set_shader_parameter("origine", fr.position)
		mat.set_shader_parameter("misura", fr.size)
		for x in g.find_children("*", "MeshInstance3D", true, false):
			(x as MeshInstance3D).material_override = mat

static var _sh: Shader
## Scafo grigio con il disegno della scansione proiettato dall'alto sulle facce rivolte in su.
static func _shader_dorso() -> Shader:
	if _sh == null:
		_sh = Shader.new()
		_sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D scansione : source_color, filter_linear_mipmap;
uniform vec2 origine;
uniform vec2 misura;
varying vec3 mondo;
varying vec3 nmondo;
void vertex() {
	mondo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nmondo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 uv = (mondo.xz - origine) / misura;
	vec4 t = texture(scansione, uv);
	float su = smoothstep(0.15, 0.6, nmondo.y) * t.a;
	vec3 base = vec3(0.46, 0.47, 0.5);
	ALBEDO = mix(base, t.rgb * 0.72, su);
	ROUGHNESS = 0.8;
	METALLIC = 0.1;
}
"""
	return _sh

func _relativa(n: Node3D, radice: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var x: Node = n
	while x != null and x != radice:
		if x is Node3D:
			t = (x as Node3D).transform * t
		x = x.get_parent()
	return t


## Altezza delle navi madri nel punto p del tavolo (0 fuori dagli scafi).
func altezza(p: Vector2, intorno := true) -> float:
	var c := Vector2i(floori(p.x * RES), floori(p.y * RES))
	if not intorno:
		return suolo.get(c, 0.0)
	var h := 0.0
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			h = maxf(h, suolo.get(c + Vector2i(dx, dy), 0.0))
	return h

## Punto dello scafo più vicino a p (in pianta), con la sua quota: lì si attaccano torrette e fuochi.
func attacca(p: Vector2) -> Vector3:
	var c := Vector2i(floori(p.x * RES), floori(p.y * RES))
	if suolo.get(c, 0.0) > 0.05:
		return p3(p, suolo[c])
	var meglio := Vector2i(-99999, 0)
	var dm := INF
	var r := int(1.6 * RES)
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			var k := c + Vector2i(dx, dy)
			if suolo.get(k, 0.0) > 0.05:
				var dd := dx * dx + dy * dy
				if dd < dm:
					dm = dd
					meglio = k
	if meglio.x == -99999:
		return p3(p, 0.0)
	var q := (Vector2(meglio) + Vector2(0.5, 0.5)) / RES
	return p3(q, suolo[meglio])

## Registra la quota più alta dei modelli di una nave madre, cella per cella.
func _campiona(nodo: Node3D) -> void:
	for x in nodo.find_children("*", "MeshInstance3D", true, false):
		var mi := x as MeshInstance3D
		if mi.mesh == null:
			continue
		var t := _relativa(mi, fissi)
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var w := PackedVector3Array()
			w.resize(v.size())
			for i in v.size():
				w[i] = t * v[i]
				_alza(w[i])
			# anche i centri dei triangoli, per non lasciare buchi sulle facce grandi
			for i in range(0, idx.size() - 2, 3):
				_alza((w[idx[i]] + w[idx[i + 1]] + w[idx[i + 2]]) / 3.0)

func _alza(q: Vector3) -> void:
	var c := Vector2i(floori(q.x * RES), floori(q.z * RES))
	if q.y > suolo.get(c, 0.0):
		suolo[c] = q.y

## Materiale della scia: colore del lato, trasparenza dai vertici, luce che si somma.
func _mat_scia(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(c.lightened(0.25), 1.0)
	return m

## Scia nel replay: un nastro dietro al caccia che sfuma poco alla volta.
func _scia(x: Dictionary, id: String) -> void:
	var punti: Array = regia.scie.get(id, [])
	var adesso := regia.orologio
	var im: ImmediateMesh = x["scia"].mesh
	im.clear_surfaces()
	if punti.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in punti.size():
		var p2: Vector2 = punti[i][0]
		var p := p3(p2, maxf(QUOTA, altezza(p2, false) + 0.45) - 0.05)
		var a := clampf(1.0 - (adesso - float(punti[i][1])) / Regia.SCIA, 0.0, 1.0)
		var dv: Vector2 = punti[mini(i + 1, punti.size() - 1)][0] - punti[maxi(i - 1, 0)][0]
		var lato := Vector3(-dv.y, 0, dv.x).normalized() * (0.05 + 0.17 * a)
		var col := Color(1, 1, 1, a * 0.75)
		im.surface_set_color(col)
		im.surface_add_vertex(p - lato)
		im.surface_set_color(col)
		im.surface_add_vertex(p + lato)
	im.surface_end()
