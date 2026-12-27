class_name IA
extends RefCounted
## Il computer: per ogni arrivo possibile confronta il fuoco che può fare e quello che rischia,
## contro un campione di mosse probabili degli avversari. livello: 0 recluta, 1 veterano, 2 asso.

static func manovra(R: Regole, n: Dictionary, liv: int, rng: RandomNumberGenerator) -> Dictionary:
	if n["terra"] != "":
		return {"lancio": true}
	var miei := R.piani(n)
	if miei.is_empty():
		return {"piano": "", "turbo": false}
	var K: Dictionary = Regole.CLASSI[n["classe"]]
	var nemici := R.in_volo().filter(func(o): return o["lato"] != n["lato"])
	nemici.sort_custom(func(a, b): return Hex.distanza(Regole.pos(n), Regole.pos(a)) < Hex.distanza(Regole.pos(n), Regole.pos(b)))
	nemici = nemici.slice(0, 3)
	var campioni := []   # [nave, posto, prua]
	for o in nemici:
		var ps := R.piani(o)
		if ps.is_empty():
			campioni.append([o, Regole.pos(o), int(o["prua"])])
			continue
		for _i in [2, 4, 7][liv]:
			var b: Dictionary = {}
			var bv := -1e9
			for _j in [1, 3, 6][liv]:   # preferisce le mosse che portano il nemico a mirare verso di noi
				var x: Dictionary = ps[rng.randi() % ps.size()]
				var v: float = -Hex.scarto(x["c"], x["p"], Regole.pos(n)) / 30.0 - x["rocce"] * 2.0 - Hex.distanza(x["c"], Regole.pos(n)) * 0.15
				if v > bv:
					bv = v
					b = x
			campioni.append([o, b["c"], b["p"]])
	var madre := {}
	var mia := R.madre_di(n["lato"])
	for m in R.S["madri"]:
		if m["lato"] != n["lato"] and m["viva"]:
			madre = m
	var attacca: bool = not madre.is_empty() and (R.S["modo"] == "guerra" or n["lato"] == R.S["attaccante"])
	var malconcio: bool = n["fus"] >= 12 or n["carb"] <= 8 or (K["missili"] > 0 and n["miss"] == 0 and attacca) or n["vitale"] or n["ferite"] >= 3
	var torna: bool = malconcio and not mia.is_empty() and mia["viva"]
	var meglio: Dictionary = miei[0]
	var mv := -1e9
	for x in miei:
		var v: float = rng.randf() * [2.5, 0.6, 0.15][liv] - x["rocce"] * 1.8
		if x["fuori"]:
			v -= 100.0
		if x["turbo"]:
			v -= K["turbo"] * 0.3 + maxf(0.0, 14 - n["carb"]) * 0.3
		var io := n.duplicate()
		io["boost"] = 1 if x["turbo"] else 0
		for s in campioni:
			var o: Dictionary = s[0]
			var peso := 1.0 / campioni.size() * nemici.size()
			var pl := Regole.prob(R.soglia(io, "laser", x["c"], x["p"], s[1], {"boost": 0}))
			v += peso * pl * Regole.laser_sani(n) * 2.6
			if n["miss"] > 0:
				v += peso * Regole.prob(R.soglia(io, "missile", x["c"], x["p"], s[1], {"boost": 0})) * 1.2
			var suo := o.duplicate()
			suo["boost"] = 0
			var pr := Regole.prob(R.soglia(suo, "laser", s[1], s[2], x["c"], io))
			v -= peso * pr * Regole.laser_sani(o) * (3.0 if n["fus"] >= 16 else 2.0)
			v -= peso * (absf(Hex.distanza(x["c"], s[1]) - 4.0) * 0.12 + Hex.scarto(x["c"], x["p"], s[1]) / 180.0 * 0.8)
		if not madre.is_empty():
			var mm := 0.0
			for i in madre["torrette"].size():
				var t: Dictionary = madre["torrette"][i]
				if t["pv"] <= 0:
					continue
				var c := Regole.pos(t)
				if attacca and Hex.distanza(x["c"], c) <= 8 and Regole.in_arco(x["c"], x["p"], c):
					mm = maxf(mm, Regole.prob(R.soglia(io, "laser", x["c"], x["p"], c, {}, madre["id"])) * Regole.laser_sani(n) * 0.9)
				if Hex.distanza(x["c"], c) <= 4:
					v -= 0.12
			if attacca:
				if n["miss"] > 0:
					for b in madre["baie"]:
						var c := Vector2i(b["hex"][0][0], b["hex"][0][1])
						mm = maxf(mm, Regole.prob(R.soglia(io, "missile", x["c"], x["p"], c, {}, madre["id"])) * 4.0)
				v += mm - (0.0 if torna else Hex.distanza(x["c"], Regole.pos(madre)) * 0.13)
		if torna:
			if _in_baia(mia, x["c"]):
				v += 12.0 if not x["turbo"] and x["virate"] == 0 else 2.0
			else:
				var d := 99.0
				for r in mia["rotte"]:
					var punto := Vector2i(r[0], r[1])
					# vicino all'imbocco conta essere allineati; arrivandoci di fronte si entra
					var q := float(Hex.distanza(x["c"], punto))
					var avanti: Vector2i = x["c"] - punto
					if x["p"] == r[2] and Hex.distanza(x["c"], punto + Hex.DIR[r[2]] * mini(6, Hex.distanza(x["c"], punto))) == 0 and avanti != Vector2i.ZERO:
						q = 0.0
					d = minf(d, q + (0.0 if x["p"] == r[2] else 0.8))
				v -= d * 0.6
		elif not R.madre_in(x["c"]).is_empty():
			v -= 4.0
		var col := Regole.colonna(x["c"])
		var bordo := mini(mini(col, R.larghezza() - 1 - col), mini(x["c"].y, Regole.H - 1 - x["c"].y))
		if bordo < 3:
			v -= (3 - bordo) * 0.5
			if not R.dentro(x["c"] + Hex.DIR[x["p"]] * 2):
				v -= 4.0
		if v > mv:
			mv = v
			meglio = x
	return {"piano": meglio["piano"], "turbo": meglio["turbo"]}

