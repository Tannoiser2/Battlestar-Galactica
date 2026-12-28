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
	_curve.clear()
	tempo = R.S["storia"].size()
	fino = tempo
	vel = 0.0
	replay = false
	coda.clear()
	attivi.clear()
	urti.clear()
	caduti.clear()
	_occupata = false
	pv.clear()
	for n in R.S["navi"]:
		pv[n["id"]] = Regole.fusoliera(n)
		if not n["viva"]:
			caduti[n["id"]] = true
	for m in R.S["madri"]:
		if not m["viva"]:
			caduti[m["id"]] = true
		for i in m["torrette"].size():
			pv["%s:T%d" % [m["id"], i]] = m["torrette"][i]["laser"]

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
		urti.append([k + float(u.get("quando", 1.0)) * 0.98, u])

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
	_curve.clear()
	caduti.clear()
	coda.clear()
	attivi.clear()
	urti.clear()
	for k in pv:
		pv[k] = 2 if ":" in k else 24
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

## scie del replay, condivise dalle due viste: id -> [[punto sul piano, orologio]]
var scie := {}
const SCIA := 2.2

func _process(d: float) -> void:
	orologio += d
	_scie()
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
			var dur := 0.34 if c[1]["arma"] == "laser" else 0.85
			attivi.append({"c": c[1], "t": 0.0, "d": dur})
			sparo.emit(c[1], dur)
			Suoni.suona("laser" if c[1]["arma"] == "laser" else "missile", -3.0, randf_range(0.9, 1.1) * (1.0 if str(c[1]["da"])[0] == "L" or str(c[1]["da"]).begins_with("ML") else 1.25))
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
	if pv.has(id) and e.has("pv"):
		pv[id] = int(e["pv"])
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
	var o := {"p": Vector2.ZERO, "a": 0.0, "roll": 0.0, "bec": 0.0, "vista": true, "boost": 0.0, "vola": false, "passi": 0}
	if id.begins_with("A:"):
		o["p"] = Hex.centro(R.pos_di(id))
		return o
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
		o["vista"] = not caduti.has(id) and n["viva"] and n["dove"] in ["volo", "tubo"]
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
	var cv := _curva(id, k)
	o["passi"] = cv["passi"]
	var lens: PackedFloat32Array = cv["lens"]
	var pts: PackedVector2Array = cv["pts"]
	var a_fine := Hex.angolo(int(via[-1][2]))
	if cv["L"] < 0.01:
		# solo virate sul posto: la prua gira piano
		o["p"] = pts[0]
		o["a"] = rad_to_deg(lerp_angle(deg_to_rad(Hex.angolo(int(via[0][2]))), deg_to_rad(a_fine), smoothstep(0.0, 1.0, u)))
		return o
	o["vola"] = u < 1.0
	# velocità costante lungo la curva, così il replay scorre senza strappi
	var sd: float = u * cv["L"]
	var j := lens.bsearch(sd)
	j = clampi(j, 1, pts.size() - 1)
	var w := (sd - lens[j - 1]) / maxf(lens[j] - lens[j - 1], 0.0001)
	o["p"] = pts[j - 1].lerp(pts[j], w)
	# prua lungo la tangente della traiettoria, mediata su un tratto per non tremolare
	var t := _tangente(pts, lens, sd)
	var a := t.angle()
	# alla fine si allinea con la prua registrata
	var b := smoothstep(0.85, 1.0, u)
	a = lerp_angle(a, deg_to_rad(a_fine), b)
	o["a"] = rad_to_deg(a)
	# rollio dolce, proporzionale alla curvatura e limitato
	var t2 := _tangente(pts, lens, minf(sd + 0.9, cv["L"]))
	var t1 := _tangente(pts, lens, maxf(sd - 0.9, 0.0))
	o["roll"] = clampf(rad_to_deg(angle_difference(t1.angle(), t2.angle())) * 0.35, -18.0, 18.0) * (1.0 - b)
	return o

