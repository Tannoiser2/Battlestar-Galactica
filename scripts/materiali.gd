class_name Materiali
extends RefCounted
## Materiali delle navi: pannelli e usura calcolati, luci soffuse (niente bianchi bruciati).
const COD := "shader_type spatial;
uniform vec3 colore : source_color = vec3(0.5);
uniform float pannelli = 1.0;
uniform float scala = 5.0;
uniform float usura = 0.25;
uniform float lucido = 0.35;
varying vec3 pl; varying vec3 nl;
float h(vec2 p){ return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n2(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void vertex(){ pl = VERTEX; nl = NORMAL; }
void fragment(){
	vec3 a = abs(nl);
	vec2 uv = a.y > a.x && a.y > a.z ? pl.xz : (a.x > a.z ? pl.zy : pl.xy);
	vec2 g = uv * scala; g.x += floor(g.y) * 0.37;
	vec2 c = floor(g), f = fract(g);
	float bordo = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float riga = 1.0 - smoothstep(0.02, 0.07, bordo);
	float t = 1.0 + (h(c) - 0.5) * 0.35 * pannelli;
	float s = n2(uv * 9.0) * 0.6 + n2(uv * 27.0) * 0.4;
	vec3 col = colore * t * mix(1.0, 0.45 + s, usura);
	col = mix(col, col * 0.3, riga * pannelli);
	ALBEDO = col; METALLIC = 0.15; ROUGHNESS = 1.0 - lucido * (1.0 - s * 0.6);
	EMISSION = col * 0.06;
}"
const COD_LUCE := "shader_type spatial; render_mode unshaded;
uniform vec3 colore : source_color; uniform float forza = 1.0; uniform float respiro = 0.0;
void fragment(){ float f = 0.45 + 0.55 * pow(abs(dot(NORMAL, VIEW)), 1.4); ALBEDO = colore * f * forza * (1.0 + respiro * 0.3 * sin(TIME * 2.3)); }"
static var cache := {}

static func dai(nome: String, lato: String, roccia := false) -> ShaderMaterial:
	var k := nome + lato + str(roccia)
	if cache.has(k):
		return cache[k]
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	var luce := nome in ["luce", "motore", "vetro"]
	m.shader.code = COD_LUCE if luce else COD
	var L := {"scafo": Color("8c8471"), "scuro": Color("23292d"), "accento": Color("c9601a"), "luce": Color("f0b765"), "vetro": Color("5a8791"), "motore": Color("ff9b4a")}
	var C := {"corallo": Color("7fa394"), "scuro": Color("173a3a"), "luce": Color("8af0cf"), "vetro": Color("2f9f8a"), "motore": Color("66e8c8"), "scafo": Color("7fa394"), "accento": Color("b8574f")}
	m.set_shader_parameter("colore", Color("5c5650") if roccia else (L if lato == "L" else C).get(nome, Color.GRAY))
	if luce:
		m.set_shader_parameter("forza", 0.95)
		m.set_shader_parameter("respiro", 1.0 if lato == "C" else 0.0)
	else:
		m.set_shader_parameter("pannelli", 0.0 if roccia or lato == "C" else 1.0)
		m.set_shader_parameter("usura", 0.75 if roccia else 0.4)
		m.set_shader_parameter("lucido", 0.1 if roccia else 0.5 if lato == "C" else 0.3)
	cache[k] = m
	return m

## Modelli GLB forniti, mantenendo texture e materiali. Le sei classi usano i due caccia disponibili.
static func modello(nome: String, lato: String, roccia := false) -> Node3D:
	# la base stellare è il disegno della sua mappa, con lo spessore: coincide per forza con torrette e tubi
	if nome == "guglia":
		return _base_stellare()
	if not roccia:
		var file := ""
		if nome == "cantiere":
			file = "galactica"
		elif nome in ["cesello", "maglio", "trivella"]:
			file = "viper"
		elif nome in ["eco", "canone", "requiem"]:
			file = "horizon"
		if not file.is_empty():
			var percorso := "res://assets/mesh/%s.glb" % file
			var scena: PackedScene = load(percorso)
			if scena:
				var radice := Node3D.new()
				var modello_utente: Node3D = scena.instantiate()
				radice.add_child(modello_utente)
				# il muso di tutte le navi guarda +x, come sulla mappa
				if file == "galactica":
					# grande quanto il disegno; schiacciata perché in prospettiva non scivoli via dalle sue caselle
					modello_utente.rotation_degrees.y = 180
					_stendi(modello_utente, 25.0, 0.3, 1.18)   # 1.18: le capsule sopra i tubi disegnati
				elif file == "viper":
					modello_utente.rotation_degrees.y = 180
				return radice
	var n: Node3D = load("res://assets/modelli/%s.glb" % nome).instantiate()
	for x in n.find_children("*", "MeshInstance3D", true, false):
		for i in x.mesh.get_surface_count():
			x.set_surface_override_material(i, dai(x.mesh.surface_get_material(i).resource_name, lato, roccia))
	return n

## Scala il modello fino a `lungo` unità in pianta, lo centra e ne porta la cima appena sotto il tavolo.
static func _stendi(m: Node3D, lungo: float, alto := 1.0, largo := 1.0) -> void:
	var box := _ingombro(m, m.transform)
	var k := lungo / maxf(box.size.x, box.size.z)
	m.scale *= Vector3(k, k * alto, k * largo)
	box = _ingombro(m, m.transform)
	m.position -= Vector3(box.get_center().x, box.end.y + 0.05, box.get_center().z)

static func _ingombro(n: Node, t: Transform3D) -> AABB:
	var box := AABB()
	if n is MeshInstance3D:
		box = t * n.mesh.get_aabb()
	for c in n.get_children():
		if c is Node3D:
			var b := _ingombro(c, t * c.transform)
			if b.size != Vector3.ZERO:
				box = b if box.size == Vector3.ZERO else box.merge(b)
	return box

static func _base_stellare() -> Node3D:
	var tex := MappaScansione.texture(1)
	var c: Vector2 = MappaScansione.CENTRI[1]
	var radice := Node3D.new()
	var punto := func(px: Vector2, y: float) -> Vector3:
		var v := MappaScansione.offset_mondo(1, px)
		return Vector3(v.x, y, v.y)
	var giro := func(k: int, r: float) -> Vector2:
		return c + Vector2.from_angle(TAU * k / 64.0) * r
	# la faccia di sopra: il disco stampato e le due bocche dei tubi
	var sopra := SurfaceTool.new()
	sopra.begin(Mesh.PRIMITIVE_TRIANGLES)
	var facce := []
	for k in 64:
		facce.append([c, giro.call(k, 445.0), giro.call(k + 1, 445.0)])
	for y in [[370.0, 410.0], [1280.0, 1320.0]]:
		var a := Vector2(565, y[0])
		var b := Vector2(685, y[0])
		var d := Vector2(565, y[1])
		var e := Vector2(685, y[1])
		facce.append([a, b, e])
		facce.append([a, e, d])
	for f in facce:
		for px in f:
			sopra.set_uv(px / tex.get_size())
			sopra.add_vertex(punto.call(px, -0.05))
	var disegno := StandardMaterial3D.new()
	disegno.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disegno.albedo_texture = tex
	disegno.albedo_color = Color(0.8, 0.83, 0.86)
	disegno.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := MeshInstance3D.new()
	m.mesh = sopra.commit()
	m.material_override = disegno
	radice.add_child(m)
	# il corpo: due dischi uno sull'altro, uniti dal fusto
	var sotto := SurfaceTool.new()
	sotto.begin(Mesh.PRIMITIVE_TRIANGLES)
	sotto.set_smooth_group(-1)
	var profilo := [[445.0, -0.05], [445.0, -0.35], [180.0, -0.8], [110.0, -1.2], [360.0, -1.45], [360.0, -1.65], [0.0, -2.0]]
	for i in profilo.size() - 1:
		var su: Array = profilo[i]
		var giu: Array = profilo[i + 1]
		for k in 64:
			var v := [punto.call(giro.call(k, su[0]), su[1]), punto.call(giro.call(k + 1, su[0]), su[1]),
				punto.call(giro.call(k + 1, giu[0]), giu[1]), punto.call(giro.call(k, giu[0]), giu[1])]
			for j in [0, 1, 2, 0, 2, 3]:
				sotto.add_vertex(v[j])
	sotto.generate_normals()
	var scafo := StandardMaterial3D.new()
	scafo.albedo_color = Color("8d949b")
	scafo.metallic = 0.3
	scafo.roughness = 0.55
	scafo.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := MeshInstance3D.new()
	n.mesh = sotto.commit()
	n.material_override = scafo
	radice.add_child(n)
	return radice
