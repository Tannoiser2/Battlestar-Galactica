class_name Regia
extends Node
## Il tempo della scena, uguale per la vista 3D e per quella 2D. "tempo" conta i turni: 3.4 = quarto turno, al 40%.
## In partita ci si ferma a fine manovra e poi si spara; nel replay il tempo scorre senza soste e gli spari partono in volo.
signal sparo(colpo: Dictionary, durata: float)
signal scoppio(id: String, grande: int)
signal finito

var R: Regole
var tempo := 0.0
var fino := 0.0
var vel := 0.0
var replay := false
var coda := []      # [secondi, colpo]
var attivi := []    # spari in volo: {c, t, d}
var urti := []      # [tempo, evento]
var caduti := {}
var pv := {}
var orologio := 0.0
var _occupata := false
var _sparati := -1

func imposta(reg: Regole) -> void:
	R = reg
	tempo = R.S["storia"].size()
	fino = tempo
	vel = 0.0
	replay = false
	coda.clear()
	attivi.clear()
	urti.clear()
	caduti.clear()
	_occupata = false
	for n in R.S["navi"]:
		pv[n["id"]] = n["pv"]
		if not n["viva"]:
			caduti[n["id"]] = true
	for m in R.S["madri"]:
		if not m["viva"]:
			caduti[m["id"]] = true
		for i in 3:
			pv["%s:N%d" % [m["id"], i]] = m["nuclei"][i]["pv"]
			pv["%s:T%d" % [m["id"], i]] = m["torrette"][i]["pv"]

func occupata() -> bool:
	return _occupata

func manovra() -> void:
	var k: int = R.S["storia"].size() - 1
	tempo = k
	fino = k + 1
	vel = 1.0 / 2.6
	_occupata = true
	_metti_urti(k)
	Suoni.suona("motori")

func _metti_urti(k: int) -> void:
	for u in R.S["storia"][k]["urti"]:
		if u["causa"] == "roccia":
			urti.append([k + float(u["quando"]) * 0.98, u])

func fuoco() -> void:
	_occupata = true
	_spari(R.S["storia"].size() - 1, 0.16)

func _spari(k: int, passo: float) -> void:
	var t := orologio + 0.1
	for c in R.S["storia"][k]["colpi"]:
		coda.append([t, c])
		t += passo
	if R.S["storia"][k].has("madre"):
		coda.append([t + 1.0, {"madre": R.S["storia"][k]["madre"]}])

func avvia_replay() -> void:
	caduti.clear()
	coda.clear()
	attivi.clear()
	urti.clear()
	for n in R.S["navi"]:
		pv[n["id"]] = Regole.CLASSI[n["classe"]]["scafo"]
	for k in pv:
		if ":" in k:
			pv[k] = Regole.PV_NUCLEO if ":N" in k else Regole.PV_TORRETTA
	tempo = 0.0
	fino = R.S["storia"].size() + 0.9
	vel = 1.0 / 2.3
	replay = true
	_occupata = true
	_sparati = -1
	for k in R.S["storia"].size():
		_metti_urti(k)

func ferma_replay() -> void:
	imposta(R)
	finito.emit()

func _process(d: float) -> void:
	orologio += d
	if not _occupata:
		return
	if tempo < fino:
		tempo = minf(fino, tempo + d * vel)
	if replay:
		var k := int(tempo + 0.12) - 1   # i colpi partono appena prima di fine manovra, senza fermare il volo
		if k > _sparati and k < R.S["storia"].size():
			_sparati = k
			var n: int = R.S["storia"][k]["colpi"].size()
			_spari(k, minf(0.16, 1.3 / maxf(1, n)))
	for u in urti.duplicate():
		if tempo >= u[0]:
			urti.erase(u)
			_colpisci(u[1]["nave"], u[1])
	for c in coda.duplicate():
		if orologio >= c[0]:
			coda.erase(c)
			if c[1].has("madre"):
				caduti[c[1]["madre"]] = true
				scoppio.emit(c[1]["madre"], 3)
				Suoni.suona("esplosione", 6.0, 0.6)
				continue
			var dur := 0.34 if c[1]["arma"] == "laser" else 0.95
			attivi.append({"c": c[1], "t": 0.0, "d": dur})
			sparo.emit(c[1], dur)
			Suoni.suona("laser" if c[1]["arma"] == "laser" else "missile", -3.0, randf_range(0.9, 1.1) * (1.0 if str(c[1]["da"])[0] == "L" else 1.25))
	for a in attivi.duplicate():
		a["t"] += d
		if a["t"] >= a["d"]:
			attivi.erase(a)
			if a["c"]["ok"]:
				_colpisci(a["c"]["a"], a["c"])
	if tempo >= fino and coda.is_empty() and attivi.is_empty() and urti.is_empty():
		_occupata = false
		replay = false
		finito.emit()