static func _in_baia(m: Dictionary, c: Vector2i) -> bool:
	for b in m["baie"]:
		if [c.x, c.y] in b["hex"]:
			return true
	return false

## Tutti i laser sul bersaglio migliore; i siluri solo quando la probabilità vale il colpo.
static func fuoco(R: Regole, n: Dictionary, _liv := 1) -> Dictionary:
	var tiri := []
	var migliore := {}
	var vl := 0.0
	var siluro := {}
	var vm := 0.0
	for b in R.bersagli(n):
		var peso := 1.0
		if ":" in b["id"]:
			peso = 0.05 if b["id"].begins_with("R:") else 0.8
			if ":B" in b["id"]:   # meglio insistere sulla baia che già brucia
				peso = 1.3 + 0.2 * R.S["madri"].filter(func(m): return m["id"] == b["id"].get_slice(":", 0))[0]["baie"][int(b["id"].get_slice(":", 1).substr(1))]["fuochi"].size()
		elif R.nave(b["id"])["fus"] >= 16:
			peso = 1.5
		var a := Regole.prob(b["laser"]) * peso
		if a > vl:
			vl = a
			migliore = b
		a = Regole.prob(b["missile"]) * peso
		if a > vm:
			vm = a
			siluro = b
	if not migliore.is_empty():
		for i in Regole.laser_sani(n):
			tiri.append([migliore["id"], "laser"])
	if vm >= 0.4 and not siluro.is_empty():
		for i in (2 if n["miss"] >= 2 and vm >= 0.7 else 1):
			tiri.append([siluro["id"], "missile"])
	return {"tiri": tiri}
