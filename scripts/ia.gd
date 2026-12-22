class_name IA
extends RefCounted
## Il computer: per ogni arrivo possibile confronta il fuoco che può fare e quello che rischia,
## contro un campione di mosse probabili degli avversari. livello: 0 recluta, 1 veterano, 2 asso.

static func manovra(R: Regole, n: Dictionary, liv: int, rng: RandomNumberGenerator) -> Dictionary:
	var miei := R.piani(n)
	var K: Dictionary = Regole.CLASSI[n["classe"]]
	if n["approdo"]:
		if n["pv"] < K["scafo"] or n["miss"] < K["missili"]:
			return {"piano": "H", "boost": false}
	var nemici := R.vive().filter(func(o): return o["lato"] != n["lato"] and not o["approdo"])
	nemici.sort_custom(func(a, b): return Hex.distanza(Regole.pos(n), Regole.pos(a)) < Hex.distanza(Regole.pos(n), Regole.pos(b)))
	nemici = nemici.slice(0, 3)
	var campioni := []   # [nave, posto, prua]
	for o in nemici:
		var ps := R.piani(o)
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
	for m in R.S["madri"]:
		if m["lato"] != n["lato"] and m["viva"]:
			madre = m
	var mia := R.madre_di(n["lato"])
	var ferito: bool = n["pv"] <= K["scafo"] * 0.4 or (K["missili"] > 0 and n["miss"] == 0 and not madre.is_empty())
	var laser: int = maxi(0, K["laser"] - n["armi"])
	var meglio: Dictionary = miei[0]
	var mv := -1e9
	for x in miei:
		var v: float = rng.randf() * [2.5, 0.6, 0.15][liv] - x["rocce"] * (3.0 if x["boost"] else 1.6)
		var calore: int = n["calore"] + (3 if x["boost"] else 0)
		v -= maxf(0.0, calore - 6) * 0.5 + (0.25 if x["boost"] else 0.0)
		var io := {"classe": n["classe"], "sensori": n["sensori"], "boost": 1 if x["boost"] else 0}
		for s in campioni:
			var o: Dictionary = s[0]
			var peso := 1.0 / campioni.size() * nemici.size()
			if s[1] == x["c"]:
				continue
			var pl := Regole.prob(R.soglia(io, "laser", x["c"], x["p"], s[1], s[2], o))
			v += peso * pl * laser * 2.6 * (1.5 if o["pv"] <= 5 else 1.0)
			if n["miss"] > 0:
				var pm := Regole.prob(R.soglia(io, "missile", x["c"], x["p"], s[1], s[2], o))
				v += peso * pm * (3.6 if o["id"] in n["aggancio"] else 0.7)
			var suo := {"classe": o["classe"], "sensori": o["sensori"], "boost": 0}
			var pr := Regole.prob(R.soglia(suo, "laser", s[1], s[2], x["c"], x["p"], io))
			v -= peso * pr * maxi(0, Regole.CLASSI[o["classe"]]["laser"] - o["armi"]) * (3.4 if n["pv"] <= 5 else 2.2)
			if o["miss"] > 0 and n["id"] in o["aggancio"]:
				v -= peso * Regole.prob(R.soglia(suo, "missile", s[1], s[2], x["c"], x["p"], io)) * 3.0
			v -= peso * (absf(Hex.distanza(x["c"], s[1]) - 4.0) * 0.12 + Hex.scarto(x["c"], x["p"], s[1]) / 180.0 * 0.8)
		if not madre.is_empty() and (R.S["modo"] == "guerra" or n["lato"] == R.S["attaccante"]):
			var mm := 0.0
			for t in ["nuclei", "torrette"]:
				for y in madre[t]:
					if y["pv"] > 0:
						var c := Regole.pos(y)
						var val := 1.5 if t == "nuclei" else 0.7
						mm = maxf(mm, val * (Regole.prob(R.soglia(io, "laser", x["c"], x["p"], c, 0, {}, true, madre["id"])) * laser * 1.8 + (Regole.prob(R.soglia(io, "missile", x["c"], x["p"], c, 0, {}, true, madre["id"])) * 5.0 if n["miss"] > 0 else 0.0)))
						if t == "torrette" and Hex.distanza(x["c"], c) <= 6:
							v -= 0.25
			v += mm - Hex.distanza(x["c"], Vector2i(madre["q"], madre["r"])) * (0.0 if ferito else 0.13)
		if ferito and not mia.is_empty() and mia["viva"]:
			var d := 99
			for h in mia["hangar"]:
				d = mini(d, Hex.distanza(x["c"], Vector2i(h[0], h[1])))
			v += 5.0 if d == 0 else -d * 0.35
		elif not R.madre_in(x["c"]).is_empty():
			v -= 2.0
		var col: int = x["c"].x + (x["c"].y - (x["c"].y & 1)) / 2
		var bordo := mini(mini(col, Regole.W - 1 - col), mini(x["c"].y, Regole.H - 1 - x["c"].y))
		if bordo < 2:
			v -= (2 - bordo) * 0.5
			if not Regole.dentro(x["c"] + Hex.DIR[x["p"]] * 2):
				v -= 1.2
		if v > mv:
			mv = v
			meglio = x
	return {"piano": meglio["piano"], "boost": meglio["boost"]}

static func fuoco(R: Regole, n: Dictionary, _liv := 1) -> Dictionary:
	var o := {"laser": "", "missile": ""}
	var vl := 0.0
	var vm := 0.27
	for b in R.bersagli(n):
		var peso := 1.0
		if ":" in b["id"]:
			peso = 1.25 if ":N" in b["id"] else 0.8
		elif R.nave(b["id"])["pv"] <= 4:
			peso = 1.5
		var a := Regole.prob(b["laser"]) * peso
		if a > vl and (n["calore"] < Regole.CALORE_MAX or a > 0.5):
			vl = a
			o["laser"] = b["id"]
		a = Regole.prob(b["missile"]) * peso
		if a > vm:
			vm = a
			o["missile"] = b["id"]
	return o