func _colpisci(id: String, e: Dictionary) -> void:
	if pv.has(id):
		pv[id] = maxi(0, pv[id] - int(e.get("danno", 0)))
	var giu: int = e.get("giu", 0)
	if giu and not ":" in id:
		caduti[id] = true
		pv[id] = 0
	scoppio.emit(id, 2 if giu else 1)
	Suoni.suona("esplosione" if giu else "colpito", 0.0, randf_range(0.85, 1.1))

func _via(id: String, k: int) -> Array:
	if k < 0 or k >= R.S["storia"].size():
		return []
	return R.S["storia"][k]["mosse"].get(id, [])

## Dove si trova adesso qualcosa: {p: Vector2 sul piano, a: angolo in gradi, rollio, beccheggio, vista, boost}
func dove(id: String) -> Dictionary:
	var o := {"p": Vector2.ZERO, "a": 0.0, "roll": 0.0, "bec": 0.0, "vista": true, "boost": 0.0, "vola": false}
	if ":" in id:
		o["p"] = Hex.centro(Regole.pos(R.parte(id)))
		return o
	if id[0] == "M":
		for m in R.S["madri"]:
			if m["id"] == id:
				o["p"] = Hex.centro(Regole.pos(m))
		return o
	var n := R.nave(id)
	var tot: int = R.S["storia"].size()
	var k := mini(int(tempo), tot - 1)
	var via := _via(id, k)
	if tot == 0 or (not replay and tempo >= tot):
		o["p"] = Hex.centro(Regole.pos(n))
		o["a"] = Hex.angolo(n["prua"])
		o["vista"] = not caduti.has(id)
		return o
	if via.is_empty():
		o["vista"] = false
		via = _via(id, k - 1)
		if via.is_empty():
			return o
		o["p"] = Hex.centro(Vector2i(via[-1][0], via[-1][1]))
		return o
	o["vista"] = not caduti.has(id)
	var u := clampf(tempo - k, 0.0, 1.0)
	o["boost"] = 1.0 if R.S["storia"][k]["boost"].has(id) else 0.0
	var cp := func(x): return Hex.centro(Vector2i(x[0], x[1]))
	if via.size() == 1:
		o["p"] = cp.call(via[0])
		o["a"] = Hex.angolo(via[0][2])
		return o
	o["vola"] = u < 1.0
	var f := u * (via.size() - 1)
	var i := mini(int(f), via.size() - 2)
	var w := f - i
	var prima := _via(id, k - 1)
	var dopo := _via(id, k + 1) if replay else []
	var p1: Vector2 = cp.call(via[i])
	var p2: Vector2 = cp.call(via[i + 1])
	var p0: Vector2 = cp.call(via[i - 1]) if i > 0 else cp.call(prima[-2]) if prima.size() > 1 else p1 - Vector2.from_angle(deg_to_rad(Hex.angolo(via[0][2]))) * 1.7
	var p3: Vector2 = cp.call(via[i + 2]) if i + 2 < via.size() else cp.call(dopo[1]) if dopo.size() > 1 else p2 + Vector2.from_angle(deg_to_rad(Hex.angolo(via[-1][2]))) * 1.7
	o["p"] = p1.cubic_interpolate(p2, p0, p3, w)
	var a1 := deg_to_rad(Hex.angolo(via[i][2]))
	var a2 := deg_to_rad(Hex.angolo(via[i + 1][2]))
	if p1 == p2:
		o["bec"] = w * 180.0   # ribaltamento: mezzo giro della morte
		o["a"] = rad_to_deg(a1) if w < 1.0 else rad_to_deg(a2)
		if w > 0.5:
			o["roll"] = (w - 0.5) * 360.0
	else:
		o["a"] = rad_to_deg(lerp_angle(a1, a2, smoothstep(0.0, 1.0, w)))
		o["roll"] = rad_to_deg(angle_difference(a1, a2)) * sin(PI * w) * 0.6
	return o