var _curve := {}

## Traiettoria liscia del turno k: punti campionati e lunghezze cumulate (in cache).
func _curva(id: String, k: int) -> Dictionary:
	var chiave := "%s:%d:%d" % [id, k, 1 if replay else 0]
	if _curve.has(chiave):
		return _curve[chiave]
	var via := _via(id, k)
	var cp := func(x): return Hex.centro(Vector2i(x[0], x[1]))
	var nodi: Array[Vector2] = []
	for x in via:
		var c: Vector2 = cp.call(x)
		if nodi.is_empty() or nodi[-1].distance_to(c) > 0.01:
			nodi.append(c)
	var pts := PackedVector2Array()
	var lens := PackedFloat32Array()
	if nodi.size() < 2:
		pts.append(nodi[0] if not nodi.is_empty() else Vector2.ZERO)
		lens.append(0.0)
		var v0 := {"pts": pts, "lens": lens, "L": 0.0, "passi": 0}
		_curve[chiave] = v0
		return v0
	# punti di controllo agli estremi: dalla prua di partenza e di arrivo, così si entra e si esce dritti
	var d0 := Vector2.from_angle(deg_to_rad(Hex.angolo(int(via[0][2]))))
	var d1 := Vector2.from_angle(deg_to_rad(Hex.angolo(int(via[-1][2]))))
	var ctrl: Array[Vector2] = [nodi[0] - d0 * 1.7]
	ctrl.append_array(nodi)
	ctrl.append(nodi[-1] + d1 * 1.7)
	var tot := 0.0
	for i in range(1, ctrl.size() - 2):
		for n in 10:
			var w := n / 10.0
			var q := ctrl[i].cubic_interpolate(ctrl[i + 1], ctrl[i - 1], ctrl[i + 2], w)
			if not pts.is_empty():
				tot += pts[-1].distance_to(q)
			pts.append(q)
			lens.append(tot)
	tot += pts[-1].distance_to(nodi[-1])
	pts.append(nodi[-1])
	lens.append(tot)
	var v := {"pts": pts, "lens": lens, "L": tot, "passi": nodi.size() - 1}
	_curve[chiave] = v
	return v

func _tangente(pts: PackedVector2Array, lens: PackedFloat32Array, sd: float) -> Vector2:
	var L := lens[-1]
	var pa := _al(pts, lens, maxf(sd - 0.35, 0.0))
	var pb := _al(pts, lens, minf(sd + 0.35, L))
	var t := pb - pa
	return t if t.length() > 0.0001 else (pts[-1] - pts[0])

func _al(pts: PackedVector2Array, lens: PackedFloat32Array, sd: float) -> Vector2:
	var j := clampi(lens.bsearch(sd), 1, pts.size() - 1)
	var w := (sd - lens[j - 1]) / maxf(lens[j] - lens[j - 1], 0.0001)
	return pts[j - 1].lerp(pts[j], clampf(w, 0.0, 1.0))


## Aggiorna le scie: punti nuovi mentre i caccia volano nel replay, i vecchi sfumano e se ne vanno.
func _scie() -> void:
	if R == null:
		return
	if not replay:
		scie.clear()
		return
	for n in R.S["navi"]:
		var id: String = n["id"]
		var pts: Array = scie.get(id, [])
		var o := dove(id)
		if o["vista"] and (pts.is_empty() or (pts[-1][0] as Vector2).distance_to(o["p"]) > 0.12):
			if not pts.is_empty() and (pts[-1][0] as Vector2).distance_to(o["p"]) > 3.0:
				pts.clear()   # salto (rientro dal tubo, cambio di turno senza volo): niente nastro attraverso il tavolo
			pts.append([o["p"], orologio])
		while not pts.is_empty() and orologio - float(pts[0][1]) > SCIA:
			pts.pop_front()
		scie[id] = pts
